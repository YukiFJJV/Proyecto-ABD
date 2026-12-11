-- tabla: docentes | filas: 1500 | depende de: usuarios, facultades | seed: 0.2026
-- SUPUESTO: docentes son los usuarios restantes después de los 30000 estudiantes.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;

INSERT INTO public.docentes (usuarios_usuario_id)
SELECT u.usuario_id
FROM public.usuarios AS u
WHERE NOT EXISTS (
    SELECT 1
    FROM public.estudiantes AS e
    WHERE e.usuarios_usuario_id = u.usuario_id
)
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT d.*
FROM public.docentes AS d
WHERE d.usuarios_usuario_id IS NULL
   OR NOT EXISTS (
       SELECT 1
       FROM public.usuarios AS u
       WHERE u.usuario_id = d.usuarios_usuario_id
   )
   OR EXISTS (
       SELECT 1
       FROM public.estudiantes AS e
       WHERE e.usuarios_usuario_id = d.usuarios_usuario_id
   );

SELECT d.usuarios_usuario_id, count(*) AS filas
FROM public.docentes AS d
GROUP BY d.usuarios_usuario_id
HAVING count(*) <> 1;

ANALYZE public.docentes;
