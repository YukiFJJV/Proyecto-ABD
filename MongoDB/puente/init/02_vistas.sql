-- Vistas que aplanan las colecciones de Mongo para que Oracle (DG4ODBC) solo reciba columnas simples.
-- * Ningun campo json sale de estas vistas (el gateway los ve como LONG).
-- * periodo_id va en minusculas, igual que los uuid de Postgres.
-- * Las fechas dentro de json vienen como milisegundos desde 1970 ({"$date": 1562594400000}).

-- ===== evaluaciones =====
CREATE OR REPLACE VIEW vw_evaluaciones AS
SELECT e._id::varchar(60)                      AS evaluacion_id,
       lower(e."periodoId")::varchar(36)       AS periodo_id,
       e."seccionId"::varchar(36)              AS seccion_id,
       e."claseId"::varchar(36)                AS clase_id,
       e."claseCodigo"::varchar(20)            AS clase_codigo,
       e."estudianteId"::varchar(20)           AS estudiante_id,
       e."docenteId"::varchar(36)              AS docente_id,
       e."notaFinal"::numeric(6,2)             AS nota_final,
       e.resultado::varchar(30)                AS resultado,
       (e."examenReposicion" IS NOT NULL)::int AS tiene_reposicion,
       e."creadoEn"                            AS creado_en
FROM evaluaciones e;

CREATE OR REPLACE VIEW vw_evaluaciones_parciales AS
SELECT e._id::varchar(60)                      AS evaluacion_id,
       lower(e."periodoId")::varchar(36)       AS periodo_id,
       e."seccionId"::varchar(36)              AS seccion_id,
       e."estudianteId"::varchar(20)           AS estudiante_id,
       (p->>'numero')::numeric::int            AS numero,
       (p->>'nota')::numeric(6,2)              AS nota,
       (p->>'peso')::numeric(6,2)              AS peso,
       (to_timestamp(((p->'fecha'->>'$date')::numeric) / 1000.0) AT TIME ZONE 'UTC') AS fecha
FROM evaluaciones e
CROSS JOIN LATERAL json_array_elements(e.parciales) AS p;

CREATE OR REPLACE VIEW vw_evaluaciones_reposicion AS
SELECT e._id::varchar(60)                      AS evaluacion_id,
       lower(e."periodoId")::varchar(36)       AS periodo_id,
       e."seccionId"::varchar(36)              AS seccion_id,
       e."estudianteId"::varchar(20)           AS estudiante_id,
       (e."examenReposicion"->>'nota')::numeric(6,2) AS nota,
       (to_timestamp(((e."examenReposicion"->'fecha'->>'$date')::numeric) / 1000.0) AT TIME ZONE 'UTC') AS fecha
FROM evaluaciones e
WHERE e."examenReposicion" IS NOT NULL;

-- ===== valoraciones_docentes =====
CREATE OR REPLACE VIEW vw_valoraciones AS
SELECT v._id::varchar(60)                        AS valoracion_id,
       lower(v."periodoId")::varchar(36)         AS periodo_id,
       v."seccionId"::varchar(36)                AS seccion_id,
       v."claseId"::varchar(36)                  AS clase_id,
       v."docenteId"::varchar(36)                AS docente_id,
       round(v.matriculados)::int                AS matriculados,
       round(v.respondieron)::int                AS respondieron,
       v."promedioGeneral"::numeric(4,2)         AS promedio_general,
       (v.dimensiones->>'dominioTematico')::numeric(4,2) AS dominio_tematico,
       (v.dimensiones->>'metodologia')::numeric(4,2)     AS metodologia,
       (v.dimensiones->>'puntualidad')::numeric(4,2)     AS puntualidad,
       (v.dimensiones->>'trato')::numeric(4,2)           AS trato,
       (v.dimensiones->>'evaluacion')::numeric(4,2)      AS evaluacion,
       (v.distribucion->>'1')::numeric::int      AS dist_1,
       (v.distribucion->>'2')::numeric::int      AS dist_2,
       (v.distribucion->>'3')::numeric::int      AS dist_3,
       (v.distribucion->>'4')::numeric::int      AS dist_4,
       (v.distribucion->>'5')::numeric::int      AS dist_5,
       json_array_length(COALESCE(v.comentarios, '[]'::json)) AS cantidad_comentarios,
       v."cerradaEn"                             AS cerrada_en
FROM valoraciones_docentes v;

CREATE OR REPLACE VIEW vw_valoraciones_comentarios AS
SELECT v._id::varchar(60)                        AS valoracion_id,
       lower(v."periodoId")::varchar(36)         AS periodo_id,
       v."seccionId"::varchar(36)                AS seccion_id,
       c.ord::int                                AS orden,
       c.txt::varchar(500)                       AS comentario
FROM valoraciones_docentes v
CROSS JOIN LATERAL json_array_elements_text(COALESCE(v.comentarios, '[]'::json)) WITH ORDINALITY AS c(txt, ord);

-- ===== expedientes_academicos =====
CREATE OR REPLACE VIEW vw_expedientes AS
SELECT x._id::varchar(20)                        AS estudiante_id,
       x.iag::numeric(5,2)                       AS iag,
       x."estadoAcademico"::varchar(30)          AS estado_academico,
       json_array_length(COALESCE(x.aprobadas, '[]'::json)) AS total_aprobadas,
       json_array_length(COALESCE(x.periodos, '[]'::json))  AS total_periodos,
       x."actualizadoEn"                         AS actualizado_en
FROM expedientes_academicos x;

CREATE OR REPLACE VIEW vw_expedientes_aprobadas AS
SELECT x._id::varchar(20)                        AS estudiante_id,
       (a->>'claseId')::varchar(36)              AS clase_id,
       (a->>'claseCodigo')::varchar(20)          AS clase_codigo
FROM expedientes_academicos x
CROSS JOIN LATERAL json_array_elements(COALESCE(x.aprobadas, '[]'::json)) AS a;

CREATE OR REPLACE VIEW vw_expedientes_periodos AS
SELECT x._id::varchar(20)                        AS estudiante_id,
       lower(p->>'periodoId')::varchar(36)       AS periodo_id,
       (p->>'matriculas')::numeric::int          AS matriculas,
       (p->>'iap')::numeric(5,2)                 AS iap
FROM expedientes_academicos x
CROSS JOIN LATERAL json_array_elements(COALESCE(x.periodos, '[]'::json)) AS p;

-- ===== bitacora_calificaciones =====
CREATE OR REPLACE VIEW vw_bitacora AS
SELECT b._id::varchar(60)                        AS bitacora_id,
       b.tipo::varchar(50)                       AS tipo,
       lower(b."periodoId")::varchar(36)         AS periodo_id,
       b."seccionId"::varchar(36)                AS seccion_id,
       b."claseId"::varchar(36)                  AS clase_id,
       b."estudianteId"::varchar(20)             AS estudiante_id,
       b."evaluacionId"::varchar(60)             AS evaluacion_id,
       (b.actor->>'rol')::varchar(30)            AS actor_rol,
       (b.actor->>'id')::varchar(36)             AS actor_id,
       b."notaAnterior"::numeric(6,2)            AS nota_anterior,
       b."notaNueva"::numeric(6,2)               AS nota_nueva,
       b.motivo::varchar(200)                    AS motivo,
       b.fecha                                   AS fecha
FROM bitacora_calificaciones b;
