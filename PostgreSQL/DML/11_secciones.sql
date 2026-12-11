-- tabla: secciones | filas: 8055 | depende de: clases, periodos_academicos, docentes, centros_regionales | seed: 0.2026
-- SUPUESTO: una seccion por cada clase en cada centro; el DDL no almacena periodo academico.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;
SET LOCAL citus.multi_shard_modify_mode = 'sequential';
TRUNCATE public.secciones CASCADE;

WITH oferta AS (
    SELECT
        row_number() OVER (ORDER BY c.codigo_clase, cr.nombre_centro) AS rn,
        c.id_clase,
        cr.id_centro_regional,
        c.uv
    FROM public.clases AS c
    CROSS JOIN public.centros_regionales AS cr
),
docentes AS (
    SELECT
        d.id_docente,
        row_number() OVER (ORDER BY d.id_docente) AS rn
    FROM public.docentes AS d
),
generadas AS (
    SELECT
        o.rn,
        o.id_clase,
        o.id_centro_regional,
        lpad(
            (ARRAY[700,800,900,1000,1100,1200,1300,1400,1500,1600,1700,1800])
            [((o.rn - 1) % 12) + 1]::text,
            4,
            '0'
        ) AS hora_inicio,
        lpad(
            least(
                (ARRAY[700,800,900,1000,1100,1200,1300,1400,1500,1600,1700,1800])
                [((o.rn - 1) % 12) + 1] + least(o.uv, 2) * 100,
                1800
            )::text,
            4,
            '0'
        ) AS hora_finalizacion,
        lpad((o.rn % 9999)::text, 4, '0') AS seccion,
        d.id_docente
    FROM oferta AS o
    JOIN docentes AS d
      ON d.rn = ((o.rn - 1) % 1500) + 1
)
INSERT INTO public.secciones
    (seccion, hora_inicio, hora_finalizacion,
     docentes_id_docente, clases_id_clase,
     centros_regionales_id_centro_regional)
SELECT
    seccion,
    hora_inicio,
    hora_finalizacion,
    id_docente,
    id_clase,
    id_centro_regional
FROM generadas;

COMMIT;

-- VALIDACIÓN
SELECT s.*
FROM public.secciones AS s
WHERE s.seccion IS NULL
   OR btrim(s.seccion) = ''
   OR s.hora_inicio IS NULL
   OR s.hora_finalizacion IS NULL
   OR s.clases_id_clase IS NULL
   OR s.centros_regionales_id_centro_regional IS NULL
   OR s.docentes_id_docente IS NULL;

ANALYZE public.secciones;
