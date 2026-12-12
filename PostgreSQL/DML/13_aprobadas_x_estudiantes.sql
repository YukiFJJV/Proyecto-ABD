-- tabla: aprobadas_x_estudiantes | filas: 144000 | depende de: estudiantes_x_secciones | seed: 0.2026
-- SUPUESTO: una fila por estudiante y clase derivada de matrículas cerradas; 80 % aprobadas.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;
SET LOCAL citus.enable_repartition_joins = on;
SET LOCAL citus.multi_shard_modify_mode = 'sequential';

TRUNCATE public.aprobadas_x_estudiantes;

WITH candidatas AS (
    SELECT DISTINCT ON (m.id_estudiante, s.clases_id_clase, m.usuarios_usuario_id)
        m.id_estudiante,
        s.clases_id_clase AS id_clase,
        m.usuarios_usuario_id,
        m.fecha_registro,
        m.periodos_academicos_id_periodo
    FROM public.estudiantes_x_secciones AS m
    JOIN public.secciones AS s
      ON s.id_seccion = m.id_seccion
    JOIN public.periodos_academicos AS p
      ON p.id_periodo = m.periodos_academicos_id_periodo
    WHERE p.fecha_finalizacion < DATE '2026-10-01'
      OR m.periodos_academicos_id_periodo IS NULL
    ORDER BY
        m.id_estudiante,
        s.clases_id_clase,
        m.usuarios_usuario_id,
        m.fecha_registro DESC
),
sin_repetidas AS (
    SELECT
        c.*,
        CASE
            WHEN ((hashtext(c.id_estudiante::text || c.id_clase::text) % 100) + 100) % 100 < 80
            THEN true
            ELSE false
        END AS es_aprobada
    FROM candidatas AS c
)
INSERT INTO public.aprobadas_x_estudiantes
    (id_estudiante, id_clase, usuarios_usuario_id, es_aprobada)
SELECT
    id_estudiante,
    id_clase,
    usuarios_usuario_id,
    es_aprobada
FROM sin_repetidas
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT a.*
FROM public.aprobadas_x_estudiantes AS a
WHERE a.id_estudiante IS NULL
   OR a.id_clase IS NULL
   OR a.usuarios_usuario_id IS NULL
   OR a.es_aprobada IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.estudiantes AS e
       WHERE e.id_estudiante = a.id_estudiante
         AND e.usuarios_usuario_id = a.usuarios_usuario_id
   );

SELECT a.id_estudiante, a.id_clase, a.usuarios_usuario_id, count(*) AS repetidos
FROM public.aprobadas_x_estudiantes AS a
GROUP BY a.id_estudiante, a.id_clase, a.usuarios_usuario_id
HAVING count(*) > 1;

ANALYZE public.aprobadas_x_estudiantes;
