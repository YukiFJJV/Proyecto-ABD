-- 06b: vistas locales sobre el staging, para que etl_dim_seccion use sentencias cortas.
-- Ejecutar como dwh, ANTES del 07:  @06_vistas_seccion.sql
CREATE OR REPLACE VIEW v_dim_seccion_pg AS
SELECT LOWER(TRIM(s.id)) AS seccion_id, s.seccion AS codigo_seccion, s.hora_inicio, s.hora_fin,
       NVL(c.clase_key, 0) AS clase_key, NVL(dc.docente_key, 0) AS docente_key, NVL(ce.centro_key, 0) AS centro_key
  FROM stg_pg_secciones s
  LEFT JOIN dim_clase c            ON c.clase_id = LOWER(TRIM(s.clase_id))
  LEFT JOIN dim_docente dc         ON dc.docente_id = LOWER(TRIM(s.docente_id))
  LEFT JOIN dim_centro_regional ce ON ce.centro_id = LOWER(TRIM(s.centro_id));

-- Secciones de Oracle/Mongo: cada clase ofertada de Oracle (clases.id_clase) es la "seccion" que usa Mongo.
-- La clase se cruza por codigo de asignatura y el docente por docente_id_ora.
CREATE OR REPLACE VIEW v_dim_seccion_ora AS
SELECT LOWER(TRIM(c.id_clase)) AS seccion_id, NVL(cl.clase_key, 0) AS clase_key,
       NVL(dc.docente_key, 0) AS docente_key, NVL(dc.centro_key, 0) AS centro_key
  FROM stg_ora_clases c
  LEFT JOIN stg_ora_asignatura a ON a.id = c.id_asignatura
  LEFT JOIN (SELECT codigo_clase, MIN(clase_key) AS clase_key FROM dim_clase GROUP BY codigo_clase) cl
         ON cl.codigo_clase = a.codigo
  LEFT JOIN dim_docente dc ON dc.docente_id_ora = c.id_docente;
