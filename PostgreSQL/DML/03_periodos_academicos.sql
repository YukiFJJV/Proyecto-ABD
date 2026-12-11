-- tabla: periodos_academicos | filas: 34 | depende de: - | seed: 0.2026
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

WITH periodos AS (
    SELECT
        ano,
        pac AS numero_pac,
        CASE pac
            WHEN 1 THEN make_date(ano, 2, 1)
            WHEN 2 THEN make_date(ano, 6, 1)
            WHEN 3 THEN make_date(ano, 10, 1)
        END AS fecha_inicio,
        CASE pac
            WHEN 1 THEN make_date(ano, 5, 31)
            WHEN 2 THEN make_date(ano, 9, 30)
            WHEN 3 THEN make_date(ano, 12, 31)
        END AS fecha_finalizacion
    FROM generate_series(2016, 2027) AS anos(ano)
    CROSS JOIN generate_series(1, 3) AS pacs(pac)
    WHERE ano < 2027 OR pac = 1
)
INSERT INTO public.periodos_academicos
    (numero_pac, fecha_inicio, fecha_finalizacion)
SELECT numero_pac, fecha_inicio, fecha_finalizacion
FROM periodos
WHERE NOT EXISTS (
    SELECT 1
    FROM public.periodos_academicos AS existente
    WHERE existente.numero_pac = periodos.numero_pac
      AND existente.fecha_inicio = periodos.fecha_inicio
      AND existente.fecha_finalizacion = periodos.fecha_finalizacion
);

COMMIT;

-- VALIDACIÓN
WITH esperados AS (
    SELECT
        ano,
        pac,
        CASE pac
            WHEN 1 THEN make_date(ano, 2, 1)
            WHEN 2 THEN make_date(ano, 6, 1)
            WHEN 3 THEN make_date(ano, 10, 1)
        END AS fecha_inicio,
        CASE pac
            WHEN 1 THEN make_date(ano, 5, 31)
            WHEN 2 THEN make_date(ano, 9, 30)
            WHEN 3 THEN make_date(ano, 12, 31)
        END AS fecha_finalizacion
    FROM generate_series(2016, 2027) AS anos(ano)
    CROSS JOIN generate_series(1, 3) AS pacs(pac)
    WHERE ano < 2027 OR pac = 1
)
SELECT e.*
FROM esperados AS e
LEFT JOIN public.periodos_academicos AS p
  ON p.numero_pac = e.pac
 AND p.fecha_inicio = e.fecha_inicio
 AND p.fecha_finalizacion = e.fecha_finalizacion
WHERE p.id_periodo IS NULL;

SELECT p.*
FROM public.periodos_academicos AS p
WHERE p.numero_pac NOT BETWEEN 1 AND 3
   OR p.fecha_inicio IS NULL
   OR p.fecha_finalizacion IS NULL
   OR p.fecha_finalizacion < p.fecha_inicio;

ANALYZE public.periodos_academicos;
