-- CREATE DATABASE registro_matricula;  -- Ejecutar fuera de este script y conectarse a la base antes de correrlo.

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS citus;

SET search_path TO public;

-- =========================================================
-- TABLAS
-- =========================================================

CREATE TABLE public.centros_regionales (
    id_centro_regional uuid NOT NULL DEFAULT gen_random_uuid(),
    nombre_centro      varchar(100),
    CONSTRAINT pk_centros_regionales PRIMARY KEY (id_centro_regional),
    CONSTRAINT uq_centros_regionales_nombre_centro UNIQUE (nombre_centro)
);

CREATE TABLE public.facultades (
    id_facultad     uuid NOT NULL DEFAULT gen_random_uuid(),
    nombre_facultad varchar(100),
    CONSTRAINT pk_facultades PRIMARY KEY (id_facultad),
    CONSTRAINT uq_facultades_nombre_facultad UNIQUE (nombre_facultad)
);

CREATE TABLE public.periodos_academicos (
    id_periodo         uuid NOT NULL DEFAULT gen_random_uuid(),
    numero_pac         smallint NOT NULL,
    fecha_inicio       date NOT NULL,
    fecha_finalizacion date NOT NULL,
    CONSTRAINT pk_periodos_academicos PRIMARY KEY (id_periodo)
);

CREATE TABLE public.clases (
    id_clase               uuid NOT NULL DEFAULT gen_random_uuid(),
    nombre_clase           varchar(150) NOT NULL,
    codigo_clase           varchar(6) NOT NULL,
    uv                     smallint NOT NULL,
    facultades_id_facultad uuid,
    CONSTRAINT pk_clases PRIMARY KEY (id_clase),
    CONSTRAINT uq_clases_codigo_clase UNIQUE (codigo_clase)
);

CREATE TABLE public.prerrequisitos_clases (
    id_clase         uuid NOT NULL,
    id_prerrequisito uuid NOT NULL,
    CONSTRAINT pk_prerrequisitos_clases PRIMARY KEY (id_clase, id_prerrequisito),
    CONSTRAINT chk_prerrequisitos_clases_distinto CHECK (id_clase <> id_prerrequisito)
);

-- Distribuidas por usuario_id (grupo de co-localización "usuarios")
CREATE TABLE public.usuarios (
    usuario_id                            uuid NOT NULL DEFAULT gen_random_uuid(),
    primer_nombre                         varchar(50) NOT NULL,
    segundo_nombre                        varchar(50),
    primer_apellido                       varchar(50) NOT NULL,
    segundo_apellido                      varchar(50) NOT NULL,
    email                                 varchar(50) NOT NULL,
    fecha_nacimiento                      date NOT NULL,
    fecha_registro                        date NOT NULL,
    centros_regionales_id_centro_regional uuid,
    CONSTRAINT pk_usuarios PRIMARY KEY (usuario_id)
    -- uq_usuarios_email: Citus no permite UNIQUE(email) en tabla distribuida sin la columna de distribución.
    -- Se aplica unicidad de email a nivel de aplicación.
);

CREATE TABLE public.telefonos (
    id_telefono         uuid NOT NULL DEFAULT gen_random_uuid(),
    numero_telefono     varchar(8) NOT NULL,
    usuarios_usuario_id uuid NOT NULL,
    CONSTRAINT pk_telefonos PRIMARY KEY (id_telefono, usuarios_usuario_id)
);

CREATE TABLE public.direcciones (
    id_direccion        uuid NOT NULL DEFAULT gen_random_uuid(),
    direccion           varchar(50),
    id_direccion_padre  uuid,
    usuarios_usuario_id uuid NOT NULL,
    CONSTRAINT pk_direcciones PRIMARY KEY (id_direccion, usuarios_usuario_id)
);

CREATE TABLE public.estudiantes (
    id_estudiante       uuid NOT NULL DEFAULT gen_random_uuid(),
    numero_cuenta       varchar(11) NOT NULL,
    usuarios_usuario_id uuid NOT NULL,
    CONSTRAINT pk_estudiantes PRIMARY KEY (id_estudiante, usuarios_usuario_id),
    CONSTRAINT uq_estudiantes_usuario UNIQUE (usuarios_usuario_id),
    -- Unicidad global de numero_cuenta no soportada por Citus sin columna de distribución;
    -- se garantiza por usuario (1 estudiante por usuario) y a nivel de aplicación.
    CONSTRAINT uq_estudiantes_numero_cuenta UNIQUE (numero_cuenta, usuarios_usuario_id)
);

CREATE TABLE public.docentes (
    id_docente          uuid NOT NULL DEFAULT gen_random_uuid(),
    usuarios_usuario_id uuid NOT NULL,
    CONSTRAINT pk_docentes PRIMARY KEY (id_docente, usuarios_usuario_id),
    CONSTRAINT uq_docentes_usuario UNIQUE (usuarios_usuario_id)
);

CREATE TABLE public.estudiantes_x_secciones (
    id_estudiante                  uuid NOT NULL,
    id_seccion                     uuid NOT NULL,
    usuarios_usuario_id            uuid NOT NULL,
    fecha_registro                 date NOT NULL,
    periodos_academicos_id_periodo uuid,
    CONSTRAINT pk_estudiantes_x_secciones PRIMARY KEY (id_estudiante, id_seccion, usuarios_usuario_id)
);

CREATE TABLE public.aprobadas_x_estudiantes (
    id_estudiante       uuid NOT NULL,
    id_clase            uuid NOT NULL,
    usuarios_usuario_id uuid NOT NULL,
    es_aprobada         boolean NOT NULL,
    CONSTRAINT pk_aprobadas_x_estudiantes PRIMARY KEY (id_estudiante, id_clase, usuarios_usuario_id)
);

-- Distribuida por id_seccion (grupo de co-localización independiente)
CREATE TABLE public.secciones (
    id_seccion                            uuid NOT NULL DEFAULT gen_random_uuid(),
    seccion                               varchar(4) NOT NULL,
    hora_inicio                           varchar(4) NOT NULL,
    hora_finalizacion                     varchar(4) NOT NULL,
    docentes_id_docente                   uuid,
    clases_id_clase                       uuid,
    centros_regionales_id_centro_regional uuid,
    CONSTRAINT pk_secciones PRIMARY KEY (id_seccion)
);

-- =========================================================
-- CITUS: DISTRIBUCIÓN Y CO-LOCALIZACIÓN
-- =========================================================

SELECT create_reference_table('public.centros_regionales');
SELECT create_reference_table('public.facultades');
SELECT create_reference_table('public.periodos_academicos');
SELECT create_reference_table('public.clases');
SELECT create_reference_table('public.prerrequisitos_clases');

SELECT create_distributed_table('public.usuarios', 'usuario_id');
SELECT create_distributed_table('public.telefonos', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.direcciones', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.estudiantes', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.docentes', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.estudiantes_x_secciones', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.aprobadas_x_estudiantes', 'usuarios_usuario_id', colocate_with => 'public.usuarios');
SELECT create_distributed_table('public.secciones', 'id_seccion', colocate_with => 'none');

-- =========================================================
-- FOREIGN KEYS (ON UPDATE NO ACTION en todas)
-- =========================================================

-- Referencia -> referencia
ALTER TABLE public.clases ADD CONSTRAINT fk_clases_facultades
    FOREIGN KEY (facultades_id_facultad) REFERENCES public.facultades (id_facultad)
    MATCH FULL ON DELETE SET NULL ON UPDATE NO ACTION;

ALTER TABLE public.prerrequisitos_clases ADD CONSTRAINT fk_prerrequisitos_clases_clases_prerrequisito
    FOREIGN KEY (id_prerrequisito) REFERENCES public.clases (id_clase)
    MATCH SIMPLE ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE public.prerrequisitos_clases ADD CONSTRAINT fk_prerrequisitos_clases_clases
    FOREIGN KEY (id_clase) REFERENCES public.clases (id_clase)
    MATCH SIMPLE ON DELETE NO ACTION ON UPDATE NO ACTION;

-- Distribuida -> referencia
ALTER TABLE public.usuarios ADD CONSTRAINT fk_usuarios_centros_regionales
    FOREIGN KEY (centros_regionales_id_centro_regional) REFERENCES public.centros_regionales (id_centro_regional)
    MATCH FULL ON DELETE SET NULL ON UPDATE NO ACTION;

ALTER TABLE public.secciones ADD CONSTRAINT fk_secciones_clases
    FOREIGN KEY (clases_id_clase) REFERENCES public.clases (id_clase)
    MATCH FULL ON DELETE SET NULL ON UPDATE NO ACTION;

ALTER TABLE public.secciones ADD CONSTRAINT fk_secciones_centros_regionales
    FOREIGN KEY (centros_regionales_id_centro_regional) REFERENCES public.centros_regionales (id_centro_regional)
    MATCH FULL ON DELETE SET NULL ON UPDATE NO ACTION;

ALTER TABLE public.estudiantes_x_secciones ADD CONSTRAINT fk_estudiantes_x_secciones_periodos_academicos
    FOREIGN KEY (periodos_academicos_id_periodo) REFERENCES public.periodos_academicos (id_periodo)
    MATCH FULL ON DELETE SET NULL ON UPDATE NO ACTION;

ALTER TABLE public.aprobadas_x_estudiantes ADD CONSTRAINT fk_aprobadas_x_estudiantes_clases
    FOREIGN KEY (id_clase) REFERENCES public.clases (id_clase)
    MATCH SIMPLE ON DELETE CASCADE ON UPDATE NO ACTION;

-- Distribuida -> distribuida (co-localizadas en usuarios_usuario_id).
-- SET NULL sobre la columna de distribución no es soportado: se usa CASCADE en DELETE.
ALTER TABLE public.telefonos ADD CONSTRAINT fk_telefonos_usuarios
    FOREIGN KEY (usuarios_usuario_id) REFERENCES public.usuarios (usuario_id)
    MATCH FULL ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE public.direcciones ADD CONSTRAINT fk_direcciones_usuarios
    FOREIGN KEY (usuarios_usuario_id) REFERENCES public.usuarios (usuario_id)
    MATCH FULL ON DELETE CASCADE ON UPDATE NO ACTION;

-- Autorreferencia: el padre debe pertenecer al mismo usuario (incluye columna de distribución).
ALTER TABLE public.direcciones ADD CONSTRAINT fk_direcciones_direcciones_padre
    FOREIGN KEY (id_direccion_padre, usuarios_usuario_id) REFERENCES public.direcciones (id_direccion, usuarios_usuario_id)
    MATCH SIMPLE ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE public.estudiantes ADD CONSTRAINT fk_estudiantes_usuarios
    FOREIGN KEY (usuarios_usuario_id) REFERENCES public.usuarios (usuario_id)
    MATCH FULL ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE public.docentes ADD CONSTRAINT fk_docentes_usuarios
    FOREIGN KEY (usuarios_usuario_id) REFERENCES public.usuarios (usuario_id)
    MATCH FULL ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE public.estudiantes_x_secciones ADD CONSTRAINT fk_estudiantes_x_secciones_estudiantes
    FOREIGN KEY (id_estudiante, usuarios_usuario_id) REFERENCES public.estudiantes (id_estudiante, usuarios_usuario_id)
    MATCH SIMPLE ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE public.aprobadas_x_estudiantes ADD CONSTRAINT fk_aprobadas_x_estudiantes_estudiantes
    FOREIGN KEY (id_estudiante, usuarios_usuario_id) REFERENCES public.estudiantes (id_estudiante, usuarios_usuario_id)
    MATCH SIMPLE ON DELETE CASCADE ON UPDATE NO ACTION;

-- FKs NO soportadas por Citus (tablas distribuidas en grupos de co-localización distintos); validar en la aplicación:
--   secciones.docentes_id_docente        -> docentes.id_docente
--   estudiantes_x_secciones.id_seccion   -> secciones.id_seccion

-- =========================================================
-- ÍNDICES EN COLUMNAS FK
-- =========================================================

CREATE INDEX idx_usuarios_centros_regionales ON public.usuarios (centros_regionales_id_centro_regional);
CREATE INDEX idx_telefonos_usuarios ON public.telefonos (usuarios_usuario_id);
CREATE INDEX idx_direcciones_usuarios ON public.direcciones (usuarios_usuario_id);
CREATE INDEX idx_direcciones_direccion_padre ON public.direcciones (id_direccion_padre);
CREATE INDEX idx_clases_facultades ON public.clases (facultades_id_facultad);
CREATE INDEX idx_prerrequisitos_clases_prerrequisito ON public.prerrequisitos_clases (id_prerrequisito);
CREATE INDEX idx_secciones_docentes ON public.secciones (docentes_id_docente);
CREATE INDEX idx_secciones_clases ON public.secciones (clases_id_clase);
CREATE INDEX idx_secciones_centros_regionales ON public.secciones (centros_regionales_id_centro_regional);
CREATE INDEX idx_estudiantes_x_secciones_seccion ON public.estudiantes_x_secciones (id_seccion);
CREATE INDEX idx_estudiantes_x_secciones_estudiante ON public.estudiantes_x_secciones (id_estudiante, usuarios_usuario_id);
CREATE INDEX idx_estudiantes_x_secciones_periodo ON public.estudiantes_x_secciones (periodos_academicos_id_periodo);
CREATE INDEX idx_aprobadas_x_estudiantes_clase ON public.aprobadas_x_estudiantes (id_clase);
CREATE INDEX idx_aprobadas_x_estudiantes_estudiante ON public.aprobadas_x_estudiantes (id_estudiante, usuarios_usuario_id);