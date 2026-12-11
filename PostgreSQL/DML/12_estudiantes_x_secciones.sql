-- tabla: estudiantes_x_secciones | filas: 180000 | depende de: estudiantes, secciones | seed: 0.2026
-- SUPUESTO: seis matriculas por estudiante y secciones del centro derivado del usuario.
SELECT setseed(0.2026);

BEGIN;
SET LOCAL synchronous_commit = off;
SET LOCAL citus.enable_repartition_joins = on;
SET LOCAL citus.multi_shard_modify_mode = 'sequential';

TRUNCATE public.estudiantes_x_secciones;

CREATE TEMP TABLE _mat_estudiantes AS
SELECT
    e.id_estudiante,
    e.usuarios_usuario_id,
    sc.clave,
    substring(e.numero_cuenta from 1 for 4)::int AS ano_ingreso,
    row_number() OVER (ORDER BY e.id_estudiante) AS rn
FROM public.estudiantes AS e
JOIN public.usuarios AS u
  ON u.usuario_id = e.usuarios_usuario_id
JOIN public.centros_regionales AS cr
  ON cr.id_centro_regional = u.centros_regionales_id_centro_regional
JOIN seed_cat.centros AS sc
  ON sc.nombre = cr.nombre_centro;

CREATE TEMP TABLE _mat_secciones AS
SELECT
    s.id_seccion,
    sc.clave,
    row_number() OVER (
        PARTITION BY sc.clave
        ORDER BY s.id_seccion
    ) AS rn_centro,
    count(*) OVER (PARTITION BY sc.clave) AS total_centro
FROM public.secciones AS s
JOIN public.centros_regionales AS cr
  ON cr.id_centro_regional = s.centros_regionales_id_centro_regional
JOIN seed_cat.centros AS sc
  ON sc.nombre = cr.nombre_centro;

CREATE TEMP TABLE _mat_periodos AS
SELECT
    id_periodo,
    fecha_inicio,
    extract(year from fecha_inicio)::int AS ano
FROM public.periodos_academicos;

WITH lotes AS (
    SELECT lo, hi
    FROM (VALUES (1,2),(3,4),(5,6)) AS v(lo,hi)
),
generadas AS (
    SELECT
        e.id_estudiante,
        e.usuarios_usuario_id,
        sec.id_seccion,
        p.id_periodo,
        p.fecha_inicio AS fecha_registro,
        slot
    FROM lotes AS l
    CROSS JOIN _mat_estudiantes AS e
    CROSS JOIN LATERAL generate_series(l.lo,l.hi) AS g(slot)
    CROSS JOIN LATERAL (
        SELECT id_seccion
        FROM _mat_secciones
        WHERE clave = e.clave
          AND rn_centro =
              1 + ((e.rn * 37 + slot * 101) % total_centro)
        LIMIT 1
    ) AS sec
    CROSS JOIN LATERAL (
        SELECT id_periodo, fecha_inicio
        FROM _mat_periodos
        WHERE ano >= e.ano_ingreso
          AND ano <= 2026
          AND fecha_inicio <= DATE '2026-12-11'
        ORDER BY ((e.rn + slot) * 29 + ano) % 1000003
        LIMIT 1
    ) AS p
)
INSERT INTO public.estudiantes_x_secciones
    (id_estudiante, id_seccion, usuarios_usuario_id,
     fecha_registro, periodos_academicos_id_periodo)
SELECT
    id_estudiante, id_seccion, usuarios_usuario_id,
    fecha_registro, id_periodo
FROM generadas
ON CONFLICT DO NOTHING;

COMMIT;

-- VALIDACIÓN
SELECT m.*
FROM public.estudiantes_x_secciones AS m
WHERE m.fecha_registro IS NULL
   OR m.fecha_registro > DATE '2026-12-11'
   OR m.id_estudiante IS NULL
   OR m.id_seccion IS NULL
   OR m.usuarios_usuario_id IS NULL;

SELECT e.id_estudiante, e.usuarios_usuario_id
FROM public.estudiantes AS e
LEFT JOIN public.estudiantes_x_secciones AS m
  ON m.id_estudiante = e.id_estudiante
 AND m.usuarios_usuario_id = e.usuarios_usuario_id
GROUP BY e.id_estudiante, e.usuarios_usuario_id
HAVING count(m.id_seccion) NOT BETWEEN 5 AND 7;

ANALYZE public.estudiantes_x_secciones;
