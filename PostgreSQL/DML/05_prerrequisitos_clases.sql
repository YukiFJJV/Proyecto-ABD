-- tabla: prerrequisitos_clases | filas: 600-900 esperadas | depende de: clases | seed: 0.2026
-- SUPUESTO: los separadores "-" dentro de los códigos no indican separación de requisitos.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

CREATE TEMP TABLE _seed_prerequisitos (
    carrera text,
    codigo text,
    nombre text,
    uv text,
    prerrequisitos_raw text
) ON COMMIT DROP;

\copy _seed_prerequisitos (carrera,codigo,nombre,uv,prerrequisitos_raw) FROM '/tmp/clases_por_carrera.csv' WITH (FORMAT csv, HEADER true, DELIMITER '|')

WITH fuente AS (
    SELECT
        upper(regexp_replace(btrim(codigo), '[[:space:]-]', '', 'g')) AS codigo_raw,
        prerrequisitos_raw
    FROM _seed_prerequisitos
),
clases_actuales AS (
    SELECT id_clase, codigo_clase
    FROM public.clases
),
pares_base AS (
    SELECT DISTINCT
        clase.id_clase,
        prerequisito.id_clase AS id_prerrequisito
    FROM fuente AS f
    JOIN clases_actuales AS clase
      ON clase.codigo_clase =
         CASE
             WHEN f.codigo_raw IN ('EG101','EG-101') THEN 'EG-011'
             WHEN f.codigo_raw IN ('MM100','MM-100') THEN 'MM-110'
             WHEN f.codigo_raw IN ('AFF211','AFF-211') THEN 'AAF-211'
             ELSE
                 CASE
                     WHEN length(regexp_replace(f.codigo_raw, '[0-9]', '', 'g')) = 2
                      AND length(right(regexp_replace(f.codigo_raw, '[^0-9]', '', 'g'), 3)) = 3
                     THEN left(regexp_replace(f.codigo_raw, '[0-9]', '', 'g'), 2)
                          || '-' || right(regexp_replace(f.codigo_raw, '[^0-9]', '', 'g'), 3)
                     ELSE left(regexp_replace(f.codigo_raw, '[0-9]', '', 'g'), 3)
                          || '-' || right(regexp_replace(f.codigo_raw, '[^0-9]', '', 'g'), 3)
                 END
         END
    CROSS JOIN LATERAL regexp_matches(
        f.prerrequisitos_raw,
        '[A-Za-z]{2,3}-?[0-9]+',
        'g'
    ) AS token(match)
    JOIN clases_actuales AS prerequisito
      ON prerequisito.codigo_clase =
         CASE
             WHEN upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')) IN ('EG101','EG-101')
                 THEN 'EG-011'
             WHEN upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')) IN ('MM100','MM-100')
                 THEN 'MM-110'
             WHEN upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')) IN ('AFF211','AFF-211')
                 THEN 'AAF-211'
             ELSE
                 CASE
                     WHEN length(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[0-9]', '', 'g')) = 2
                      AND length(right(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[^0-9]', '', 'g'), 3)) = 3
                     THEN left(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[0-9]', '', 'g'), 2)
                          || '-' || right(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[^0-9]', '', 'g'), 3)
                     ELSE left(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[0-9]', '', 'g'), 3)
                          || '-' || right(regexp_replace(
                              upper(regexp_replace(token.match[1], '[[:space:]-]', '', 'g')),
                              '[^0-9]', '', 'g'), 3)
                 END
         END
    WHERE clase.id_clase <> prerequisito.id_clase
),
ciclicos AS (
    WITH RECURSIVE
    walk(start_id, next_id, camino) AS (
        SELECT id_clase, id_prerrequisito,
               ARRAY[id_clase, id_prerrequisito]
        FROM pares_base
        UNION ALL
        SELECT w.start_id, p.id_prerrequisito,
               w.camino || p.id_prerrequisito
        FROM walk AS w
        JOIN pares_base AS p
          ON p.id_clase = w.next_id
        WHERE NOT p.id_prerrequisito = ANY(w.camino)
    )
    SELECT DISTINCT p.id_clase, p.id_prerrequisito
    FROM pares_base AS p
    JOIN walk AS w
      ON w.start_id = p.id_prerrequisito
     AND w.next_id = p.id_clase
)
INSERT INTO public.prerrequisitos_clases
    (id_clase, id_prerrequisito)
SELECT p.id_clase, p.id_prerrequisito
FROM pares_base AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM ciclicos AS c
    WHERE c.id_clase = p.id_clase
      AND c.id_prerrequisito = p.id_prerrequisito
)
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT p.*
FROM public.prerrequisitos_clases AS p
WHERE p.id_clase = p.id_prerrequisito
   OR NOT EXISTS (SELECT 1 FROM public.clases AS c WHERE c.id_clase = p.id_clase)
   OR NOT EXISTS (SELECT 1 FROM public.clases AS c WHERE c.id_clase = p.id_prerrequisito);

WITH RECURSIVE walk(start_id, next_id, camino) AS (
    SELECT id_clase, id_prerrequisito,
           ARRAY[id_clase, id_prerrequisito]
    FROM public.prerrequisitos_clases
    UNION ALL
    SELECT w.start_id, p.id_prerrequisito,
           w.camino || p.id_prerrequisito
    FROM walk AS w
    JOIN public.prerrequisitos_clases AS p
      ON p.id_clase = w.next_id
    WHERE NOT p.id_prerrequisito = ANY(w.camino)
)
SELECT *
FROM walk
WHERE start_id = next_id;

ANALYZE public.prerrequisitos_clases;
