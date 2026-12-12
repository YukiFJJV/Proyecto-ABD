-- Se ejecuta una sola vez, al crear el volumen puente_data por primera vez.
CREATE EXTENSION IF NOT EXISTS mongo_fdw;

CREATE SERVER mongo_server
  FOREIGN DATA WRAPPER mongo_fdw
  OPTIONS (address 'mongo', port '27017');

CREATE USER MAPPING FOR postgres SERVER mongo_server;

-- Nombres de columna con comillas dobles y en camelCase: deben coincidir con los campos de Mongo.
-- _id es texto (no ObjectId): no puede ser tipo name. Textos como varchar(n) (con "text" el gateway de Oracle los ve como LONG).
-- Anidados como json; numeros como float8.

CREATE FOREIGN TABLE evaluaciones (
  _id varchar(60),
  "periodoId" varchar(36),
  "seccionId" varchar(36),
  "claseId" varchar(36),
  "claseCodigo" varchar(20),
  "estudianteId" varchar(20),
  "docenteId" varchar(36),
  parciales json,
  "examenReposicion" json,
  "notaFinal" float8,
  resultado varchar(30),
  "creadoEn" timestamp
) SERVER mongo_server OPTIONS (database 'evaluacion_docente', collection 'evaluaciones');

CREATE FOREIGN TABLE valoraciones_docentes (
  _id varchar(60),
  "periodoId" varchar(36),
  "seccionId" varchar(36),
  "claseId" varchar(36),
  "docenteId" varchar(36),
  matriculados float8,
  respondieron float8,
  dimensiones json,
  "promedioGeneral" float8,
  distribucion json,
  comentarios json,
  "cerradaEn" timestamp
) SERVER mongo_server OPTIONS (database 'evaluacion_docente', collection 'valoraciones_docentes');

CREATE FOREIGN TABLE expedientes_academicos (
  _id varchar(20),
  aprobadas json,
  periodos json,
  iag float8,
  "estadoAcademico" varchar(30),
  "actualizadoEn" timestamp
) SERVER mongo_server OPTIONS (database 'evaluacion_docente', collection 'expedientes_academicos');

CREATE FOREIGN TABLE bitacora_calificaciones (
  _id varchar(60),
  tipo varchar(50),
  "periodoId" varchar(36),
  "seccionId" varchar(36),
  "claseId" varchar(36),
  "estudianteId" varchar(20),
  "evaluacionId" varchar(60),
  actor json,
  "notaAnterior" float8,
  "notaNueva" float8,
  motivo varchar(200),
  fecha timestamp
) SERVER mongo_server OPTIONS (database 'evaluacion_docente', collection 'bitacora_calificaciones');
