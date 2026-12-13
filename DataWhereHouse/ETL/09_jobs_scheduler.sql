-- =====================================================================
-- 09: Oracle Scheduler - un job por ETL (15 jobs), escalonados cada noche.
--   01:00-01:30  dimensiones (volatiles)   -> deben ir antes que los hechos
--   02:00-02:40  hechos incrementales      -> evaluacion antes de parcial, y parcial antes de valoracion
--   03:00-03:10  hechos volatiles
-- Ejecutar como dwh:  @09_jobs_scheduler.sql
-- Requiere el privilegio CREATE JOB (si da ORA-01031, ver abajo).
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- Si ya existian, se borran para poder repetir el script
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name LIKE 'JOB\_ETL\_%' ESCAPE '\') LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
  END LOOP;
END;
/

BEGIN
  FOR r IN (
    SELECT 'ETL_DIM_TIEMPO' p, 1 h, 0 m FROM dual UNION ALL
    SELECT 'ETL_DIM_PERIODO',          1,  5 FROM dual UNION ALL
    SELECT 'ETL_DIM_CENTRO_REGIONAL',  1, 10 FROM dual UNION ALL
    SELECT 'ETL_DIM_CLASE',            1, 15 FROM dual UNION ALL
    SELECT 'ETL_DIM_DOCENTE',          1, 20 FROM dual UNION ALL
    SELECT 'ETL_DIM_ESTUDIANTE',       1, 25 FROM dual UNION ALL
    SELECT 'ETL_DIM_SECCION',          1, 30 FROM dual UNION ALL
    SELECT 'ETL_FACT_MATRICULA',            2,  0 FROM dual UNION ALL
    SELECT 'ETL_FACT_EVALUACION',           2, 10 FROM dual UNION ALL
    SELECT 'ETL_FACT_PARCIAL',              2, 20 FROM dual UNION ALL
    SELECT 'ETL_FACT_VALORACION_DOCENTE',   2, 30 FROM dual UNION ALL
    SELECT 'ETL_FACT_BITACORA_NOTA',        2, 40 FROM dual UNION ALL
    SELECT 'ETL_FACT_HISTORIAL_CLASE',      3,  0 FROM dual UNION ALL
    SELECT 'ETL_FACT_CONTRATO_DOCENTE',     3,  5 FROM dual UNION ALL
    SELECT 'ETL_FACT_EXPEDIENTE_ESTUDIANTE',3, 10 FROM dual
  ) LOOP
    DBMS_SCHEDULER.CREATE_JOB(
      job_name        => 'JOB_' || r.p,
      job_type        => 'STORED_PROCEDURE',
      job_action      => r.p,
      repeat_interval => 'FREQ=DAILY;BYHOUR=' || r.h || ';BYMINUTE=' || r.m || ';BYSECOND=0',
      enabled         => TRUE,
      auto_drop       => FALSE,
      comments        => 'Carga programada del ETL ' || LOWER(r.p));
  END LOOP;
END;
/

COLUMN job_name FORMAT A36
COLUMN proxima_ejecucion FORMAT A30
SELECT job_name, enabled, TO_CHAR(next_run_date,'YYYY-MM-DD HH24:MI') proxima_ejecucion, repeat_interval
  FROM user_scheduler_jobs ORDER BY next_run_date, job_name;
