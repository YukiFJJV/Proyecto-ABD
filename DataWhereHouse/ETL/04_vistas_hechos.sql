-- =====================================================================
-- 05: vistas locales para los ETL de hechos (Postgres matricula, Oracle y Mongo).
-- Ejecutar como dwh:  @04_vistas_hechos.sql
-- =====================================================================
SET DEFINE OFF;

-- ---------- Postgres ----------
CREATE OR REPLACE VIEW v_pg_matricula AS
SELECT "id_estudiante" AS id_estudiante, "id_seccion" AS id_seccion,
       "fecha_registro" AS fecha_registro, "periodos_academicos_id_periodo" AS id_periodo
  FROM "estudiantes_x_secciones"@lnk_pg_citus;

-- ---------- Oracle fuente ----------
CREATE OR REPLACE VIEW v_ora_asignatura AS
SELECT id_asignatura, codigo_asignatura, nombre_asignatura FROM asignatura@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_clases AS
SELECT id_clase, asignatura_id_asignatura AS id_asignatura, docentes_id_docente AS id_docente,
       codigo_clase, cupos_maximos FROM clases@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_estados_clases AS
SELECT id_estado_clase, nombre_estado_clase FROM estados_clases@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_alumons_clases AS
SELECT id_alumnos_clases, clases_id_clase AS id_clase, alumno_numero_cuenta AS numero_cuenta,
       nota_final, estados_clases_id_estado_clase AS id_estado_clase
  FROM alumons_clases@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_tipos_contratos AS
SELECT id_contrato AS id_tipo_contrato, tipo_contrato FROM tipos_contratos@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_contratos AS
SELECT id_contrato, salario, fecha_contratacion, fecha_fin_contrato,
       docentes_id_docente AS id_docente, centro_regional_id_centro AS id_centro,
       tipos_contratos_id_contrato AS id_tipo_contrato
  FROM contratos@lnk_oracle_fuente;

-- ---------- Mongo (vistas aplanadas del puente, via lnk_mongo) ----------
CREATE OR REPLACE VIEW v_mdb_evaluaciones AS
SELECT "evaluacion_id" AS evaluacion_id, "periodo_id" AS periodo_id, "seccion_id" AS seccion_id,
       "clase_id" AS clase_id, "clase_codigo" AS clase_codigo, "estudiante_id" AS estudiante_id,
       "docente_id" AS docente_id, "nota_final" AS nota_final, "resultado" AS resultado,
       "tiene_reposicion" AS tiene_reposicion, "creado_en" AS creado_en
  FROM "vw_evaluaciones"@lnk_mongo;

CREATE OR REPLACE VIEW v_mdb_parciales AS
SELECT "evaluacion_id" AS evaluacion_id, "periodo_id" AS periodo_id, "seccion_id" AS seccion_id,
       "estudiante_id" AS estudiante_id, "numero" AS numero, "nota" AS nota, "peso" AS peso, "fecha" AS fecha
  FROM "vw_evaluaciones_parciales"@lnk_mongo;

CREATE OR REPLACE VIEW v_mdb_valoraciones AS
SELECT "valoracion_id" AS valoracion_id, "periodo_id" AS periodo_id, "seccion_id" AS seccion_id,
       "clase_id" AS clase_id, "docente_id" AS docente_id, "matriculados" AS matriculados,
       "respondieron" AS respondieron, "promedio_general" AS promedio_general,
       "dominio_tematico" AS dominio_tematico, "metodologia" AS metodologia, "puntualidad" AS puntualidad,
       "trato" AS trato, "evaluacion" AS evaluacion, "dist_1" AS dist_1, "dist_2" AS dist_2,
       "dist_3" AS dist_3, "dist_4" AS dist_4, "dist_5" AS dist_5,
       "cantidad_comentarios" AS cantidad_comentarios, "cerrada_en" AS cerrada_en
  FROM "vw_valoraciones"@lnk_mongo;

CREATE OR REPLACE VIEW v_mdb_expedientes AS
SELECT "estudiante_id" AS estudiante_id, "iag" AS iag, "estado_academico" AS estado_academico,
       "total_aprobadas" AS total_aprobadas, "total_periodos" AS total_periodos,
       "actualizado_en" AS actualizado_en
  FROM "vw_expedientes"@lnk_mongo;

CREATE OR REPLACE VIEW v_mdb_bitacora AS
SELECT "bitacora_id" AS bitacora_id, "tipo" AS tipo, "periodo_id" AS periodo_id, "seccion_id" AS seccion_id,
       "clase_id" AS clase_id, "estudiante_id" AS estudiante_id, "actor_rol" AS actor_rol,
       "nota_anterior" AS nota_anterior, "nota_nueva" AS nota_nueva, "fecha" AS fecha
  FROM "vw_bitacora"@lnk_mongo;

-- Prueba rapida: cada vista debe devolver filas
SELECT 'v_pg_matricula' vista, COUNT(*) filas FROM v_pg_matricula UNION ALL
SELECT 'v_ora_asignatura', COUNT(*) FROM v_ora_asignatura UNION ALL
SELECT 'v_ora_clases', COUNT(*) FROM v_ora_clases UNION ALL
SELECT 'v_ora_estados_clases', COUNT(*) FROM v_ora_estados_clases UNION ALL
SELECT 'v_ora_alumons_clases', COUNT(*) FROM v_ora_alumons_clases UNION ALL
SELECT 'v_ora_tipos_contratos', COUNT(*) FROM v_ora_tipos_contratos UNION ALL
SELECT 'v_ora_contratos', COUNT(*) FROM v_ora_contratos UNION ALL
SELECT 'v_mdb_evaluaciones', COUNT(*) FROM v_mdb_evaluaciones UNION ALL
SELECT 'v_mdb_parciales', COUNT(*) FROM v_mdb_parciales UNION ALL
SELECT 'v_mdb_valoraciones', COUNT(*) FROM v_mdb_valoraciones UNION ALL
SELECT 'v_mdb_expedientes', COUNT(*) FROM v_mdb_expedientes UNION ALL
SELECT 'v_mdb_bitacora', COUNT(*) FROM v_mdb_bitacora;
