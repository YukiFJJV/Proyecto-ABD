-- =====================================================================
-- DWH (Oracle 21c XE, esquema dwh, XEPDB1) - Modelo en estrella
-- Fuentes: PG = Postgres+Citus (lnk_pg_citus), ORA = Oracle fuente (lnk_oracle_fuente),
--          MDB = Mongo via puente (lnk_mongo)
-- Ejecutar conectado como dwh:  @01_ddl_dwh.sql
-- Requiere: CREATE TABLE, CREATE PROCEDURE, CREATE JOB, cuota en el tablespace USERS
-- (si falta cuota, como SYSTEM en XEPDB1:  ALTER USER dwh QUOTA UNLIMITED ON USERS;)
-- =====================================================================
SET DEFINE OFF;

-- =====================================================================
-- 1. CONTROL Y LOG DE EJECUCION DE LOS ETL (requisitos 6 y 7)
-- =====================================================================
CREATE TABLE etl_log (
  log_id            NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  proceso           VARCHAR2(60)  NOT NULL,
  tipo_carga        VARCHAR2(12)  NOT NULL,
  fecha_inicio      TIMESTAMP     NOT NULL,
  fecha_fin         TIMESTAMP,
  estado            VARCHAR2(15)  NOT NULL,
  filas_leidas      NUMBER        DEFAULT 0,
  filas_insertadas  NUMBER        DEFAULT 0,
  filas_actualizadas NUMBER       DEFAULT 0,
  mensaje_error     VARCHAR2(4000),
  CONSTRAINT ck_etl_log_tipo   CHECK (tipo_carga IN ('INCREMENTAL','VOLATIL')),
  CONSTRAINT ck_etl_log_estado CHECK (estado IN ('EN_EJECUCION','EXITO','ERROR'))
);
CREATE INDEX ix_etl_log_proceso ON etl_log (proceso, fecha_inicio);

-- Marca de agua de cada ETL (para las cargas incrementales) y catalogo de los 15 procesos.
CREATE TABLE etl_control (
  proceso           VARCHAR2(60)  PRIMARY KEY,
  tipo_carga        VARCHAR2(12)  NOT NULL,
  fuente            VARCHAR2(10)  NOT NULL,
  tabla_destino     VARCHAR2(40)  NOT NULL,
  tabla_resumen     VARCHAR2(40),               -- tabla agg_* que el ETL recalcula al terminar
  ultima_marca      TIMESTAMP,
  ultima_ejecucion  TIMESTAMP,
  CONSTRAINT ck_etl_control_tipo   CHECK (tipo_carga IN ('INCREMENTAL','VOLATIL')),
  CONSTRAINT ck_etl_control_fuente CHECK (fuente IN ('PG','ORA','MDB','PG+ORA','GENERADA'))
);

INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_tiempo', 'VOLATIL', 'GENERADA', 'dim_tiempo', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_periodo', 'VOLATIL', 'PG', 'dim_periodo', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_centro_regional', 'VOLATIL', 'PG+ORA', 'dim_centro_regional', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_clase', 'VOLATIL', 'PG', 'dim_clase', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_docente', 'VOLATIL', 'PG+ORA', 'dim_docente', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_estudiante', 'VOLATIL', 'PG+ORA', 'dim_estudiante', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_dim_seccion', 'VOLATIL', 'PG', 'dim_seccion', NULL);
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_historial_clase', 'VOLATIL', 'ORA', 'fact_historial_clase', 'agg_historial_clase');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_contrato_docente', 'VOLATIL', 'ORA', 'fact_contrato_docente', 'agg_planilla_centro');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_expediente_estudiante', 'VOLATIL', 'MDB', 'fact_expediente_estudiante', 'agg_expediente_cohorte');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_matricula', 'INCREMENTAL', 'PG', 'fact_matricula', 'agg_matricula_periodo');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_evaluacion', 'INCREMENTAL', 'MDB', 'fact_evaluacion', 'agg_rendimiento_estudiante_periodo');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_parcial', 'INCREMENTAL', 'MDB', 'fact_parcial', 'agg_rendimiento_seccion');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_valoracion_docente', 'INCREMENTAL', 'MDB', 'fact_valoracion_docente', 'agg_docente_periodo');
INSERT INTO etl_control (proceso, tipo_carga, fuente, tabla_destino, tabla_resumen) VALUES ('etl_fact_bitacora_nota', 'INCREMENTAL', 'MDB', 'fact_bitacora_nota', 'agg_bitacora_periodo');
COMMIT;

-- =====================================================================
-- 2. DIMENSIONES (clave sustituta + clave de negocio unica)
--    La fila con clave 0 es el miembro "Desconocido": evita huerfanos en los hechos.
-- =====================================================================
CREATE TABLE dim_tiempo (
  tiempo_key     NUMBER(8)    PRIMARY KEY,          -- AAAAMMDD
  fecha          DATE         UNIQUE,
  anio           NUMBER(4),
  trimestre      NUMBER(1),
  mes            NUMBER(2),
  nombre_mes     VARCHAR2(15),
  dia            NUMBER(2),
  dia_semana     NUMBER(1),
  nombre_dia     VARCHAR2(15),
  es_fin_semana  NUMBER(1)
);

CREATE TABLE dim_periodo (
  periodo_key    NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  periodo_id     VARCHAR2(36) NOT NULL UNIQUE,       -- uuid en minusculas (PG y MDB)
  anio           NUMBER(4),
  numero_pac     NUMBER(1),
  nombre_periodo VARCHAR2(20) NOT NULL,              -- p.ej. 2019-2-PAC
  fecha_inicio   DATE,
  fecha_fin      DATE
);

CREATE TABLE dim_centro_regional (
  centro_key     NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  centro_id      VARCHAR2(36) NOT NULL UNIQUE,
  nombre_centro  VARCHAR2(100) NOT NULL,
  codigo_centro  VARCHAR2(50),
  ciudad         VARCHAR2(100),
  departamento   VARCHAR2(100)
);

CREATE TABLE dim_clase (
  clase_key      NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  clase_id       VARCHAR2(36) NOT NULL UNIQUE,       -- = PG clases.id_clase = ORA asignatura.id_asignatura = MDB claseId
  codigo_clase   VARCHAR2(10),
  nombre_clase   VARCHAR2(150) NOT NULL,
  uv             NUMBER(2),
  facultad       VARCHAR2(100)                       -- facultad desnormalizada
);

CREATE TABLE dim_docente (
  docente_key     NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  docente_id      VARCHAR2(36) NOT NULL UNIQUE,
  docente_id_ora  VARCHAR2(36),                       -- = ORA docentes.id_docente = MDB docenteId (emparejado N-esimo)
  codigo_docente  VARCHAR2(30),
  nombre_completo VARCHAR2(200) NOT NULL,
  genero          VARCHAR2(50),
  fecha_nacimiento DATE,
  centro_key      NUMBER REFERENCES dim_centro_regional (centro_key)
);

CREATE TABLE dim_estudiante (
  estudiante_key  NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  numero_cuenta   VARCHAR2(11) NOT NULL UNIQUE,      -- cuenta de Postgres (matricula)
  numero_cuenta_ora VARCHAR2(11),                    -- = ORA alumno.numero_cuenta = MDB estudianteId (emparejado N-esimo)
  nombre_completo VARCHAR2(200) NOT NULL,
  genero          VARCHAR2(50),
  fecha_nacimiento DATE,
  anio_ingreso    NUMBER(4),                         -- anio de registro del usuario en Postgres
  centro_key      NUMBER REFERENCES dim_centro_regional (centro_key)
);

CREATE TABLE dim_seccion (
  seccion_key     NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  seccion_id      VARCHAR2(36) NOT NULL UNIQUE,
  codigo_seccion  VARCHAR2(4),
  hora_inicio     VARCHAR2(4),
  hora_fin        VARCHAR2(4),
  clase_key       NUMBER REFERENCES dim_clase (clase_key),
  docente_key     NUMBER REFERENCES dim_docente (docente_key),
  centro_key      NUMBER REFERENCES dim_centro_regional (centro_key)
);

INSERT INTO dim_tiempo (tiempo_key, nombre_mes, nombre_dia) VALUES (0, 'Desconocido', 'Desconocido');
INSERT INTO dim_periodo (periodo_key, periodo_id, nombre_periodo) VALUES (0, '0', 'Desconocido');
INSERT INTO dim_centro_regional (centro_key, centro_id, nombre_centro) VALUES (0, '0', 'Desconocido');
INSERT INTO dim_clase (clase_key, clase_id, nombre_clase) VALUES (0, '0', 'Desconocido');
INSERT INTO dim_docente (docente_key, docente_id, nombre_completo) VALUES (0, '0', 'Desconocido');
INSERT INTO dim_estudiante (estudiante_key, numero_cuenta, nombre_completo) VALUES (0, '0', 'Desconocido');
INSERT INTO dim_seccion (seccion_key, seccion_id) VALUES (0, '0');
COMMIT;

-- =====================================================================
-- 3. HECHOS
-- =====================================================================

-- 3.1 Matriculas (PG estudiantes_x_secciones) - INCREMENTAL por fecha_registro
CREATE TABLE fact_matricula (
  estudiante_key NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  seccion_key    NUMBER NOT NULL REFERENCES dim_seccion (seccion_key),
  clase_key      NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  docente_key    NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  centro_key     NUMBER NOT NULL REFERENCES dim_centro_regional (centro_key),
  periodo_key    NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  tiempo_key     NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),
  matriculas     NUMBER(1) DEFAULT 1 NOT NULL,
  fecha_carga    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT uq_fact_matricula UNIQUE (estudiante_key, seccion_key)
);
CREATE INDEX ix_fmat_periodo ON fact_matricula (periodo_key);
CREATE INDEX ix_fmat_clase   ON fact_matricula (clase_key);
CREATE INDEX ix_fmat_docente ON fact_matricula (docente_key);
CREATE INDEX ix_fmat_centro  ON fact_matricula (centro_key);
CREATE INDEX ix_fmat_tiempo  ON fact_matricula (tiempo_key);

-- 3.2 Historial de clases aprobadas/reprobadas (ORA alumons_clases) - VOLATIL
CREATE TABLE fact_historial_clase (
  historial_id   VARCHAR2(36) NOT NULL UNIQUE,
  estudiante_key NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  clase_key      NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  docente_key    NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  estado         VARCHAR2(20) NOT NULL,
  es_aprobada    NUMBER(1) NOT NULL,
  nota_final     NUMBER(5,2),
  fecha_carga    DATE DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_fhis_estudiante ON fact_historial_clase (estudiante_key);
CREATE INDEX ix_fhis_clase      ON fact_historial_clase (clase_key);
CREATE INDEX ix_fhis_docente    ON fact_historial_clase (docente_key);

-- 3.3 Contratos docentes / planilla (ORA contratos) - VOLATIL
CREATE TABLE fact_contrato_docente (
  contrato_id        VARCHAR2(36) NOT NULL UNIQUE,
  docente_key        NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  centro_key         NUMBER NOT NULL REFERENCES dim_centro_regional (centro_key),
  tiempo_key         NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),   -- fecha de contratacion
  tipo_contrato      VARCHAR2(50) NOT NULL,
  salario            NUMBER(10,2) NOT NULL,
  fecha_fin_contrato DATE,
  fecha_carga        DATE DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_fcon_docente ON fact_contrato_docente (docente_key);
CREATE INDEX ix_fcon_centro  ON fact_contrato_docente (centro_key);

-- 3.4 Expedientes: snapshot por estudiante (MDB expedientes_academicos) - VOLATIL
CREATE TABLE fact_expediente_estudiante (
  estudiante_key   NUMBER NOT NULL UNIQUE REFERENCES dim_estudiante (estudiante_key),
  tiempo_key       NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),     -- actualizado_en
  iag              NUMBER(5,2),
  estado_academico VARCHAR2(30) NOT NULL,
  total_aprobadas  NUMBER(4) NOT NULL,
  total_periodos   NUMBER(3) NOT NULL,
  fecha_carga      DATE DEFAULT SYSDATE NOT NULL
);

-- 3.5 Evaluaciones de notas por estudiante y seccion (MDB evaluaciones) - INCREMENTAL por creado_en
CREATE TABLE fact_evaluacion (
  evaluacion_id    VARCHAR2(60) NOT NULL UNIQUE,
  estudiante_key   NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  seccion_key      NUMBER NOT NULL REFERENCES dim_seccion (seccion_key),
  clase_key        NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  docente_key      NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  periodo_key      NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  tiempo_key       NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),
  nota_final       NUMBER(6,2),
  resultado        VARCHAR2(30) NOT NULL,
  tiene_reposicion NUMBER(1) NOT NULL,
  creado_en        TIMESTAMP,
  fecha_carga      DATE DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_feva_estudiante ON fact_evaluacion (estudiante_key);
CREATE INDEX ix_feva_seccion    ON fact_evaluacion (seccion_key);
CREATE INDEX ix_feva_clase      ON fact_evaluacion (clase_key);
CREATE INDEX ix_feva_docente    ON fact_evaluacion (docente_key);
CREATE INDEX ix_feva_periodo    ON fact_evaluacion (periodo_key);

-- 3.6 Parciales (MDB evaluaciones.parciales aplanado) - INCREMENTAL por fecha del parcial
CREATE TABLE fact_parcial (
  evaluacion_id  VARCHAR2(60) NOT NULL,
  numero         NUMBER(1) NOT NULL,
  estudiante_key NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  seccion_key    NUMBER NOT NULL REFERENCES dim_seccion (seccion_key),
  periodo_key    NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  tiempo_key     NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),
  nota           NUMBER(6,2),
  peso           NUMBER(6,2),
  fecha_carga    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT uq_fact_parcial UNIQUE (evaluacion_id, numero)
);
CREATE INDEX ix_fpar_estudiante ON fact_parcial (estudiante_key);
CREATE INDEX ix_fpar_seccion    ON fact_parcial (seccion_key);
CREATE INDEX ix_fpar_periodo    ON fact_parcial (periodo_key);

-- 3.7 Valoracion del docente por seccion (MDB valoraciones_docentes) - INCREMENTAL por cerrada_en
CREATE TABLE fact_valoracion_docente (
  valoracion_id    VARCHAR2(60) NOT NULL UNIQUE,
  seccion_key      NUMBER NOT NULL REFERENCES dim_seccion (seccion_key),
  docente_key      NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  clase_key        NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  periodo_key      NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  tiempo_key       NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),
  matriculados     NUMBER(6),
  respondieron     NUMBER(6),
  promedio_general NUMBER(4,2),
  dominio_tematico NUMBER(4,2),
  metodologia      NUMBER(4,2),
  puntualidad      NUMBER(4,2),
  trato            NUMBER(4,2),
  evaluacion       NUMBER(4,2),
  dist_1           NUMBER(6),
  dist_2           NUMBER(6),
  dist_3           NUMBER(6),
  dist_4           NUMBER(6),
  dist_5           NUMBER(6),
  cantidad_comentarios NUMBER(4),
  cerrada_en       TIMESTAMP,
  fecha_carga      DATE DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_fval_docente ON fact_valoracion_docente (docente_key);
CREATE INDEX ix_fval_periodo ON fact_valoracion_docente (periodo_key);
CREATE INDEX ix_fval_clase   ON fact_valoracion_docente (clase_key);

-- 3.8 Bitacora de cambios de nota (MDB bitacora_calificaciones) - INCREMENTAL por fecha
CREATE TABLE fact_bitacora_nota (
  bitacora_id    VARCHAR2(60) NOT NULL UNIQUE,
  estudiante_key NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  seccion_key    NUMBER NOT NULL REFERENCES dim_seccion (seccion_key),
  clase_key      NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  periodo_key    NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  tiempo_key     NUMBER(8) NOT NULL REFERENCES dim_tiempo (tiempo_key),
  tipo           VARCHAR2(50) NOT NULL,
  actor_rol      VARCHAR2(30),
  nota_anterior  NUMBER(6,2),
  nota_nueva     NUMBER(6,2),
  diferencia     NUMBER(6,2),
  fecha_evento   TIMESTAMP,
  fecha_carga    DATE DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_fbit_estudiante ON fact_bitacora_nota (estudiante_key);
CREATE INDEX ix_fbit_periodo    ON fact_bitacora_nota (periodo_key);
CREATE INDEX ix_fbit_clase      ON fact_bitacora_nota (clase_key);


-- =====================================================================
-- 4. TABLAS DE RESUMEN (agg_*)
--    Cada ETL de hechos las recalcula completas al terminar (TRUNCATE + INSERT ... GROUP BY
--    sobre las tablas fact_* del propio DWH), asi son idempotentes aunque la carga sea incremental.
--    Son las tablas que consumen los reportes y tableros de Power BI.
-- =====================================================================

-- 4.1 Matriculas por periodo, centro, clase y docente   (lo llena etl_fact_matricula)
CREATE TABLE agg_matricula_periodo (
  periodo_key      NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  centro_key       NUMBER NOT NULL REFERENCES dim_centro_regional (centro_key),
  clase_key        NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  docente_key      NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  total_matriculas NUMBER NOT NULL,
  total_estudiantes NUMBER NOT NULL,
  total_secciones  NUMBER NOT NULL,
  fecha_calculo    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_matricula_periodo PRIMARY KEY (periodo_key, centro_key, clase_key, docente_key)
);

-- 4.2 Rendimiento de cada estudiante por periodo         (lo llena etl_fact_evaluacion)
CREATE TABLE agg_rendimiento_estudiante_periodo (
  estudiante_key   NUMBER NOT NULL REFERENCES dim_estudiante (estudiante_key),
  periodo_key      NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  clases_cursadas  NUMBER NOT NULL,
  aprobadas        NUMBER NOT NULL,
  reprobadas       NUMBER NOT NULL,
  con_reposicion   NUMBER NOT NULL,
  promedio_nota    NUMBER(6,2),
  nota_minima      NUMBER(6,2),
  nota_maxima      NUMBER(6,2),
  fecha_calculo    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_rend_est_periodo PRIMARY KEY (estudiante_key, periodo_key)
);

-- 4.3 Rendimiento por seccion (incluye promedio de cada parcial)  (lo llena etl_fact_parcial)
CREATE TABLE agg_rendimiento_seccion (
  seccion_key        NUMBER NOT NULL PRIMARY KEY REFERENCES dim_seccion (seccion_key),
  periodo_key        NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  clase_key          NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  docente_key        NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  total_estudiantes  NUMBER NOT NULL,
  aprobados          NUMBER NOT NULL,
  reprobados         NUMBER NOT NULL,
  tasa_aprobacion    NUMBER(5,2),
  promedio_nota_final NUMBER(6,2),
  promedio_parcial_1 NUMBER(6,2),
  promedio_parcial_2 NUMBER(6,2),
  promedio_parcial_3 NUMBER(6,2),
  fecha_calculo      DATE DEFAULT SYSDATE NOT NULL
);

-- 4.4 Desempeno del docente por periodo: valoracion + rendimiento de sus estudiantes (lo llena etl_fact_valoracion_docente)
CREATE TABLE agg_docente_periodo (
  docente_key          NUMBER NOT NULL REFERENCES dim_docente (docente_key),
  periodo_key          NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  total_secciones      NUMBER NOT NULL,
  total_estudiantes    NUMBER,
  tasa_aprobacion      NUMBER(5,2),
  promedio_nota_estudiantes NUMBER(6,2),
  valoracion_promedio  NUMBER(4,2),
  total_respondieron   NUMBER,
  total_matriculados   NUMBER,
  participacion_pct    NUMBER(5,2),
  fecha_calculo        DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_docente_periodo PRIMARY KEY (docente_key, periodo_key)
);

-- 4.5 Cambios de nota por periodo, clase y tipo             (lo llena etl_fact_bitacora_nota)
CREATE TABLE agg_bitacora_periodo (
  periodo_key        NUMBER NOT NULL REFERENCES dim_periodo (periodo_key),
  clase_key          NUMBER NOT NULL REFERENCES dim_clase (clase_key),
  tipo               VARCHAR2(50) NOT NULL,
  total_cambios      NUMBER NOT NULL,
  suma_diferencia    NUMBER(10,2),
  promedio_diferencia NUMBER(6,2),
  fecha_calculo      DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_bitacora_periodo PRIMARY KEY (periodo_key, clase_key, tipo)
);

-- 4.6 Historial aprobado/reprobado por clase                (lo llena etl_fact_historial_clase)
CREATE TABLE agg_historial_clase (
  clase_key        NUMBER NOT NULL PRIMARY KEY REFERENCES dim_clase (clase_key),
  total_cursos     NUMBER NOT NULL,
  aprobados        NUMBER NOT NULL,
  reprobados       NUMBER NOT NULL,
  tasa_aprobacion  NUMBER(5,2),
  fecha_calculo    DATE DEFAULT SYSDATE NOT NULL
);

-- 4.7 Planilla docente por centro y tipo de contrato        (lo llena etl_fact_contrato_docente)
CREATE TABLE agg_planilla_centro (
  centro_key       NUMBER NOT NULL REFERENCES dim_centro_regional (centro_key),
  tipo_contrato    VARCHAR2(50) NOT NULL,
  total_docentes   NUMBER NOT NULL,
  salario_total    NUMBER(14,2),
  salario_promedio NUMBER(10,2),
  salario_minimo   NUMBER(10,2),
  salario_maximo   NUMBER(10,2),
  fecha_calculo    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_planilla_centro PRIMARY KEY (centro_key, tipo_contrato)
);

-- 4.8 Estudiantes por cohorte (anio de ingreso), centro y estado academico  (lo llena etl_fact_expediente_estudiante)
--     anio_ingreso = 0 cuando no se conoce
CREATE TABLE agg_expediente_cohorte (
  centro_key         NUMBER NOT NULL REFERENCES dim_centro_regional (centro_key),
  anio_ingreso       NUMBER(4) NOT NULL,
  estado_academico   VARCHAR2(30) NOT NULL,
  total_estudiantes  NUMBER NOT NULL,
  iag_promedio       NUMBER(5,2),
  promedio_aprobadas NUMBER(6,2),
  fecha_calculo      DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_agg_expediente_cohorte PRIMARY KEY (centro_key, anio_ingreso, estado_academico)
);

SELECT table_name FROM user_tables ORDER BY table_name;
