-- tabla: estudiantes | filas: 30000 | depende de: usuarios, clases(carrera) | seed: 0.2026
-- SUPUESTO: los 30000 primeros usuarios son estudiantes y los demás son docentes.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

WITH estudiantes_ordenados AS (
    SELECT
        u.usuario_id,
        row_number() OVER (ORDER BY u.usuario_id) AS rn,
        c.depto
    FROM public.usuarios AS u
    JOIN public.centros_regionales AS cr
      ON cr.id_centro_regional =
         u.centros_regionales_id_centro_regional
    JOIN seed_cat.centros AS c
      ON c.nombre = cr.nombre_centro
    ORDER BY u.usuario_id
    LIMIT 30000
),
cuentas AS (
    SELECT
        usuario_id,
        rn,
        depto,
        CASE
            WHEN rn % 100 < 65 THEN 2026 - ((rn % 3))
            WHEN rn % 100 < 90 THEN 2026 - (3 + (rn % 5))
            ELSE 2026 - (8 + (rn % 19))
        END AS ano_ingreso,
        CASE
            WHEN rn % 100 < 34 THEN 1
            WHEN rn % 100 < 67 THEN 2
            ELSE 3
        END AS pac
    FROM estudiantes_ordenados
),
numeros AS (
    SELECT
        usuario_id,
        ano_ingreso,
        depto,
        pac,
        rn,
        ano_ingreso::text
        || depto
        || pac::text
        || lpad(row_number() OVER (
            PARTITION BY ano_ingreso, depto, pac
            ORDER BY rn
        )::text, 4, '0') AS numero_cuenta
    FROM cuentas
)
INSERT INTO public.estudiantes
    (numero_cuenta, usuarios_usuario_id)
SELECT
    numero_cuenta,
    usuario_id
FROM numeros
WHERE ano_ingreso <= 2026
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT e.*
FROM public.estudiantes AS e
WHERE e.numero_cuenta IS NULL
   OR length(e.numero_cuenta) <> 11
   OR e.usuarios_usuario_id IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.usuarios AS u
       WHERE u.usuario_id = e.usuarios_usuario_id
   );

SELECT e.numero_cuenta, e.usuarios_usuario_id, count(*) AS repetidos
FROM public.estudiantes AS e
GROUP BY e.numero_cuenta, e.usuarios_usuario_id
HAVING count(*) > 1;

SELECT e.usuarios_usuario_id, count(*) AS filas
FROM public.estudiantes AS e
GROUP BY e.usuarios_usuario_id
HAVING count(*) <> 1;

ANALYZE public.estudiantes;
