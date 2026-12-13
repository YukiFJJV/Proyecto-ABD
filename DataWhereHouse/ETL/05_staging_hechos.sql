-- =====================================================================
-- 06: tablas de staging (temporales) para los ETL de hechos y para las secciones de Oracle.
-- Ejecutar como dwh, ANTES de crear los ETL (07 y 08):  @05_staging_hechos.sql
-- Los ids llegan por el gateway con relleno, por eso son VARCHAR2 anchos y los ETL aplican TRIM.
-- =====================================================================
CREATE GLOBAL TEMPORARY TABLE stg_ora_clases (id_clase VARCHAR2(36), id_asignatura VARCHAR2(36), id_docente VARCHAR2(36)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_ora_asignatura (id VARCHAR2(36), codigo VARCHAR2(50)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_ora_estados (id VARCHAR2(36), nombre VARCHAR2(50)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_ora_alumons (id VARCHAR2(36), id_clase VARCHAR2(36), numero_cuenta VARCHAR2(30), nota_final NUMBER, id_estado VARCHAR2(36)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_ora_tipos (id VARCHAR2(36), tipo VARCHAR2(50)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_ora_contratos (id VARCHAR2(36), salario NUMBER, fecha_contratacion DATE, fecha_fin DATE, id_docente VARCHAR2(36), id_centro VARCHAR2(36), id_tipo VARCHAR2(36)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_matricula (id_estudiante VARCHAR2(200), id_seccion VARCHAR2(200), fecha DATE, id_periodo VARCHAR2(200)) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_mdb_evaluaciones (evaluacion_id VARCHAR2(200), periodo_id VARCHAR2(200), seccion_id VARCHAR2(200), clase_id VARCHAR2(200), clase_codigo VARCHAR2(100), estudiante_id VARCHAR2(100), docente_id VARCHAR2(200), nota_final NUMBER, resultado VARCHAR2(100), tiene_reposicion NUMBER, creado_en TIMESTAMP) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_mdb_parciales (evaluacion_id VARCHAR2(200), periodo_id VARCHAR2(200), seccion_id VARCHAR2(200), estudiante_id VARCHAR2(100), numero NUMBER, nota NUMBER, peso NUMBER, fecha TIMESTAMP) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_mdb_valoraciones (valoracion_id VARCHAR2(200), periodo_id VARCHAR2(200), seccion_id VARCHAR2(200), clase_id VARCHAR2(200), docente_id VARCHAR2(200), matriculados NUMBER, respondieron NUMBER, promedio_general NUMBER, dominio_tematico NUMBER, metodologia NUMBER, puntualidad NUMBER, trato NUMBER, evaluacion NUMBER, dist_1 NUMBER, dist_2 NUMBER, dist_3 NUMBER, dist_4 NUMBER, dist_5 NUMBER, cantidad_comentarios NUMBER, cerrada_en TIMESTAMP) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_mdb_expedientes (estudiante_id VARCHAR2(100), iag NUMBER, estado_academico VARCHAR2(100), total_aprobadas NUMBER, total_periodos NUMBER, actualizado_en TIMESTAMP) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE stg_mdb_bitacora (bitacora_id VARCHAR2(200), tipo VARCHAR2(200), periodo_id VARCHAR2(200), seccion_id VARCHAR2(200), clase_id VARCHAR2(200), estudiante_id VARCHAR2(100), actor_rol VARCHAR2(100), nota_anterior NUMBER, nota_nueva NUMBER, fecha TIMESTAMP) ON COMMIT DELETE ROWS;
