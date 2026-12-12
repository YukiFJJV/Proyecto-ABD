-- tabla: facultades | filas: 7 | depende de: - | seed: 0.2026
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

INSERT INTO public.facultades (nombre_facultad)
VALUES
    ('Ciencias'),
    ('Ingeniería'),
    ('Ciencias Médicas'),
    ('Ciencias Jurídicas'),
    ('Ciencias Sociales'),
    ('Humanidades y Artes'),
    ('Ciencias Económicas, Administrativas y Contables')
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
WITH esperadas(nombre_facultad) AS (
    VALUES
        ('Ciencias'),
        ('Ingeniería'),
        ('Ciencias Médicas'),
        ('Ciencias Jurídicas'),
        ('Ciencias Sociales'),
        ('Humanidades y Artes'),
        ('Ciencias Económicas, Administrativas y Contables')
)
SELECT e.nombre_facultad
FROM esperadas AS e
LEFT JOIN public.facultades AS f
  ON f.nombre_facultad = e.nombre_facultad
WHERE f.id_facultad IS NULL;

SELECT f.nombre_facultad
FROM public.facultades AS f
WHERE f.nombre_facultad IS NULL
   OR btrim(f.nombre_facultad) = '';

ANALYZE public.facultades;
