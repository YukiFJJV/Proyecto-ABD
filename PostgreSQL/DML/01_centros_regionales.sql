-- tabla: centros_regionales | filas: 9 | depende de: - | seed: 0.2026
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

INSERT INTO public.centros_regionales (nombre_centro)
SELECT nombre
FROM seed_cat.centros
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
-- Deben existir exactamente los 9 centros definidos en el catálogo.
SELECT c.clave
FROM seed_cat.centros AS c
LEFT JOIN public.centros_regionales AS cr
  ON cr.nombre_centro = c.nombre
WHERE cr.id_centro_regional IS NULL;

SELECT cr.nombre_centro
FROM public.centros_regionales AS cr
WHERE cr.nombre_centro IS NULL
   OR btrim(cr.nombre_centro) = '';

ANALYZE public.centros_regionales;
