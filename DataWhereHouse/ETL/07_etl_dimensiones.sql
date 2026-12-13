-- =====================================================================
-- ETL de dimensiones (7 de los 15 procedimientos) - todos VOLATILES:
-- recargan la dimension completa con MERGE (conservan las claves sustitutas).
-- Orden de ejecucion: tiempo, periodo, centro_regional, clase, docente, estudiante, seccion
-- Requiere haber ejecutado antes 02_staging_y_utilidades.sql y 02b_vistas_origen.sql
-- Ejecutar como dwh:  @07_etl_dimensiones.sql
-- =====================================================================
SET DEFINE OFF;

-- ---------------------------------------------------------------------
-- 1) etl_dim_tiempo  (generada, sin fuente)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_tiempo AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_tiempo';
  v_log  NUMBER;
  v_ins  NUMBER := 0;
  v_err  VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO dim_tiempo (tiempo_key, fecha, anio, trimestre, mes, nombre_mes, dia, dia_semana, nombre_dia, es_fin_semana)
  SELECT TO_NUMBER(TO_CHAR(d.f, 'YYYYMMDD')),
         d.f,
         EXTRACT(YEAR FROM d.f),
         TO_NUMBER(TO_CHAR(d.f, 'Q')),
         EXTRACT(MONTH FROM d.f),
         INITCAP(TRIM(TO_CHAR(d.f, 'MONTH', 'NLS_DATE_LANGUAGE=SPANISH'))),
         EXTRACT(DAY FROM d.f),
         (d.f - TRUNC(d.f, 'IW')) + 1,
         INITCAP(TRIM(TO_CHAR(d.f, 'DAY', 'NLS_DATE_LANGUAGE=SPANISH'))),
         CASE WHEN (d.f - TRUNC(d.f, 'IW')) >= 5 THEN 1 ELSE 0 END
    FROM (SELECT DATE '2010-01-01' + LEVEL - 1 AS f
            FROM dual
          CONNECT BY LEVEL <= DATE '2035-12-31' - DATE '2010-01-01' + 1) d
   WHERE NOT EXISTS (SELECT 1 FROM dim_tiempo t
                      WHERE t.tiempo_key = TO_NUMBER(TO_CHAR(d.f, 'YYYYMMDD')));
  v_ins := SQL%ROWCOUNT;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_ins, v_ins, 0);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', 0, 0, 0, v_err);
    RAISE;
END etl_dim_tiempo;
/

-- ---------------------------------------------------------------------
-- 2) etl_dim_periodo  (Postgres: periodos_academicos)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_periodo AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_periodo';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_periodos (id, numero_pac, fecha_inicio, fecha_fin)
  SELECT id_periodo, numero_pac, fecha_inicio, fecha_finalizacion FROM v_pg_periodos;
  v_leidas := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_periodo;

  MERGE INTO dim_periodo d
  USING (SELECT LOWER(TRIM(id)) AS periodo_id,
                EXTRACT(YEAR FROM fecha_inicio) AS anio,
                numero_pac,
                EXTRACT(YEAR FROM fecha_inicio) || '-' || numero_pac || '-PAC' AS nombre_periodo,
                fecha_inicio, fecha_fin
           FROM stg_pg_periodos) s
     ON (d.periodo_id = s.periodo_id)
   WHEN MATCHED THEN UPDATE SET
        d.anio = s.anio, d.numero_pac = s.numero_pac, d.nombre_periodo = s.nombre_periodo,
        d.fecha_inicio = s.fecha_inicio, d.fecha_fin = s.fecha_fin
   WHEN NOT MATCHED THEN INSERT (periodo_id, anio, numero_pac, nombre_periodo, fecha_inicio, fecha_fin)
        VALUES (s.periodo_id, s.anio, s.numero_pac, s.nombre_periodo, s.fecha_inicio, s.fecha_fin);
  v_total := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_periodo;

  COMMIT;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_desp - v_antes, v_total - (v_desp - v_antes));
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_periodo;
/

-- ---------------------------------------------------------------------
-- 3) etl_dim_centro_regional  (Postgres: centros_regionales + Oracle: centro_regional, ciudades, departamentos; el cruce se hace por nombre<->codigo porque los ids difieren)
--    El enriquecimiento con Oracle (codigo, ciudad, departamento) se une por id; si el id no coincide, queda NULL.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_centro_regional AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_centro_regional';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_n     NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_centros (id, nombre)
  SELECT id_centro_regional, nombre_centro FROM v_pg_centros;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_ora_centros (id, codigo, ciudad_id)
  SELECT id_centro, codigo_centro, id_ciudad FROM v_ora_centros;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_ciudades (id, nombre, departamento_id)
  SELECT id_ciudad, nombre_ciudad, id_departamento FROM v_ora_ciudades;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_deptos (id, nombre)
  SELECT id_departamento, nombre_departamento FROM v_ora_departamentos;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_centro_regional;

  MERGE INTO dim_centro_regional d
  USING (SELECT LOWER(TRIM(p.id)) AS centro_id,
                p.nombre    AS nombre_centro,
                o.codigo    AS codigo_centro,
                c.nombre    AS ciudad,
                x.nombre    AS departamento
           FROM stg_pg_centros p
           LEFT JOIN stg_ora_centros  o ON o.codigo = CASE
                      WHEN p.nombre = 'Ciudad Universitaria'      THEN 'CU'
                      WHEN p.nombre LIKE 'UNAH Valle de Sula%'    THEN 'UNAH-VS'
                      WHEN p.nombre LIKE '%Litoral Atl%'          THEN 'CURLA'
                      WHEN p.nombre LIKE '%de Occidente%'         THEN 'CUROC'
                      WHEN p.nombre LIKE '%del Centro%'           THEN 'CURC'
                      WHEN p.nombre LIKE '%Litoral Pac%'          THEN 'CURLP'
                      WHEN p.nombre LIKE '%Nor-Oriental%'         THEN 'CURNO'
                      WHEN p.nombre LIKE 'UNAH-TEC%'              THEN p.nombre
                    END
           LEFT JOIN stg_ora_ciudades c ON c.id = o.ciudad_id
           LEFT JOIN stg_ora_deptos   x ON x.id = c.departamento_id) s
     ON (d.centro_id = s.centro_id)
   WHEN MATCHED THEN UPDATE SET
        d.nombre_centro = s.nombre_centro, d.codigo_centro = s.codigo_centro,
        d.ciudad = s.ciudad, d.departamento = s.departamento
   WHEN NOT MATCHED THEN INSERT (centro_id, nombre_centro, codigo_centro, ciudad, departamento)
        VALUES (s.centro_id, s.nombre_centro, s.codigo_centro, s.ciudad, s.departamento);
  v_total := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_centro_regional;

  COMMIT;
  v_n := v_desp - v_antes;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_n, v_total - v_n);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_centro_regional;
/

-- ---------------------------------------------------------------------
-- 4) etl_dim_clase  (Postgres: clases + facultades; la facultad queda desnormalizada)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_clase AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_clase';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_n     NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_facultades (id, nombre)
  SELECT id_facultad, nombre_facultad FROM v_pg_facultades;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_pg_clases (id, codigo, nombre, uv, facultad_id)
  SELECT id_clase, codigo_clase, nombre_clase, uv, id_facultad FROM v_pg_clases;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_clase;

  MERGE INTO dim_clase d
  USING (SELECT LOWER(TRIM(c.id)) AS clase_id, c.codigo AS codigo_clase, c.nombre AS nombre_clase,
                c.uv, f.nombre AS facultad
           FROM stg_pg_clases c
           LEFT JOIN stg_pg_facultades f ON TRIM(f.id) = TRIM(c.facultad_id)) s
     ON (d.clase_id = s.clase_id)
   WHEN MATCHED THEN UPDATE SET
        d.codigo_clase = s.codigo_clase, d.nombre_clase = s.nombre_clase, d.uv = s.uv, d.facultad = s.facultad
   WHEN NOT MATCHED THEN INSERT (clase_id, codigo_clase, nombre_clase, uv, facultad)
        VALUES (s.clase_id, s.codigo_clase, s.nombre_clase, s.uv, s.facultad);
  v_total := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_clase;

  COMMIT;
  v_n := v_desp - v_antes;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_n, v_total - v_n);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_clase;
/

-- ---------------------------------------------------------------------
-- 5) etl_dim_docente  (Postgres: docentes + usuarios; Oracle: docentes, personas, generos)
--    Nombre y centro vienen de Postgres; codigo_docente y genero, de Oracle (union por id del docente).
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_docente AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_docente';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_n     NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_docentes (id, usuario_id)
  SELECT id_docente, usuario_id FROM v_pg_docentes;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_pg_usuarios (id, nombre_1, nombre_2, apellido_1, apellido_2, fecha_nacimiento, fecha_registro, centro_id)
  SELECT usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
         fecha_nacimiento, fecha_registro, id_centro_regional
    FROM v_pg_usuarios;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_docentes (id, codigo, persona_id)
  SELECT id_docente, codigo_docente, id_persona FROM v_ora_docentes;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_personas (id, genero_id, nombre_1, fecha_nacimiento)
  SELECT id_persona, id_genero, nombre_1, fecha_nacimiento FROM v_ora_personas;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_generos (id, nombre)
  SELECT id_genero, nombre_genero FROM v_ora_generos;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_docente;

  -- Conformacion (opcion A): se empareja el N-esimo docente de Postgres con el N-esimo de Oracle,
  -- ordenando ambos por fecha de nacimiento y primer nombre (datos que comparten las dos fuentes).
  MERGE INTO dim_docente d
  USING (SELECT LOWER(TRIM(pd.id)) AS docente_id,
                od.id        AS docente_id_ora,
                od.codigo    AS codigo_docente,
                TRIM(REGEXP_REPLACE(u.nombre_1 || ' ' || u.nombre_2 || ' ' || u.apellido_1 || ' ' || u.apellido_2, ' +', ' ')) AS nombre_completo,
                g.nombre     AS genero,
                u.fecha_nacimiento,
                NVL(c.centro_key, 0) AS centro_key
           FROM (SELECT a.id, a.usuario_id,
                        ROW_NUMBER() OVER (ORDER BY uu.fecha_nacimiento, uu.nombre_1, TRIM(a.id)) AS rn
                   FROM stg_pg_docentes a
                   JOIN stg_pg_usuarios uu ON TRIM(uu.id) = TRIM(a.usuario_id)) pd
           JOIN stg_pg_usuarios u        ON TRIM(u.id) = TRIM(pd.usuario_id)
           LEFT JOIN (SELECT b.id, b.codigo, b.persona_id,
                             ROW_NUMBER() OVER (ORDER BY pp.fecha_nacimiento, pp.nombre_1, b.id) AS rn
                        FROM stg_ora_docentes b
                        JOIN stg_ora_personas pp ON pp.id = b.persona_id) od ON od.rn = pd.rn
           LEFT JOIN stg_ora_personas op ON op.id = od.persona_id
           LEFT JOIN stg_ora_generos g   ON g.id = op.genero_id
           LEFT JOIN dim_centro_regional c ON c.centro_id = LOWER(TRIM(u.centro_id))) s
     ON (d.docente_id = s.docente_id)
   WHEN MATCHED THEN UPDATE SET
        d.docente_id_ora = s.docente_id_ora,
        d.codigo_docente = s.codigo_docente, d.nombre_completo = s.nombre_completo, d.genero = s.genero,
        d.fecha_nacimiento = s.fecha_nacimiento, d.centro_key = s.centro_key
   WHEN NOT MATCHED THEN INSERT (docente_id, docente_id_ora, codigo_docente, nombre_completo, genero, fecha_nacimiento, centro_key)
        VALUES (s.docente_id, s.docente_id_ora, s.codigo_docente, s.nombre_completo, s.genero, s.fecha_nacimiento, s.centro_key);
  v_total := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_docente;

  COMMIT;
  v_n := v_desp - v_antes;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_n, v_total - v_n);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_docente;
/

-- ---------------------------------------------------------------------
-- 6) etl_dim_estudiante  (Postgres: estudiantes + usuarios; Oracle: alumno, personas, generos)
--    La llave de negocio es el numero de cuenta (igual en Postgres, Oracle y Mongo).
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_estudiante AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_estudiante';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_n     NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_estudiantes (id, numero_cuenta, usuario_id)
  SELECT id_estudiante, numero_cuenta, usuario_id FROM v_pg_estudiantes;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_pg_usuarios (id, nombre_1, nombre_2, apellido_1, apellido_2, fecha_nacimiento, fecha_registro, centro_id)
  SELECT usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
         fecha_nacimiento, fecha_registro, id_centro_regional
    FROM v_pg_usuarios;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_alumno (numero_cuenta, persona_id)
  SELECT numero_cuenta, id_persona FROM v_ora_alumno;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_personas (id, genero_id, nombre_1, fecha_nacimiento)
  SELECT id_persona, id_genero, nombre_1, fecha_nacimiento FROM v_ora_personas;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_generos (id, nombre)
  SELECT id_genero, nombre_genero FROM v_ora_generos;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_estudiante;

  -- Conformacion (opcion A): las dos poblaciones de 30000 estudiantes no comparten llave.
  -- Se empareja el N-esimo numero de cuenta de Postgres con el N-esimo de Oracle (orden por cuenta).
  MERGE INTO dim_estudiante d
  USING (SELECT pe.numero_cuenta,
                oa.numero_cuenta AS numero_cuenta_ora,
                TRIM(REGEXP_REPLACE(u.nombre_1 || ' ' || u.nombre_2 || ' ' || u.apellido_1 || ' ' || u.apellido_2, ' +', ' ')) AS nombre_completo,
                g.nombre AS genero,
                u.fecha_nacimiento,
                EXTRACT(YEAR FROM u.fecha_registro) AS anio_ingreso,
                NVL(c.centro_key, 0) AS centro_key
           FROM (SELECT x.*, ROW_NUMBER() OVER (ORDER BY x.numero_cuenta) AS rn FROM stg_pg_estudiantes x) pe
           JOIN stg_pg_usuarios u         ON TRIM(u.id) = TRIM(pe.usuario_id)
           LEFT JOIN (SELECT y.*, ROW_NUMBER() OVER (ORDER BY y.numero_cuenta) AS rn FROM stg_ora_alumno y) oa
                                          ON oa.rn = pe.rn
           LEFT JOIN stg_ora_personas op  ON op.id = oa.persona_id
           LEFT JOIN stg_ora_generos g    ON g.id = op.genero_id
           LEFT JOIN dim_centro_regional c ON c.centro_id = LOWER(TRIM(u.centro_id))) s
     ON (d.numero_cuenta = s.numero_cuenta)
   WHEN MATCHED THEN UPDATE SET
        d.numero_cuenta_ora = s.numero_cuenta_ora,
        d.nombre_completo = s.nombre_completo, d.genero = s.genero, d.fecha_nacimiento = s.fecha_nacimiento,
        d.anio_ingreso = s.anio_ingreso, d.centro_key = s.centro_key
   WHEN NOT MATCHED THEN INSERT (numero_cuenta, numero_cuenta_ora, nombre_completo, genero, fecha_nacimiento, anio_ingreso, centro_key)
        VALUES (s.numero_cuenta, s.numero_cuenta_ora, s.nombre_completo, s.genero, s.fecha_nacimiento, s.anio_ingreso, s.centro_key);
  v_total := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_estudiante;

  COMMIT;
  v_n := v_desp - v_antes;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_n, v_total - v_n);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_estudiante;
/

-- ---------------------------------------------------------------------
-- 7) etl_dim_seccion (secciones de Postgres + clases ofertadas de Oracle, que son las secciones de Mongo)  (Postgres: secciones; requiere dim_clase, dim_docente y dim_centro_regional ya cargadas)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE etl_dim_seccion AS
  c_proc CONSTANT VARCHAR2(60) := 'etl_dim_seccion';
  v_log   NUMBER;
  v_leidas NUMBER := 0;
  v_n     NUMBER := 0;
  v_total NUMBER := 0;
  v_antes NUMBER := 0;
  v_desp  NUMBER := 0;
  v_err   VARCHAR2(4000);
BEGIN
  v_log := pkg_etl.iniciar(c_proc);

  INSERT INTO stg_pg_secciones (id, seccion, hora_inicio, hora_fin, docente_id, clase_id, centro_id)
  SELECT id_seccion, seccion, hora_inicio, hora_finalizacion, id_docente, id_clase, id_centro_regional
    FROM v_pg_secciones;
  v_leidas := SQL%ROWCOUNT;

  INSERT INTO stg_ora_clases (id_clase, id_asignatura, id_docente)
  SELECT id_clase, id_asignatura, id_docente FROM v_ora_clases;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  INSERT INTO stg_ora_asignatura (id, codigo)
  SELECT id_asignatura, codigo_asignatura FROM v_ora_asignatura;
  v_leidas := v_leidas + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_antes FROM dim_seccion;

  MERGE INTO dim_seccion d USING v_dim_seccion_pg x ON (d.seccion_id = x.seccion_id)
  WHEN MATCHED THEN UPDATE SET d.codigo_seccion = x.codigo_seccion, d.hora_inicio = x.hora_inicio, d.hora_fin = x.hora_fin, d.clase_key = x.clase_key, d.docente_key = x.docente_key, d.centro_key = x.centro_key
  WHEN NOT MATCHED THEN INSERT (seccion_id, codigo_seccion, hora_inicio, hora_fin, clase_key, docente_key, centro_key) VALUES (x.seccion_id, x.codigo_seccion, x.hora_inicio, x.hora_fin, x.clase_key, x.docente_key, x.centro_key);
  v_total := SQL%ROWCOUNT;

  MERGE INTO dim_seccion d USING v_dim_seccion_ora y ON (d.seccion_id = y.seccion_id)
  WHEN MATCHED THEN UPDATE SET d.clase_key = y.clase_key, d.docente_key = y.docente_key, d.centro_key = y.centro_key
  WHEN NOT MATCHED THEN INSERT (seccion_id, clase_key, docente_key, centro_key) VALUES (y.seccion_id, y.clase_key, y.docente_key, y.centro_key);
  v_total := v_total + SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_desp FROM dim_seccion;

  COMMIT;
  v_n := v_desp - v_antes;
  pkg_etl.finalizar(v_log, 'EXITO', v_leidas, v_n, v_total - v_n);
EXCEPTION
  WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    ROLLBACK;
    pkg_etl.finalizar(v_log, 'ERROR', v_leidas, 0, 0, v_err);
    RAISE;
END etl_dim_seccion;
/

SHOW ERRORS
SELECT object_name, status FROM user_objects WHERE object_type = 'PROCEDURE' ORDER BY object_name;
