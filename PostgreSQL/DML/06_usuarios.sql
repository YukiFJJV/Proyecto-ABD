-- tabla: usuarios | filas: 31500 | depende de: centros_regionales | seed: 0.2026
-- SUPUESTO: 30000 estudiantes y 1500 docentes; edades de docentes derivadas como 28-68 anos.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

WITH ids AS (
    SELECT n
    FROM generate_series(1, 31500) AS g(n)
),
centros AS (
    SELECT
        cr.id_centro_regional,
        sc.clave,
        sc.peso,
        sum(sc.peso) OVER (ORDER BY sc.clave ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS acumulado,
        sum(sc.peso) OVER () AS total_peso
    FROM seed_cat.centros AS sc
    JOIN public.centros_regionales AS cr
      ON cr.nombre_centro = sc.nombre
),
datos AS (
    SELECT
        i.n,
        c.id_centro_regional,
        CASE WHEN random() < 0.5 THEN 'M' ELSE 'F' END AS sexo,
        CASE
            WHEN i.n <= 30000 AND (i.n % 100) < 65 THEN 2026 - (17 + (i.n % 3))
            WHEN i.n <= 30000 AND (i.n % 100) < 90 THEN 2026 - (20 + (i.n % 5))
            WHEN i.n <= 30000 THEN 2026 - (25 + (i.n % 16))
            ELSE 2026 - (28 + (i.n % 41))
        END AS ano_nacimiento,
        2016 + (i.n % 11) AS ano_registro
    FROM ids AS i
    JOIN LATERAL (
        SELECT id_centro_regional
        FROM (
            SELECT
                id_centro_regional,
                (acumulado - peso + 1) AS inicio,
                acumulado AS fin,
                total_peso
            FROM centros
        ) AS intervalos
        WHERE (floor(random() * total_peso)::int + 1) BETWEEN inicio AND fin
        LIMIT 1
    ) AS c ON true
),
sexos AS (
    SELECT
        d.*,
        n.nombre AS primer_nombre,
        make_date(
            d.ano_nacimiento,
            ((d.n * 7) % 12) + 1,
            ((d.n * 11) % 28) + 1
        ) AS fecha_nacimiento
    FROM datos AS d
    JOIN LATERAL (
        SELECT nombre
        FROM seed_cat.nombres
        WHERE sexo = d.sexo
        ORDER BY random()
        LIMIT 1
    ) AS n ON true
),
nombres AS (
    SELECT
        s.*,
        CASE
            WHEN random() < 0.40 THEN (
                SELECT nombre
                FROM seed_cat.nombres
                WHERE sexo = s.sexo
                  AND nombre <> s.primer_nombre
                ORDER BY random()
                LIMIT 1
            )
            ELSE NULL
        END AS segundo_nombre,
        a1.apellido AS primer_apellido,
        a2.apellido AS segundo_apellido
    FROM sexos AS s
    JOIN LATERAL (
        SELECT apellido
        FROM seed_cat.apellidos
        ORDER BY
            CASE WHEN id <= 25 THEN random() * 2 ELSE random() END DESC,
            id
        LIMIT 1
    ) AS a1 ON true
    JOIN LATERAL (
        SELECT apellido
        FROM seed_cat.apellidos
        WHERE apellido <> a1.apellido
        ORDER BY random()
        LIMIT 1
    ) AS a2 ON true
),
finales AS (
    SELECT
        n.n,
        n.primer_nombre,
        n.segundo_nombre,
        n.primer_apellido,
        n.segundo_apellido,
        lower(
            translate(
                substring(n.primer_nombre from 1 for 1)
                || '.' || n.primer_apellido
                || substring(n.segundo_apellido from 1 for 1)
                || n.n::text,
                'ÁÉÍÓÚáéíóúÑñ',
                'AEIOUaeiouNn'
            )
        ) || CASE WHEN n.n <= 30000 THEN '@unah.hn' ELSE '@unah.edu.hn' END AS email,
        n.fecha_nacimiento,
        make_date(n.ano_registro, ((n.n * 7) % 12) + 1, ((n.n * 11) % 28) + 1) AS fecha_registro,
        n.id_centro_regional
    FROM nombres AS n
)
INSERT INTO public.usuarios
    (primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
     email, fecha_nacimiento, fecha_registro,
     centros_regionales_id_centro_regional)
SELECT
    primer_nombre,
    segundo_nombre,
    primer_apellido,
    segundo_apellido,
    email,
    fecha_nacimiento,
    fecha_registro,
    id_centro_regional
FROM finales
WHERE length(email) <= 50
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT u.*
FROM public.usuarios AS u
WHERE u.primer_nombre IS NULL
   OR u.primer_apellido IS NULL
   OR u.segundo_apellido IS NULL
   OR u.email IS NULL
   OR length(u.email) > 50
   OR u.fecha_nacimiento IS NULL
   OR u.fecha_nacimiento > DATE '2009-12-11'
   OR u.fecha_nacimiento < DATE '1958-01-01'
   OR u.fecha_registro IS NULL
   OR u.fecha_registro > DATE '2026-12-11'
   OR u.centros_regionales_id_centro_regional IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.centros_regionales AS c
       WHERE c.id_centro_regional =
             u.centros_regionales_id_centro_regional
   );

SELECT u.email, count(*) AS repetidos
FROM public.usuarios AS u
GROUP BY u.email
HAVING count(*) > 1;

ANALYZE public.usuarios;
