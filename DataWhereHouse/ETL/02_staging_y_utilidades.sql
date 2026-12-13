-- =====================================================================
-- Tablas de staging (temporales) y paquete de utilidades de los ETL
-- Ejecutar como dwh:  @02_staging_y_utilidades.sql
-- Patron de todos los ETL: (1) extraer a staging con SELECT simple por el DB link,
-- (2) transformar y cargar localmente. Asi el gateway solo recibe consultas sencillas
-- y las uniones entre fuentes se hacen dentro del DWH.
-- Las tablas son GLOBAL TEMPORARY: sus filas desaparecen en cada COMMIT/ROLLBACK.
-- Los uuid de Postgres llegan por el gateway como CHAR de 108 bytes (con espacios al final):
-- por eso esas columnas son VARCHAR2(200) y los ETL aplican TRIM al usarlas.
-- =====================================================================
SET DEFINE OFF;

-- ---------- Postgres ----------
CREATE GLOBAL TEMPORARY TABLE stg_pg_periodos (
  id VARCHAR2(200), numero_pac NUMBER, fecha_inicio DATE, fecha_fin DATE
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_centros (
  id VARCHAR2(200), nombre VARCHAR2(150)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_facultades (
  id VARCHAR2(200), nombre VARCHAR2(150)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_clases (
  id VARCHAR2(200), codigo VARCHAR2(20), nombre VARCHAR2(200), uv NUMBER, facultad_id VARCHAR2(200)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_usuarios (
  id VARCHAR2(200), nombre_1 VARCHAR2(60), nombre_2 VARCHAR2(60), apellido_1 VARCHAR2(60), apellido_2 VARCHAR2(60),
  fecha_nacimiento DATE, fecha_registro DATE, centro_id VARCHAR2(200)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_docentes (
  id VARCHAR2(200), usuario_id VARCHAR2(200)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_estudiantes (
  id VARCHAR2(200), numero_cuenta VARCHAR2(11), usuario_id VARCHAR2(200)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_pg_secciones (
  id VARCHAR2(200), seccion VARCHAR2(10), hora_inicio VARCHAR2(10), hora_fin VARCHAR2(10),
  docente_id VARCHAR2(200), clase_id VARCHAR2(200), centro_id VARCHAR2(200)
) ON COMMIT DELETE ROWS;

-- ---------- Oracle fuente ----------
CREATE GLOBAL TEMPORARY TABLE stg_ora_centros (
  id VARCHAR2(36), codigo VARCHAR2(50), ciudad_id VARCHAR2(36)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_ciudades (
  id VARCHAR2(36), nombre VARCHAR2(100), departamento_id VARCHAR2(36)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_deptos (
  id VARCHAR2(36), nombre VARCHAR2(100)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_generos (
  id VARCHAR2(36), nombre VARCHAR2(50)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_personas (
  id VARCHAR2(36), genero_id VARCHAR2(36), nombre_1 VARCHAR2(60), fecha_nacimiento DATE
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_docentes (
  id VARCHAR2(36), codigo VARCHAR2(30), persona_id VARCHAR2(36)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE stg_ora_alumno (
  numero_cuenta VARCHAR2(11), persona_id VARCHAR2(36)
) ON COMMIT DELETE ROWS;

-- =====================================================================
-- Paquete de utilidades: log, marca de agua y clave de tiempo
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_etl AS
  FUNCTION iniciar (p_proceso IN VARCHAR2) RETURN NUMBER;
  PROCEDURE finalizar (p_log_id IN NUMBER, p_estado IN VARCHAR2,
                       p_leidas IN NUMBER DEFAULT 0, p_insertadas IN NUMBER DEFAULT 0,
                       p_actualizadas IN NUMBER DEFAULT 0, p_error IN VARCHAR2 DEFAULT NULL);
  FUNCTION marca (p_proceso IN VARCHAR2) RETURN TIMESTAMP;
  PROCEDURE guardar_marca (p_proceso IN VARCHAR2, p_marca IN TIMESTAMP);
  FUNCTION tiempo_key (p_fecha IN DATE) RETURN NUMBER;
END pkg_etl;
/

CREATE OR REPLACE PACKAGE BODY pkg_etl AS

  -- Abre una fila en etl_log (transaccion autonoma: queda registrada aunque el ETL falle)
  FUNCTION iniciar (p_proceso IN VARCHAR2) RETURN NUMBER IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_tipo etl_control.tipo_carga%TYPE;
    v_id   NUMBER;
  BEGIN
    SELECT tipo_carga INTO v_tipo FROM etl_control WHERE proceso = p_proceso;
    INSERT INTO etl_log (proceso, tipo_carga, fecha_inicio, estado)
    VALUES (p_proceso, v_tipo, SYSTIMESTAMP, 'EN_EJECUCION')
    RETURNING log_id INTO v_id;
    COMMIT;
    RETURN v_id;
  END iniciar;

  -- Cierra la fila del log con el resultado
  PROCEDURE finalizar (p_log_id IN NUMBER, p_estado IN VARCHAR2,
                       p_leidas IN NUMBER DEFAULT 0, p_insertadas IN NUMBER DEFAULT 0,
                       p_actualizadas IN NUMBER DEFAULT 0, p_error IN VARCHAR2 DEFAULT NULL) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE etl_log
       SET fecha_fin = SYSTIMESTAMP,
           estado = p_estado,
           filas_leidas = p_leidas,
           filas_insertadas = p_insertadas,
           filas_actualizadas = p_actualizadas,
           mensaje_error = SUBSTR(p_error, 1, 4000)
     WHERE log_id = p_log_id;
    IF p_estado = 'EXITO' THEN
      UPDATE etl_control
         SET ultima_ejecucion = SYSTIMESTAMP
       WHERE proceso = (SELECT proceso FROM etl_log WHERE log_id = p_log_id);
    END IF;
    COMMIT;
  END finalizar;

  -- Marca de agua de los ETL incrementales (NULL en la primera carga)
  FUNCTION marca (p_proceso IN VARCHAR2) RETURN TIMESTAMP IS
    v_marca TIMESTAMP;
  BEGIN
    SELECT ultima_marca INTO v_marca FROM etl_control WHERE proceso = p_proceso;
    RETURN v_marca;
  END marca;

  -- Se guarda dentro de la transaccion del ETL: se confirma junto con los datos
  PROCEDURE guardar_marca (p_proceso IN VARCHAR2, p_marca IN TIMESTAMP) IS
  BEGIN
    UPDATE etl_control SET ultima_marca = p_marca WHERE proceso = p_proceso;
  END guardar_marca;

  -- AAAAMMDD de una fecha; 0 (Desconocido) si es nula o esta fuera del rango de dim_tiempo
  FUNCTION tiempo_key (p_fecha IN DATE) RETURN NUMBER IS
  BEGIN
    IF p_fecha IS NULL OR p_fecha < DATE '2010-01-01' OR p_fecha > DATE '2035-12-31' THEN
      RETURN 0;
    END IF;
    RETURN TO_NUMBER(TO_CHAR(p_fecha, 'YYYYMMDD'));
  END tiempo_key;

END pkg_etl;
/

SHOW ERRORS PACKAGE BODY pkg_etl
