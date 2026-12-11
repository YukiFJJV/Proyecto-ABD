-- tabla: direcciones | filas: 35280 | depende de: usuarios | seed: 0.2026
-- SUPUESTO: 12 % de usuarios tiene una segunda dirección; textos truncados a 50 caracteres.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

WITH usuarios_base AS (
    SELECT
        u.usuario_id,
        sc.clave,
        sc.depto,
        sc.municipio4,
        row_number() OVER (ORDER BY u.usuario_id) AS rn
    FROM public.usuarios AS u
    JOIN public.centros_regionales AS cr
      ON cr.id_centro_regional =
         u.centros_regionales_id_centro_regional
    JOIN seed_cat.centros AS sc
      ON sc.nombre = cr.nombre_centro
),
direcciones AS (
    SELECT
        ub.usuario_id,
        CASE
            WHEN ub.clave = 'CU'
             AND ub.rn % 100 >= 70 THEN 'CU_EXT'
            ELSE ub.clave
        END AS clave_lugar,
        ub.clave,
        ub.rn,
        s.slot
    FROM usuarios_base AS ub
    CROSS JOIN LATERAL generate_series(
        1,
        CASE WHEN ub.rn % 100 < 12 THEN 2 ELSE 1 END
    ) AS s(slot)
),
lugares AS (
    SELECT
        d.*,
        COALESCE(
            (
                SELECT l.nombre
                FROM seed_cat.lugares AS l
                WHERE l.clave_centro = d.clave_lugar
                ORDER BY ((d.rn + d.slot) * 37 + l.id) % 101
                LIMIT 1
            ),
            (
                SELECT l.nombre
                FROM seed_cat.lugares AS l
                WHERE l.clave_centro = d.clave
                ORDER BY ((d.rn + d.slot) * 37 + l.id) % 101
                LIMIT 1
            ),
            'Barrio El Centro'
        ) AS lugar
    FROM direcciones AS d
),
texto AS (
    SELECT
        usuario_id,
        CASE (rn + slot) % 3
            WHEN 0 THEN
                'Col. Kennedy, bloque ' || ((rn % 40) + 1)
                || ', casa ' || ((rn % 60) + 1)
            WHEN 1 THEN
                'Barrio Suyapa, ' || ((slot * 3) % 8)
                || ' cuadras al norte de la iglesia catolica'
            ELSE
                'Res. Los Andes, calle ' || ((rn % 12) + 1)
                || ', avenida ' || ((rn % 20) + 1)
                || ', casa ' || (100 + (rn % 900))
        END
        || CASE WHEN lugar <> 'Barrio El Centro'
                THEN ', ' || lugar
                ELSE ', Barrio El Centro'
           END AS direccion
    FROM lugares
)
INSERT INTO public.direcciones
    (direccion, id_direccion_padre, usuarios_usuario_id)
SELECT
    left(direccion, 50),
    NULL,
    usuario_id
FROM texto;

COMMIT;

-- VALIDACIÓN
SELECT d.*
FROM public.direcciones AS d
WHERE d.direccion IS NULL
   OR btrim(d.direccion) = ''
   OR length(d.direccion) > 50
   OR d.usuarios_usuario_id IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.usuarios AS u
       WHERE u.usuario_id = d.usuarios_usuario_id
   );

SELECT d.usuarios_usuario_id, count(*) AS direcciones
FROM public.direcciones AS d
GROUP BY d.usuarios_usuario_id
HAVING count(*) > 2;

ANALYZE public.direcciones;
