-- tabla: telefonos | filas: 44100 | depende de: usuarios | seed: 0.2026
-- SUPUESTO: distribución aproximada 60 % con 1 teléfono, 35 % con 2 y 5 % con 3.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;
TRUNCATE public.telefonos;

WITH usuarios_ordenados AS (
    SELECT
        u.usuario_id,
        row_number() OVER (ORDER BY u.usuario_id) AS rn
    FROM public.usuarios AS u
),
generacion AS (
    SELECT
        uo.usuario_id,
        s.slot,
        CASE
            WHEN s.slot = 1 AND (uo.rn % 100) < 92 THEN
                CASE (uo.rn % 100)
                    WHEN 0 THEN '9'
                    WHEN 8 THEN '8'
                    WHEN 3 THEN '3'
                    ELSE CASE WHEN uo.rn % 3 = 0 THEN '9' WHEN uo.rn % 3 = 1 THEN '8' ELSE '3' END
                END
            WHEN s.slot = 1 THEN '2'
            ELSE
                CASE WHEN (uo.rn + s.slot) % 100 < 92
                     THEN CASE WHEN (uo.rn + s.slot) % 3 = 0 THEN '9'
                               WHEN (uo.rn + s.slot) % 3 = 1 THEN '8'
                               ELSE '3' END
                     ELSE '2'
                END
        END AS primer_digito
    FROM usuarios_ordenados AS uo
    CROSS JOIN LATERAL generate_series(
        1,
        CASE
            WHEN uo.rn % 100 < 60 THEN 1
            WHEN uo.rn % 100 < 95 THEN 2
            ELSE 3
        END
    ) AS s(slot)
),
numeros AS (
    SELECT
        usuario_id,
        slot,
        primer_digito
        || lpad((((row_number() OVER (ORDER BY usuario_id, slot) * 7919) % 10000000)::text), 7, '0') AS numero
    FROM generacion
)
INSERT INTO public.telefonos
    (numero_telefono, usuarios_usuario_id)
SELECT numero, usuario_id
FROM numeros;

COMMIT;

-- VALIDACIÓN
SELECT t.*
FROM public.telefonos AS t
WHERE t.numero_telefono !~ '^[0-9]{8}$'
   OR t.usuarios_usuario_id IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.usuarios AS u
       WHERE u.usuario_id = t.usuarios_usuario_id
   );

SELECT t.numero_telefono, count(*) AS repetidos
FROM public.telefonos AS t
GROUP BY t.numero_telefono
HAVING count(*) > 1;

ANALYZE public.telefonos;
