-- =====================================================================
-- 07: los 8 ETL de hechos (5 incrementales + 3 volatiles) con sus tablas agg_*.
-- Ejecutar como dwh despues de 05 y 07:  @08_etl_hechos.sql
-- Patron: (1) lee de las vistas locales v_pg_/v_ora_/v_mdb_ hacia tablas de staging,
--         (2) resuelve las llaves contra las dimensiones (desconocido = 0),
--         (3) carga el hecho, (4) recalcula su tabla agg_* completa, (5) COMMIT y log.
-- Incrementales: solo traen filas con fecha >= ultima marca y no repiten las que ya existen.
-- Volatiles: borran y recargan la tabla completa.
-- =====================================================================
SET DEFINE OFF;

-- ---------------------------------------------------------------------
-- 1) etl_fact_matricula  INCREMENTAL por fecha_registro (Postgres estudiantes_x_secciones)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_matricula AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_matricula';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
  v_desde  DATE := DATE '1900-01-01';
  v_max    DATE;
BEGIN
  v_log := pkg_etl.iniciar(c_proc);
  IF pkg_etl.marca(c_proc) IS NOT NULL THEN v_desde := TRUNC(CAST(pkg_etl.marca(c_proc) AS DATE)); END IF;

  INSERT INTO stg_matricula (id_estudiante, id_seccion, fecha, id_periodo)
  SELECT id_estudiante, id_seccion, fecha_registro, id_periodo
    FROM v_pg_matricula WHERE fecha_registro >= v_desde;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_pg_estudiantes (id, numero_cuenta, usuario_id)
  SELECT id_estudiante, numero_cuenta, usuario_id FROM v_pg_estudiantes;

  INSERT INTO fact_matricula (estudiante_key, seccion_key, clase_key, docente_key, centro_key, periodo_key, tiempo_key)
  SELECT e.estudiante_key, s.seccion_key, NVL(s.clase_key, 0), NVL(s.docente_key, 0), NVL(s.centro_key, 0),
         NVL(p.periodo_key, 0), pkg_etl.tiempo_key(m.fecha)
    FROM stg_matricula m
    JOIN stg_pg_estudiantes pe ON TRIM(pe.id) = TRIM(m.id_estudiante)
    JOIN dim_estudiante e      ON e.numero_cuenta = pe.numero_cuenta
    JOIN dim_seccion s         ON s.seccion_id = LOWER(TRIM(m.id_seccion))
    LEFT JOIN dim_periodo p    ON p.periodo_id = LOWER(TRIM(m.id_periodo))
   WHERE NOT EXISTS (SELECT 1 FROM fact_matricula f
                      WHERE f.estudiante_key = e.estudiante_key AND f.seccion_key = s.seccion_key);
  v_ins := SQL%ROWCOUNT;

  SELECT MAX(fecha) INTO v_max FROM stg_matricula;
  IF v_max IS NOT NULL THEN pkg_etl.guardar_marca(c_proc, CAST(v_max AS TIMESTAMP)); END IF;

  -- Resumen: matriculas por periodo, centro, clase y docente
  DELETE FROM agg_matricula_periodo;
  INSERT INTO agg_matricula_periodo (periodo_key, centro_key, clase_key, docente_key,
                                     total_matriculas, total_estudiantes, total_secciones)
  SELECT periodo_key, centro_key, clase_key, docente_key,
         COUNT(*), COUNT(DISTINCT estudiante_key), COUNT(DISTINCT seccion_key)
    FROM fact_matricula
   GROUP BY periodo_key, centro_key, clase_key, docente_key;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_matricula;
/

-- ---------------------------------------------------------------------
-- 2) etl_fact_evaluacion  INCREMENTAL por creado_en (Mongo evaluaciones)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_evaluacion AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_evaluacion';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
  v_desde  TIMESTAMP := TIMESTAMP '1900-01-01 00:00:00';
  v_max    TIMESTAMP;
BEGIN
  v_log := pkg_etl.iniciar(c_proc);
  IF pkg_etl.marca(c_proc) IS NOT NULL THEN v_desde := pkg_etl.marca(c_proc); END IF;

  INSERT INTO stg_mdb_evaluaciones (evaluacion_id, periodo_id, seccion_id, clase_id, clase_codigo,
                                    estudiante_id, docente_id, nota_final, resultado, tiene_reposicion, creado_en)
  SELECT evaluacion_id, periodo_id, seccion_id, clase_id, clase_codigo,
         estudiante_id, docente_id, nota_final, resultado, tiene_reposicion, creado_en
    FROM v_mdb_evaluaciones WHERE creado_en >= v_desde;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO fact_evaluacion (evaluacion_id, estudiante_key, seccion_key, clase_key, docente_key, periodo_key,
                               tiempo_key, nota_final, resultado, tiene_reposicion, creado_en)
  SELECT TRIM(m.evaluacion_id), NVL(e.estudiante_key, 0), NVL(s.seccion_key, 0), NVL(s.clase_key, 0),
         NVL(NVL(d.docente_key, s.docente_key), 0), NVL(p.periodo_key, 0),
         pkg_etl.tiempo_key(CAST(m.creado_en AS DATE)), m.nota_final,
         NVL(TRIM(m.resultado), 'DESCONOCIDO'), NVL(m.tiene_reposicion, 0), m.creado_en
    FROM stg_mdb_evaluaciones m
    LEFT JOIN dim_estudiante e ON e.numero_cuenta_ora = TRIM(m.estudiante_id)
    LEFT JOIN dim_seccion s    ON s.seccion_id = LOWER(TRIM(m.seccion_id))
    LEFT JOIN dim_docente d    ON d.docente_id_ora = TRIM(m.docente_id)
    LEFT JOIN dim_periodo p    ON p.periodo_id = LOWER(TRIM(m.periodo_id))
   WHERE NOT EXISTS (SELECT 1 FROM fact_evaluacion f WHERE f.evaluacion_id = TRIM(m.evaluacion_id));
  v_ins := SQL%ROWCOUNT;

  SELECT MAX(CAST(creado_en AS TIMESTAMP)) INTO v_max FROM stg_mdb_evaluaciones;
  IF v_max IS NOT NULL THEN pkg_etl.guardar_marca(c_proc, v_max); END IF;

  -- Resumen: rendimiento de cada estudiante por periodo
  DELETE FROM agg_rendimiento_estudiante_periodo;
  INSERT INTO agg_rendimiento_estudiante_periodo (estudiante_key, periodo_key, clases_cursadas, aprobadas, reprobadas,
                                                  con_reposicion, promedio_nota, nota_minima, nota_maxima)
  SELECT estudiante_key, periodo_key, COUNT(*),
         SUM(CASE WHEN UPPER(resultado) LIKE 'APROB%' THEN 1 ELSE 0 END),
         SUM(CASE WHEN UPPER(resultado) LIKE 'REPROB%' THEN 1 ELSE 0 END),
         SUM(tiene_reposicion), ROUND(AVG(nota_final), 2), MIN(nota_final), MAX(nota_final)
    FROM fact_evaluacion
   GROUP BY estudiante_key, periodo_key;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_evaluacion;
/

-- ---------------------------------------------------------------------
-- 3) etl_fact_parcial  INCREMENTAL por fecha del parcial (Mongo evaluaciones.parciales)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_parcial AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_parcial';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
  v_desde  TIMESTAMP := TIMESTAMP '1900-01-01 00:00:00';
  v_max    TIMESTAMP;
BEGIN
  v_log := pkg_etl.iniciar(c_proc);
  IF pkg_etl.marca(c_proc) IS NOT NULL THEN v_desde := pkg_etl.marca(c_proc); END IF;

  INSERT INTO stg_mdb_parciales (evaluacion_id, periodo_id, seccion_id, estudiante_id, numero, nota, peso, fecha)
  SELECT evaluacion_id, periodo_id, seccion_id, estudiante_id, numero, nota, peso, fecha
    FROM v_mdb_parciales WHERE fecha >= v_desde;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO fact_parcial (evaluacion_id, numero, estudiante_key, seccion_key, periodo_key, tiempo_key, nota, peso)
  SELECT TRIM(m.evaluacion_id), m.numero, NVL(e.estudiante_key, 0), NVL(s.seccion_key, 0), NVL(p.periodo_key, 0),
         pkg_etl.tiempo_key(CAST(m.fecha AS DATE)), m.nota, m.peso
    FROM stg_mdb_parciales m
    LEFT JOIN dim_estudiante e ON e.numero_cuenta_ora = TRIM(m.estudiante_id)
    LEFT JOIN dim_seccion s    ON s.seccion_id = LOWER(TRIM(m.seccion_id))
    LEFT JOIN dim_periodo p    ON p.periodo_id = LOWER(TRIM(m.periodo_id))
   WHERE NOT EXISTS (SELECT 1 FROM fact_parcial f
                      WHERE f.evaluacion_id = TRIM(m.evaluacion_id) AND f.numero = m.numero);
  v_ins := SQL%ROWCOUNT;

  SELECT MAX(CAST(fecha AS TIMESTAMP)) INTO v_max FROM stg_mdb_parciales;
  IF v_max IS NOT NULL THEN pkg_etl.guardar_marca(c_proc, v_max); END IF;

  -- Resumen: rendimiento por seccion (necesita fact_evaluacion cargado antes)
  DELETE FROM agg_rendimiento_seccion;
  INSERT INTO agg_rendimiento_seccion (seccion_key, periodo_key, clase_key, docente_key, total_estudiantes, aprobados,
                                       reprobados, tasa_aprobacion, promedio_nota_final,
                                       promedio_parcial_1, promedio_parcial_2, promedio_parcial_3)
  SELECT e.seccion_key, MIN(e.periodo_key), MIN(e.clase_key), MIN(e.docente_key),
         COUNT(DISTINCT e.estudiante_key),
         SUM(CASE WHEN UPPER(e.resultado) LIKE 'APROB%' THEN 1 ELSE 0 END),
         SUM(CASE WHEN UPPER(e.resultado) LIKE 'REPROB%' THEN 1 ELSE 0 END),
         ROUND(100 * SUM(CASE WHEN UPPER(e.resultado) LIKE 'APROB%' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2),
         ROUND(AVG(e.nota_final), 2), p.p1, p.p2, p.p3
    FROM fact_evaluacion e
    LEFT JOIN (SELECT seccion_key,
                      ROUND(AVG(CASE WHEN numero = 1 THEN nota END), 2) AS p1,
                      ROUND(AVG(CASE WHEN numero = 2 THEN nota END), 2) AS p2,
                      ROUND(AVG(CASE WHEN numero = 3 THEN nota END), 2) AS p3
                 FROM fact_parcial GROUP BY seccion_key) p ON p.seccion_key = e.seccion_key
   WHERE e.seccion_key <> 0
   GROUP BY e.seccion_key, p.p1, p.p2, p.p3;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_parcial;
/

-- ---------------------------------------------------------------------
-- 4) etl_fact_valoracion_docente  INCREMENTAL por cerrada_en (Mongo valoraciones_docentes)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_valoracion_docente AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_valoracion_docente';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
  v_desde  TIMESTAMP := TIMESTAMP '1900-01-01 00:00:00';
  v_max    TIMESTAMP;
BEGIN
  v_log := pkg_etl.iniciar(c_proc);
  IF pkg_etl.marca(c_proc) IS NOT NULL THEN v_desde := pkg_etl.marca(c_proc); END IF;

  INSERT INTO stg_mdb_valoraciones (valoracion_id, periodo_id, seccion_id, clase_id, docente_id, matriculados, respondieron,
                                    promedio_general, dominio_tematico, metodologia, puntualidad, trato, evaluacion,
                                    dist_1, dist_2, dist_3, dist_4, dist_5, cantidad_comentarios, cerrada_en)
  SELECT valoracion_id, periodo_id, seccion_id, clase_id, docente_id, matriculados, respondieron,
         promedio_general, dominio_tematico, metodologia, puntualidad, trato, evaluacion,
         dist_1, dist_2, dist_3, dist_4, dist_5, cantidad_comentarios, cerrada_en
    FROM v_mdb_valoraciones WHERE cerrada_en >= v_desde;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO fact_valoracion_docente (valoracion_id, seccion_key, docente_key, clase_key, periodo_key, tiempo_key,
                                       matriculados, respondieron, promedio_general, dominio_tematico, metodologia,
                                       puntualidad, trato, evaluacion, dist_1, dist_2, dist_3, dist_4, dist_5,
                                       cantidad_comentarios, cerrada_en)
  SELECT TRIM(m.valoracion_id), NVL(s.seccion_key, 0), NVL(NVL(d.docente_key, s.docente_key), 0), NVL(s.clase_key, 0),
         NVL(p.periodo_key, 0), pkg_etl.tiempo_key(CAST(m.cerrada_en AS DATE)),
         m.matriculados, m.respondieron, m.promedio_general, m.dominio_tematico, m.metodologia,
         m.puntualidad, m.trato, m.evaluacion, m.dist_1, m.dist_2, m.dist_3, m.dist_4, m.dist_5,
         m.cantidad_comentarios, m.cerrada_en
    FROM stg_mdb_valoraciones m
    LEFT JOIN dim_seccion s ON s.seccion_id = LOWER(TRIM(m.seccion_id))
    LEFT JOIN dim_docente d ON d.docente_id_ora = TRIM(m.docente_id)
    LEFT JOIN dim_periodo p ON p.periodo_id = LOWER(TRIM(m.periodo_id))
   WHERE NOT EXISTS (SELECT 1 FROM fact_valoracion_docente f WHERE f.valoracion_id = TRIM(m.valoracion_id));
  v_ins := SQL%ROWCOUNT;

  SELECT MAX(CAST(cerrada_en AS TIMESTAMP)) INTO v_max FROM stg_mdb_valoraciones;
  IF v_max IS NOT NULL THEN pkg_etl.guardar_marca(c_proc, v_max); END IF;

  -- Resumen: desempeno del docente por periodo (valoracion + rendimiento de sus estudiantes; usa agg_rendimiento_seccion)
  DELETE FROM agg_docente_periodo;
  INSERT INTO agg_docente_periodo (docente_key, periodo_key, total_secciones, total_estudiantes, tasa_aprobacion,
                                   promedio_nota_estudiantes, valoracion_promedio, total_respondieron,
                                   total_matriculados, participacion_pct)
  SELECT v.docente_key, v.periodo_key, COUNT(DISTINCT v.seccion_key), r.est, r.tasa, r.prom,
         ROUND(AVG(v.promedio_general), 2), SUM(v.respondieron), SUM(v.matriculados),
         ROUND(100 * SUM(v.respondieron) / NULLIF(SUM(v.matriculados), 0), 2)
    FROM fact_valoracion_docente v
    LEFT JOIN (SELECT docente_key, periodo_key, SUM(total_estudiantes) AS est,
                      ROUND(100 * SUM(aprobados) / NULLIF(SUM(total_estudiantes), 0), 2) AS tasa,
                      ROUND(AVG(promedio_nota_final), 2) AS prom
                 FROM agg_rendimiento_seccion GROUP BY docente_key, periodo_key) r
           ON r.docente_key = v.docente_key AND r.periodo_key = v.periodo_key
   GROUP BY v.docente_key, v.periodo_key, r.est, r.tasa, r.prom;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_valoracion_docente;
/

-- ---------------------------------------------------------------------
-- 5) etl_fact_bitacora_nota  INCREMENTAL por fecha (Mongo bitacora_calificaciones)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_bitacora_nota AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_bitacora_nota';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
  v_desde  TIMESTAMP := TIMESTAMP '1900-01-01 00:00:00';
  v_max    TIMESTAMP;
BEGIN
  v_log := pkg_etl.iniciar(c_proc);
  IF pkg_etl.marca(c_proc) IS NOT NULL THEN v_desde := pkg_etl.marca(c_proc); END IF;

  INSERT INTO stg_mdb_bitacora (bitacora_id, tipo, periodo_id, seccion_id, clase_id, estudiante_id, actor_rol,
                                nota_anterior, nota_nueva, fecha)
  SELECT bitacora_id, tipo, periodo_id, seccion_id, clase_id, estudiante_id, actor_rol, nota_anterior, nota_nueva, fecha
    FROM v_mdb_bitacora WHERE fecha >= v_desde;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO fact_bitacora_nota (bitacora_id, estudiante_key, seccion_key, clase_key, periodo_key, tiempo_key,
                                  tipo, actor_rol, nota_anterior, nota_nueva, diferencia, fecha_evento)
  SELECT TRIM(m.bitacora_id), NVL(e.estudiante_key, 0), NVL(s.seccion_key, 0), NVL(s.clase_key, 0),
         NVL(p.periodo_key, 0), pkg_etl.tiempo_key(CAST(m.fecha AS DATE)),
         NVL(TRIM(m.tipo), 'DESCONOCIDO'), TRIM(m.actor_rol), m.nota_anterior, m.nota_nueva,
         m.nota_nueva - m.nota_anterior, m.fecha
    FROM stg_mdb_bitacora m
    LEFT JOIN dim_estudiante e ON e.numero_cuenta_ora = TRIM(m.estudiante_id)
    LEFT JOIN dim_seccion s    ON s.seccion_id = LOWER(TRIM(m.seccion_id))
    LEFT JOIN dim_periodo p    ON p.periodo_id = LOWER(TRIM(m.periodo_id))
   WHERE NOT EXISTS (SELECT 1 FROM fact_bitacora_nota f WHERE f.bitacora_id = TRIM(m.bitacora_id));
  v_ins := SQL%ROWCOUNT;

  SELECT MAX(CAST(fecha AS TIMESTAMP)) INTO v_max FROM stg_mdb_bitacora;
  IF v_max IS NOT NULL THEN pkg_etl.guardar_marca(c_proc, v_max); END IF;

  -- Resumen: cambios de nota por periodo, clase y tipo
  DELETE FROM agg_bitacora_periodo;
  INSERT INTO agg_bitacora_periodo (periodo_key, clase_key, tipo, total_cambios, suma_diferencia, promedio_diferencia)
  SELECT periodo_key, clase_key, tipo, COUNT(*), SUM(diferencia), ROUND(AVG(diferencia), 2)
    FROM fact_bitacora_nota
   GROUP BY periodo_key, clase_key, tipo;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_bitacora_nota;
/

-- ---------------------------------------------------------------------
-- 6) etl_fact_historial_clase  VOLATIL, recarga completa (Oracle alumons_clases)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_historial_clase AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_historial_clase';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_ora_alumons (id, id_clase, numero_cuenta, nota_final, id_estado)
  SELECT id_alumnos_clases, id_clase, numero_cuenta, nota_final, id_estado_clase FROM v_ora_alumons_clases;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_ora_estados (id, nombre)
  SELECT id_estado_clase, nombre_estado_clase FROM v_ora_estados_clases;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  DELETE FROM fact_historial_clase;
  INSERT INTO fact_historial_clase (historial_id, estudiante_key, clase_key, docente_key, estado, es_aprobada, nota_final)
  SELECT TRIM(a.id), NVL(e.estudiante_key, 0), NVL(s.clase_key, 0), NVL(s.docente_key, 0),
         SUBSTR(NVL(TRIM(st.nombre), 'Desconocido'), 1, 20),
         CASE WHEN UPPER(st.nombre) LIKE 'APROB%' THEN 1 ELSE 0 END, a.nota_final
    FROM stg_ora_alumons a
    LEFT JOIN stg_ora_estados st ON st.id = a.id_estado
    LEFT JOIN dim_estudiante e   ON e.numero_cuenta_ora = TRIM(a.numero_cuenta)
    LEFT JOIN dim_seccion s      ON s.seccion_id = LOWER(TRIM(a.id_clase));
  v_ins := SQL%ROWCOUNT;

  -- Resumen: historial aprobado/reprobado por clase (solo clases ya terminadas)
  DELETE FROM agg_historial_clase;
  INSERT INTO agg_historial_clase (clase_key, total_cursos, aprobados, reprobados, tasa_aprobacion)
  SELECT clase_key, COUNT(*), SUM(es_aprobada),
         SUM(CASE WHEN UPPER(estado) LIKE 'REPROB%' THEN 1 ELSE 0 END),
         ROUND(100 * SUM(es_aprobada) / NULLIF(COUNT(*), 0), 2)
    FROM fact_historial_clase
   GROUP BY clase_key;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_historial_clase;
/

-- ---------------------------------------------------------------------
-- 7) etl_fact_contrato_docente  VOLATIL, recarga completa (Oracle contratos)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_contrato_docente AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_contrato_docente';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_ora_contratos (id, salario, fecha_contratacion, fecha_fin, id_docente, id_centro, id_tipo)
  SELECT id_contrato, salario, fecha_contratacion, fecha_fin_contrato, id_docente, id_centro, id_tipo_contrato
    FROM v_ora_contratos;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_ora_tipos (id, tipo)
  SELECT id_tipo_contrato, tipo_contrato FROM v_ora_tipos_contratos;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_centros (id, codigo, ciudad_id)
  SELECT id_centro, codigo_centro, id_ciudad FROM v_ora_centros;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  DELETE FROM fact_contrato_docente;
  INSERT INTO fact_contrato_docente (contrato_id, docente_key, centro_key, tiempo_key, tipo_contrato, salario, fecha_fin_contrato)
  SELECT TRIM(c.id), NVL(d.docente_key, 0), NVL(dc.centro_key, 0), pkg_etl.tiempo_key(c.fecha_contratacion),
         NVL(TRIM(t.tipo), 'Desconocido'), c.salario, c.fecha_fin
    FROM stg_ora_contratos c
    LEFT JOIN stg_ora_tipos t   ON t.id = c.id_tipo
    LEFT JOIN stg_ora_centros o ON o.id = c.id_centro
    LEFT JOIN (SELECT codigo_centro, MIN(centro_key) AS centro_key
                 FROM dim_centro_regional GROUP BY codigo_centro) dc ON dc.codigo_centro = o.codigo
    LEFT JOIN dim_docente d     ON d.docente_id_ora = c.id_docente;
  v_ins := SQL%ROWCOUNT;

  -- Resumen: planilla por centro y tipo de contrato
  DELETE FROM agg_planilla_centro;
  INSERT INTO agg_planilla_centro (centro_key, tipo_contrato, total_docentes, salario_total, salario_promedio,
                                   salario_minimo, salario_maximo)
  SELECT centro_key, tipo_contrato, COUNT(DISTINCT docente_key), SUM(salario), ROUND(AVG(salario), 2),
         MIN(salario), MAX(salario)
    FROM fact_contrato_docente
   GROUP BY centro_key, tipo_contrato;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_contrato_docente;
/

-- ---------------------------------------------------------------------
-- 8) etl_fact_expediente_estudiante  VOLATIL, recarga completa (Mongo expedientes_academicos)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_fact_expediente_estudiante AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_fact_expediente_estudiante';
  v_log    NUMBER;
  v_leidas NUMBER := 0;
  v_ins    NUMBER := 0;
  v_err    VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_mdb_expedientes (estudiante_id, iag, estado_academico, total_aprobadas, total_periodos, actualizado_en)
  SELECT estudiante_id, iag, estado_academico, total_aprobadas, total_periodos, actualizado_en FROM v_mdb_expedientes;
  v_leidas := SQL%ROWCOUNT;

  DELETE FROM fact_expediente_estudiante;
  INSERT INTO fact_expediente_estudiante (estudiante_key, tiempo_key, iag, estado_academico, total_aprobadas, total_periodos)
  SELECT e.estudiante_key, pkg_etl.tiempo_key(CAST(m.actualizado_en AS DATE)), m.iag,
         SUBSTR(NVL(TRIM(m.estado_academico), 'DESCONOCIDO'), 1, 30),
         NVL(m.total_aprobadas, 0), NVL(m.total_periodos, 0)
    FROM stg_mdb_expedientes m
    JOIN dim_estudiante e ON e.numero_cuenta_ora = TRIM(m.estudiante_id);
  v_ins := SQL%ROWCOUNT;

  -- Resumen: estudiantes por cohorte (anio de ingreso), centro y estado academico
  DELETE FROM agg_expediente_cohorte;
  INSERT INTO agg_expediente_cohorte (centro_key, anio_ingreso, estado_academico, total_estudiantes, iag_promedio, promedio_aprobadas)
  SELECT NVL(e.centro_key, 0), NVL(e.anio_ingreso, 0), f.estado_academico, COUNT(*),
         ROUND(AVG(f.iag), 2), ROUND(AVG(f.total_aprobadas), 2)
    FROM fact_expediente_estudiante f
    JOIN dim_estudiante e ON e.estudiante_key = f.estudiante_key
   GROUP BY NVL(e.centro_key, 0), NVL(e.anio_ingreso, 0), f.estado_academico;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_fact_expediente_estudiante;
/


SHOW ERRORS
SELECT object_name, status FROM user_objects WHERE object_name LIKE 'ETL_FACT%' ORDER BY object_name;
