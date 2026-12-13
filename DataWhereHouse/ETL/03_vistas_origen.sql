-- =====================================================================
-- Vistas de origen sobre los DB links (Postgres y Oracle fuente).
-- Por que existen: dentro de PL/SQL, Oracle resuelve los objetos remotos con el usuario del link
-- como esquema ("postgres"."tabla") y Postgres responde que esa relacion no existe. En una vista
-- (SQL normal) la consulta si funciona, y los procedimientos solo leen de estas vistas locales.
-- Ejecutar como dwh:  @03_vistas_origen.sql
-- =====================================================================
SET DEFINE OFF;

CREATE OR REPLACE VIEW v_pg_periodos AS
SELECT "id_periodo" AS id_periodo, "numero_pac" AS numero_pac,
       "fecha_inicio" AS fecha_inicio, "fecha_finalizacion" AS fecha_finalizacion
  FROM "periodos_academicos"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_centros AS
SELECT "id_centro_regional" AS id_centro_regional, "nombre_centro" AS nombre_centro
  FROM "centros_regionales"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_facultades AS
SELECT "id_facultad" AS id_facultad, "nombre_facultad" AS nombre_facultad
  FROM "facultades"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_clases AS
SELECT "id_clase" AS id_clase, "codigo_clase" AS codigo_clase, "nombre_clase" AS nombre_clase,
       "uv" AS uv, "facultades_id_facultad" AS id_facultad
  FROM "clases"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_usuarios AS
SELECT "usuario_id" AS usuario_id, "primer_nombre" AS primer_nombre, "segundo_nombre" AS segundo_nombre,
       "primer_apellido" AS primer_apellido, "segundo_apellido" AS segundo_apellido,
       "fecha_nacimiento" AS fecha_nacimiento, "fecha_registro" AS fecha_registro,
       "centros_regionales_id_centro_regional" AS id_centro_regional
  FROM "usuarios"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_docentes AS
SELECT "id_docente" AS id_docente, "usuarios_usuario_id" AS usuario_id
  FROM "docentes"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_estudiantes AS
SELECT "id_estudiante" AS id_estudiante, "numero_cuenta" AS numero_cuenta, "usuarios_usuario_id" AS usuario_id
  FROM "estudiantes"@lnk_pg_citus;

CREATE OR REPLACE VIEW v_pg_secciones AS
SELECT "id_seccion" AS id_seccion, "seccion" AS seccion, "hora_inicio" AS hora_inicio,
       "hora_finalizacion" AS hora_finalizacion, "docentes_id_docente" AS id_docente,
       "clases_id_clase" AS id_clase, "centros_regionales_id_centro_regional" AS id_centro_regional
  FROM "secciones"@lnk_pg_citus;


-- ---------- Oracle fuente (lnk_oracle_fuente) ----------
CREATE OR REPLACE VIEW v_ora_centros AS
SELECT id_centro, codigo_centro, id_ciudad_id_ciudad AS id_ciudad FROM centro_regional@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_ciudades AS
SELECT id_ciudad, nombre_ciudad, departamentos_id_departamento AS id_departamento FROM ciudades@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_departamentos AS
SELECT id_departamento, nombre_departamento FROM departamentos@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_generos AS
SELECT id_genero, nombre_genero FROM generos@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_personas AS
SELECT id_persona, generos_id_genero AS id_genero, nombre_1, fecha_nacimiento FROM personas@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_docentes AS
SELECT id_docente, codigo_docente, personas_id_persona AS id_persona FROM docentes@lnk_oracle_fuente;

CREATE OR REPLACE VIEW v_ora_alumno AS
SELECT numero_cuenta, personas_id_persona AS id_persona FROM alumno@lnk_oracle_fuente;

-- Prueba rapida: cada vista debe devolver filas
SELECT 'v_pg_periodos' vista, COUNT(*) filas FROM v_pg_periodos UNION ALL
SELECT 'v_pg_centros', COUNT(*) FROM v_pg_centros UNION ALL
SELECT 'v_pg_facultades', COUNT(*) FROM v_pg_facultades UNION ALL
SELECT 'v_pg_clases', COUNT(*) FROM v_pg_clases UNION ALL
SELECT 'v_pg_usuarios', COUNT(*) FROM v_pg_usuarios UNION ALL
SELECT 'v_pg_docentes', COUNT(*) FROM v_pg_docentes UNION ALL
SELECT 'v_pg_estudiantes', COUNT(*) FROM v_pg_estudiantes UNION ALL
SELECT 'v_pg_secciones', COUNT(*) FROM v_pg_secciones UNION ALL
SELECT 'v_ora_centros', COUNT(*) FROM v_ora_centros UNION ALL
SELECT 'v_ora_ciudades', COUNT(*) FROM v_ora_ciudades UNION ALL
SELECT 'v_ora_departamentos', COUNT(*) FROM v_ora_departamentos UNION ALL
SELECT 'v_ora_generos', COUNT(*) FROM v_ora_generos UNION ALL
SELECT 'v_ora_personas', COUNT(*) FROM v_ora_personas UNION ALL
SELECT 'v_ora_docentes', COUNT(*) FROM v_ora_docentes UNION ALL
SELECT 'v_ora_alumno', COUNT(*) FROM v_ora_alumno;
