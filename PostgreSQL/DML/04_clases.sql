-- tabla: clases | filas: <=600 expected, CSV-derived | depende de: facultades | seed: 0.2026
-- SUPUESTO: el csv contiene más códigos únicos que el rango del harness; el DDL limita codigo_clase a 6 caracteres.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

CREATE TEMP TABLE _seed_clases (
    carrera text,
    codigo text,
    nombre text,
    uv text,
    prerrequisitos_raw text
) ON COMMIT DROP;

\copy _seed_clases (carrera,codigo,nombre,uv,prerrequisitos_raw) FROM '/tmp/clases_por_carrera.csv' WITH (FORMAT csv, HEADER true, DELIMITER '|')

WITH decodificado AS (
    SELECT
        upper(regexp_replace(btrim(codigo), '[[:space:]-]', '', 'g')) AS raw_codigo,
        regexp_replace(btrim(nombre), '[.]$', '') AS nombre_clase,
        CASE WHEN uv ~ '^[0-9]+$' THEN uv::smallint ELSE NULL END AS uv,
        carrera
    FROM _seed_clases
),
corregido AS (
    SELECT
        CASE raw_codigo
            WHEN 'EG101' THEN 'EG011'
            WHEN 'MM100' THEN 'MM110'
            WHEN 'AFF211' THEN 'AAF211'
            ELSE raw_codigo
        END AS codigo_raw,
        nombre_clase,
        uv,
        carrera
    FROM decodificado
    WHERE raw_codigo <> 'N/A'
),
normalizado AS (
    SELECT
        CASE
            WHEN length(regexp_replace(codigo_raw, '[0-9]', '', 'g')) = 2
             AND length(right(regexp_replace(codigo_raw, '[^0-9]', '', 'g'), 3)) = 3
            THEN left(regexp_replace(codigo_raw, '[0-9]', '', 'g'), 2)
                 || '-' || right(regexp_replace(codigo_raw, '[^0-9]', '', 'g'), 3)
            ELSE left(regexp_replace(codigo_raw, '[0-9]', '', 'g'), 3)
                 || right(regexp_replace(codigo_raw, '[^0-9]', '', 'g'), 3)
        END AS codigo_clase,
        nombre_clase,
        uv,
        carrera
    FROM corregido
),
deduplicado AS (
    SELECT DISTINCT ON (codigo_clase)
        codigo_clase,
        nombre_clase,
        uv,
        carrera
    FROM normalizado
    WHERE codigo_clase IS NOT NULL
      AND codigo_clase <> ''
      AND uv IS NOT NULL
      AND length(codigo_clase) <= 6
    ORDER BY codigo_clase, nombre_clase
),
con_facultad AS (
    SELECT
        d.codigo_clase,
        d.nombre_clase,
        d.uv,
        CASE
            WHEN d.codigo_clase LIKE 'MM-%'
              OR d.codigo_clase LIKE 'FS-%'
              OR d.codigo_clase LIKE 'BI%'
              OR d.codigo_clase LIKE 'CIE%'
              OR d.codigo_clase LIKE 'AST%'
              OR d.codigo_clase LIKE 'MAT%'
            THEN 'Ciencias'
            WHEN d.codigo_clase LIKE 'CIV%'
              OR d.codigo_clase LIKE 'IE%'
              OR d.codigo_clase LIKE 'II%'
              OR d.codigo_clase LIKE 'IQ%'
              OR d.codigo_clase LIKE 'QQ%'
              OR d.codigo_clase LIKE 'ISC%'
              OR d.codigo_clase LIKE 'IM%'
              OR d.codigo_clase LIKE 'ELE%'
              OR d.codigo_clase LIKE 'IMA%'
            THEN 'Ingeniería'
            WHEN d.codigo_clase LIKE 'EN%'
              OR d.codigo_clase LIKE 'ME%'
              OR d.codigo_clase LIKE 'MED%'
              OR d.codigo_clase LIKE 'FAR%'
            THEN 'Ciencias Médicas'
            WHEN d.codigo_clase LIKE 'DET%'
              OR d.codigo_clase LIKE 'DE%'
              OR d.codigo_clase LIKE 'DQ%'
              OR d.codigo_clase LIKE 'CL%'
            THEN 'Ciencias Jurídicas'
            WHEN d.codigo_clase LIKE 'PS%'
              OR d.codigo_clase LIKE 'PSE%'
              OR d.codigo_clase LIKE 'SC%'
              OR d.codigo_clase LIKE 'TS%'
              OR d.codigo_clase LIKE 'TSE%'
              OR d.codigo_clase LIKE 'TR%'
            THEN 'Ciencias Sociales'
            WHEN d.codigo_clase LIKE 'EG-%'
              OR d.codigo_clase LIKE 'FF%'
              OR d.codigo_clase LIKE 'HH%'
              OR d.codigo_clase LIKE 'IN%'
              OR d.codigo_clase LIKE 'LE%'
              OR d.codigo_clase LIKE 'ESP%'
              OR d.codigo_clase LIKE 'PSE%'
            THEN 'Humanidades y Artes'
            WHEN d.codigo_clase LIKE 'AGE%'
              OR d.codigo_clase LIKE 'PA%'
              OR d.codigo_clase LIKE 'CPE%'
              OR d.codigo_clase LIKE 'CDE%'
              OR d.codigo_clase LIKE 'ADM%'
              OR d.codigo_clase LIKE 'ADU%'
              OR d.codigo_clase LIKE 'CF%'
              OR d.codigo_clase LIKE 'CONT%'
            THEN 'Ciencias Económicas, Administrativas y Contables'
            ELSE 'Ciencias'
        END AS nombre_facultad
    FROM deduplicado AS d
)
INSERT INTO public.clases
    (nombre_clase, codigo_clase, uv, facultades_id_facultad)
SELECT
    cf.nombre_clase,
    cf.codigo_clase,
    cf.uv,
    f.id_facultad
FROM con_facultad AS cf
JOIN public.facultades AS f
  ON f.nombre_facultad = cf.nombre_facultad
WHERE NOT EXISTS (
    SELECT 1
    FROM public.clases AS existente
    WHERE existente.codigo_clase = cf.codigo_clase
);

COMMIT;

-- VALIDACIÓN
SELECT c.*
FROM public.clases AS c
WHERE c.nombre_clase IS NULL
   OR btrim(c.nombre_clase) = ''
   OR c.codigo_clase IS NULL
   OR length(c.codigo_clase) > 6
   OR c.uv IS NULL
   OR c.uv < 1
   OR c.facultades_id_facultad IS NULL;

SELECT c.codigo_clase, count(*) AS duplicados
FROM public.clases AS c
GROUP BY c.codigo_clase
HAVING count(*) > 1;

ANALYZE public.clases;
