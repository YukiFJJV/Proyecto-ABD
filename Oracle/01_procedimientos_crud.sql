SET DEFINE OFF;

CREATE OR REPLACE FUNCTION fn_nuevo_uuid RETURN VARCHAR2 IS
  h VARCHAR2(32) := LOWER(RAWTOHEX(SYS_GUID()));
BEGIN
  RETURN SUBSTR(h,1,8) || '-' || SUBSTR(h,9,4) || '-' || SUBSTR(h,13,4) || '-' || SUBSTR(h,17,4) || '-' || SUBSTR(h,21,12);
END fn_nuevo_uuid;
/

CREATE OR REPLACE PROCEDURE sp_docente_insertar (
  p_codigo           IN  VARCHAR2,
  p_nombre_1         IN  VARCHAR2,
  p_nombre_2         IN  VARCHAR2,
  p_apellido_1       IN  VARCHAR2,
  p_apellido_2       IN  VARCHAR2,
  p_dni              IN  VARCHAR2,
  p_fecha_nacimiento IN  DATE,
  p_id_genero        IN  VARCHAR2,
  o_id_docente       OUT VARCHAR2
) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
BEGIN
  IF p_codigo IS NULL OR p_nombre_1 IS NULL OR p_apellido_1 IS NULL OR p_dni IS NULL OR p_id_genero IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Codigo, primer nombre, primer apellido, DNI y genero son obligatorios');
  END IF;
  SELECT COUNT(*) INTO v_n FROM generos WHERE id_genero = p_id_genero;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El genero indicado no existe');
  END IF;
  v_persona    := fn_nuevo_uuid;
  o_id_docente := fn_nuevo_uuid;
  INSERT INTO personas (id_persona, nombre_1, nombre_2, apellido_1, apellido_2, dni, fecha_nacimiento, generos_id_genero)
  VALUES (v_persona, p_nombre_1, p_nombre_2, p_apellido_1, p_apellido_2, p_dni, p_fecha_nacimiento, p_id_genero);
  INSERT INTO docentes (id_docente, codigo_docente, personas_id_persona)
  VALUES (o_id_docente, p_codigo, v_persona);
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe un docente o persona con ese DNI o codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_docente_insertar;
/

CREATE OR REPLACE PROCEDURE sp_docente_actualizar (
  p_id_docente       IN VARCHAR2,
  p_codigo           IN VARCHAR2,
  p_nombre_1         IN VARCHAR2,
  p_nombre_2         IN VARCHAR2,
  p_apellido_1       IN VARCHAR2,
  p_apellido_2       IN VARCHAR2,
  p_dni              IN VARCHAR2,
  p_fecha_nacimiento IN DATE,
  p_id_genero        IN VARCHAR2
) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
BEGIN
  IF p_codigo IS NULL OR p_nombre_1 IS NULL OR p_apellido_1 IS NULL OR p_dni IS NULL OR p_id_genero IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Codigo, primer nombre, primer apellido, DNI y genero son obligatorios');
  END IF;
  BEGIN
    SELECT personas_id_persona INTO v_persona FROM docentes WHERE id_docente = p_id_docente;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20002, 'El docente no existe');
  END;
  SELECT COUNT(*) INTO v_n FROM generos WHERE id_genero = p_id_genero;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El genero indicado no existe');
  END IF;
  UPDATE personas
     SET nombre_1 = p_nombre_1, nombre_2 = p_nombre_2, apellido_1 = p_apellido_1, apellido_2 = p_apellido_2,
         dni = p_dni, fecha_nacimiento = p_fecha_nacimiento, generos_id_genero = p_id_genero
   WHERE id_persona = v_persona;
  UPDATE docentes SET codigo_docente = p_codigo WHERE id_docente = p_id_docente;
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe otro docente o persona con ese DNI o codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_docente_actualizar;
/

CREATE OR REPLACE PROCEDURE sp_docente_eliminar (p_id_docente IN VARCHAR2) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
  e_hijos   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_hijos, -2292);
BEGIN
  BEGIN
    SELECT personas_id_persona INTO v_persona FROM docentes WHERE id_docente = p_id_docente;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20002, 'El docente no existe');
  END;
  SELECT COUNT(*) INTO v_n FROM clases WHERE docentes_id_docente = p_id_docente;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'No se puede eliminar: el docente tiene clases asignadas');
  END IF;
  SELECT COUNT(*) INTO v_n FROM contratos WHERE docentes_id_docente = p_id_docente;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'No se puede eliminar: el docente tiene contratos');
  END IF;
  DELETE FROM docentes WHERE id_docente = p_id_docente;
  BEGIN
    DELETE FROM personas WHERE id_persona = v_persona;
  EXCEPTION
    WHEN e_hijos THEN NULL;
  END;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_docente_eliminar;
/

CREATE OR REPLACE PROCEDURE sp_docente_obtener (p_id_docente IN VARCHAR2, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT d.id_docente, d.codigo_docente, p.nombre_1, p.nombre_2, p.apellido_1, p.apellido_2, p.dni,
           p.fecha_nacimiento, p.generos_id_genero AS id_genero, g.nombre_genero AS genero
      FROM docentes d
      JOIN personas p ON p.id_persona = d.personas_id_persona
      JOIN generos g  ON g.id_genero = p.generos_id_genero
     WHERE d.id_docente = p_id_docente;
END sp_docente_obtener;
/

CREATE OR REPLACE PROCEDURE sp_docente_listar (p_buscar IN VARCHAR2 DEFAULT NULL, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT d.id_docente, d.codigo_docente, p.nombre_1, p.nombre_2, p.apellido_1, p.apellido_2, p.dni,
           p.fecha_nacimiento, p.generos_id_genero AS id_genero, g.nombre_genero AS genero
      FROM docentes d
      JOIN personas p ON p.id_persona = d.personas_id_persona
      JOIN generos g  ON g.id_genero = p.generos_id_genero
     WHERE p_buscar IS NULL
        OR UPPER(d.codigo_docente) LIKE '%' || UPPER(p_buscar) || '%'
        OR UPPER(p.nombre_1 || ' ' || p.apellido_1) LIKE '%' || UPPER(p_buscar) || '%'
        OR p.dni LIKE '%' || p_buscar || '%'
     ORDER BY d.codigo_docente;
END sp_docente_listar;
/

CREATE OR REPLACE PROCEDURE sp_alumno_insertar (
  p_numero_cuenta    IN VARCHAR2,
  p_nombre_1         IN VARCHAR2,
  p_nombre_2         IN VARCHAR2,
  p_apellido_1       IN VARCHAR2,
  p_apellido_2       IN VARCHAR2,
  p_dni              IN VARCHAR2,
  p_fecha_nacimiento IN DATE,
  p_id_genero        IN VARCHAR2
) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
BEGIN
  IF p_numero_cuenta IS NULL OR LENGTH(p_numero_cuenta) <> 11 OR p_nombre_1 IS NULL OR p_apellido_1 IS NULL
     OR p_dni IS NULL OR p_id_genero IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Numero de cuenta (11 caracteres), primer nombre, primer apellido, DNI y genero son obligatorios');
  END IF;
  SELECT COUNT(*) INTO v_n FROM generos WHERE id_genero = p_id_genero;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El genero indicado no existe');
  END IF;
  v_persona := fn_nuevo_uuid;
  INSERT INTO personas (id_persona, nombre_1, nombre_2, apellido_1, apellido_2, dni, fecha_nacimiento, generos_id_genero)
  VALUES (v_persona, p_nombre_1, p_nombre_2, p_apellido_1, p_apellido_2, p_dni, p_fecha_nacimiento, p_id_genero);
  INSERT INTO alumno (numero_cuenta, personas_id_persona) VALUES (p_numero_cuenta, v_persona);
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe un alumno o persona con ese numero de cuenta o DNI');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_alumno_insertar;
/

CREATE OR REPLACE PROCEDURE sp_alumno_actualizar (
  p_numero_cuenta    IN VARCHAR2,
  p_nombre_1         IN VARCHAR2,
  p_nombre_2         IN VARCHAR2,
  p_apellido_1       IN VARCHAR2,
  p_apellido_2       IN VARCHAR2,
  p_dni              IN VARCHAR2,
  p_fecha_nacimiento IN DATE,
  p_id_genero        IN VARCHAR2
) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
BEGIN
  IF p_nombre_1 IS NULL OR p_apellido_1 IS NULL OR p_dni IS NULL OR p_id_genero IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Primer nombre, primer apellido, DNI y genero son obligatorios');
  END IF;
  BEGIN
    SELECT personas_id_persona INTO v_persona FROM alumno WHERE numero_cuenta = p_numero_cuenta;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20002, 'El alumno no existe');
  END;
  SELECT COUNT(*) INTO v_n FROM generos WHERE id_genero = p_id_genero;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El genero indicado no existe');
  END IF;
  UPDATE personas
     SET nombre_1 = p_nombre_1, nombre_2 = p_nombre_2, apellido_1 = p_apellido_1, apellido_2 = p_apellido_2,
         dni = p_dni, fecha_nacimiento = p_fecha_nacimiento, generos_id_genero = p_id_genero
   WHERE id_persona = v_persona;
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe otra persona con ese DNI');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_alumno_actualizar;
/

CREATE OR REPLACE PROCEDURE sp_alumno_eliminar (p_numero_cuenta IN VARCHAR2) AS
  v_persona VARCHAR2(36);
  v_n       NUMBER;
  e_hijos   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_hijos, -2292);
BEGIN
  BEGIN
    SELECT personas_id_persona INTO v_persona FROM alumno WHERE numero_cuenta = p_numero_cuenta;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20002, 'El alumno no existe');
  END;
  SELECT COUNT(*) INTO v_n FROM alumons_clases WHERE alumno_numero_cuenta = p_numero_cuenta;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'No se puede eliminar: el alumno tiene clases registradas');
  END IF;
  DELETE FROM alumno WHERE numero_cuenta = p_numero_cuenta;
  BEGIN
    DELETE FROM personas WHERE id_persona = v_persona;
  EXCEPTION
    WHEN e_hijos THEN NULL;
  END;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_alumno_eliminar;
/

CREATE OR REPLACE PROCEDURE sp_alumno_obtener (p_numero_cuenta IN VARCHAR2, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT a.numero_cuenta, p.nombre_1, p.nombre_2, p.apellido_1, p.apellido_2, p.dni,
           p.fecha_nacimiento, p.generos_id_genero AS id_genero, g.nombre_genero AS genero
      FROM alumno a
      JOIN personas p ON p.id_persona = a.personas_id_persona
      JOIN generos g  ON g.id_genero = p.generos_id_genero
     WHERE a.numero_cuenta = p_numero_cuenta;
END sp_alumno_obtener;
/

CREATE OR REPLACE PROCEDURE sp_alumno_listar (p_buscar IN VARCHAR2 DEFAULT NULL, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT a.numero_cuenta, p.nombre_1, p.nombre_2, p.apellido_1, p.apellido_2, p.dni,
           p.fecha_nacimiento, p.generos_id_genero AS id_genero, g.nombre_genero AS genero
      FROM alumno a
      JOIN personas p ON p.id_persona = a.personas_id_persona
      JOIN generos g  ON g.id_genero = p.generos_id_genero
     WHERE p_buscar IS NULL
        OR a.numero_cuenta LIKE '%' || p_buscar || '%'
        OR UPPER(p.nombre_1 || ' ' || p.apellido_1) LIKE '%' || UPPER(p_buscar) || '%'
        OR p.dni LIKE '%' || p_buscar || '%'
     ORDER BY a.numero_cuenta;
END sp_alumno_listar;
/

CREATE OR REPLACE PROCEDURE sp_asignatura_insertar (
  p_nombre        IN  VARCHAR2,
  p_codigo        IN  VARCHAR2,
  o_id_asignatura OUT VARCHAR2
) AS
BEGIN
  IF p_nombre IS NULL OR p_codigo IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Nombre y codigo de la asignatura son obligatorios');
  END IF;
  o_id_asignatura := fn_nuevo_uuid;
  INSERT INTO asignatura (id_asignatura, nombre_asignatura, codigo_asignatura)
  VALUES (o_id_asignatura, p_nombre, p_codigo);
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe una asignatura con ese codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_asignatura_insertar;
/

CREATE OR REPLACE PROCEDURE sp_asignatura_actualizar (
  p_id_asignatura IN VARCHAR2,
  p_nombre        IN VARCHAR2,
  p_codigo        IN VARCHAR2
) AS
BEGIN
  IF p_nombre IS NULL OR p_codigo IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Nombre y codigo de la asignatura son obligatorios');
  END IF;
  UPDATE asignatura SET nombre_asignatura = p_nombre, codigo_asignatura = p_codigo
   WHERE id_asignatura = p_id_asignatura;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La asignatura no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe otra asignatura con ese codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_asignatura_actualizar;
/

CREATE OR REPLACE PROCEDURE sp_asignatura_eliminar (p_id_asignatura IN VARCHAR2) AS
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM clases WHERE asignatura_id_asignatura = p_id_asignatura;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'No se puede eliminar: la asignatura tiene clases');
  END IF;
  DELETE FROM asignatura WHERE id_asignatura = p_id_asignatura;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La asignatura no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_asignatura_eliminar;
/

CREATE OR REPLACE PROCEDURE sp_asignatura_obtener (p_id_asignatura IN VARCHAR2, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT id_asignatura, nombre_asignatura, codigo_asignatura
      FROM asignatura WHERE id_asignatura = p_id_asignatura;
END sp_asignatura_obtener;
/

CREATE OR REPLACE PROCEDURE sp_asignatura_listar (p_buscar IN VARCHAR2 DEFAULT NULL, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT id_asignatura, nombre_asignatura, codigo_asignatura
      FROM asignatura
     WHERE p_buscar IS NULL
        OR UPPER(nombre_asignatura) LIKE '%' || UPPER(p_buscar) || '%'
        OR UPPER(codigo_asignatura) LIKE '%' || UPPER(p_buscar) || '%'
     ORDER BY codigo_asignatura;
END sp_asignatura_listar;
/

CREATE OR REPLACE PROCEDURE sp_clase_insertar (
  p_id_asignatura IN  VARCHAR2,
  p_id_docente    IN  VARCHAR2,
  p_cupos         IN  NUMBER,
  p_periodo       IN  VARCHAR2,
  p_codigo        IN  VARCHAR2,
  o_id_clase      OUT VARCHAR2
) AS
  v_n NUMBER;
BEGIN
  IF p_id_asignatura IS NULL OR p_id_docente IS NULL OR p_codigo IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Asignatura, docente y codigo de la clase son obligatorios');
  END IF;
  IF p_cupos IS NOT NULL AND p_cupos < 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Los cupos no pueden ser negativos');
  END IF;
  SELECT COUNT(*) INTO v_n FROM asignatura WHERE id_asignatura = p_id_asignatura;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La asignatura indicada no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM docentes WHERE id_docente = p_id_docente;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El docente indicado no existe');
  END IF;
  o_id_clase := fn_nuevo_uuid;
  INSERT INTO clases (id_clase, cupos_maximos, asignatura_id_asignatura, docentes_id_docente, periodo_academico, codigo_clase)
  VALUES (o_id_clase, p_cupos, p_id_asignatura, p_id_docente, p_periodo, p_codigo);
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe una clase con ese codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_clase_insertar;
/

CREATE OR REPLACE PROCEDURE sp_clase_actualizar (
  p_id_clase      IN VARCHAR2,
  p_id_asignatura IN VARCHAR2,
  p_id_docente    IN VARCHAR2,
  p_cupos         IN NUMBER,
  p_periodo       IN VARCHAR2,
  p_codigo        IN VARCHAR2
) AS
  v_n NUMBER;
BEGIN
  IF p_id_asignatura IS NULL OR p_id_docente IS NULL OR p_codigo IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Asignatura, docente y codigo de la clase son obligatorios');
  END IF;
  IF p_cupos IS NOT NULL AND p_cupos < 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Los cupos no pueden ser negativos');
  END IF;
  SELECT COUNT(*) INTO v_n FROM asignatura WHERE id_asignatura = p_id_asignatura;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La asignatura indicada no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM docentes WHERE id_docente = p_id_docente;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El docente indicado no existe');
  END IF;
  UPDATE clases
     SET asignatura_id_asignatura = p_id_asignatura, docentes_id_docente = p_id_docente,
         cupos_maximos = p_cupos, periodo_academico = p_periodo, codigo_clase = p_codigo
   WHERE id_clase = p_id_clase;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La clase no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20004, 'Ya existe otra clase con ese codigo');
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_clase_actualizar;
/

CREATE OR REPLACE PROCEDURE sp_clase_eliminar (p_id_clase IN VARCHAR2) AS
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM alumons_clases WHERE clases_id_clase = p_id_clase;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'No se puede eliminar: la clase tiene alumnos registrados');
  END IF;
  DELETE FROM clases WHERE id_clase = p_id_clase;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'La clase no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_clase_eliminar;
/

CREATE OR REPLACE PROCEDURE sp_clase_obtener (p_id_clase IN VARCHAR2, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT c.id_clase, c.codigo_clase, c.asignatura_id_asignatura AS id_asignatura, a.nombre_asignatura,
           c.docentes_id_docente AS id_docente, d.codigo_docente, c.cupos_maximos, c.periodo_academico
      FROM clases c
      JOIN asignatura a ON a.id_asignatura = c.asignatura_id_asignatura
      JOIN docentes d   ON d.id_docente = c.docentes_id_docente
     WHERE c.id_clase = p_id_clase;
END sp_clase_obtener;
/

CREATE OR REPLACE PROCEDURE sp_clase_listar (p_id_asignatura IN VARCHAR2 DEFAULT NULL, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT c.id_clase, c.codigo_clase, c.asignatura_id_asignatura AS id_asignatura, a.nombre_asignatura,
            c.docentes_id_docente AS id_docente, d.codigo_docente, c.cupos_maximos, c.periodo_academico
        FROM clases c
        JOIN asignatura a ON a.id_asignatura = c.asignatura_id_asignatura
        JOIN docentes d   ON d.id_docente = c.docentes_id_docente
      WHERE p_id_asignatura IS NULL OR c.asignatura_id_asignatura = p_id_asignatura
      ORDER BY c.codigo_clase;
END sp_clase_listar;
/

CREATE OR REPLACE PROCEDURE sp_contrato_insertar (
  p_id_docente         IN  VARCHAR2,
  p_id_centro          IN  VARCHAR2,
  p_id_tipo_contrato   IN  VARCHAR2,
  p_salario            IN  NUMBER,
  p_fecha_contratacion IN  DATE,
  p_fecha_fin          IN  DATE,
  o_id_contrato        OUT VARCHAR2
) AS
  v_n NUMBER;
BEGIN
  IF p_id_docente IS NULL OR p_id_centro IS NULL OR p_id_tipo_contrato IS NULL
     OR p_salario IS NULL OR p_fecha_contratacion IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Docente, centro, tipo de contrato, salario y fecha de contratacion son obligatorios');
  END IF;
  IF p_salario <= 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'El salario debe ser mayor que cero');
  END IF;
  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_contratacion THEN
    RAISE_APPLICATION_ERROR(-20001, 'La fecha de fin no puede ser anterior a la fecha de contratacion');
  END IF;
  SELECT COUNT(*) INTO v_n FROM docentes WHERE id_docente = p_id_docente;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El docente indicado no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM centro_regional WHERE id_centro = p_id_centro;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El centro regional indicado no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM tipos_contratos WHERE id_contrato = p_id_tipo_contrato;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El tipo de contrato indicado no existe');
  END IF;
  o_id_contrato := fn_nuevo_uuid;
  INSERT INTO contratos (id_contrato, salario, fecha_contratacion, fecha_fin_contrato,
                         docentes_id_docente, centro_regional_id_centro, tipos_contratos_id_contrato)
  VALUES (o_id_contrato, p_salario, p_fecha_contratacion, p_fecha_fin, p_id_docente, p_id_centro, p_id_tipo_contrato);
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_contrato_insertar;
/

CREATE OR REPLACE PROCEDURE sp_contrato_actualizar (
  p_id_contrato        IN VARCHAR2,
  p_id_docente         IN VARCHAR2,
  p_id_centro          IN VARCHAR2,
  p_id_tipo_contrato   IN VARCHAR2,
  p_salario            IN NUMBER,
  p_fecha_contratacion IN DATE,
  p_fecha_fin          IN DATE
) AS
  v_n NUMBER;
BEGIN
  IF p_id_docente IS NULL OR p_id_centro IS NULL OR p_id_tipo_contrato IS NULL
     OR p_salario IS NULL OR p_fecha_contratacion IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001, 'Docente, centro, tipo de contrato, salario y fecha de contratacion son obligatorios');
  END IF;
  IF p_salario <= 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'El salario debe ser mayor que cero');
  END IF;
  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_contratacion THEN
    RAISE_APPLICATION_ERROR(-20001, 'La fecha de fin no puede ser anterior a la fecha de contratacion');
  END IF;
  SELECT COUNT(*) INTO v_n FROM docentes WHERE id_docente = p_id_docente;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El docente indicado no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM centro_regional WHERE id_centro = p_id_centro;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El centro regional indicado no existe');
  END IF;
  SELECT COUNT(*) INTO v_n FROM tipos_contratos WHERE id_contrato = p_id_tipo_contrato;
  IF v_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El tipo de contrato indicado no existe');
  END IF;
  UPDATE contratos
     SET salario = p_salario, fecha_contratacion = p_fecha_contratacion, fecha_fin_contrato = p_fecha_fin,
         docentes_id_docente = p_id_docente, centro_regional_id_centro = p_id_centro,
         tipos_contratos_id_contrato = p_id_tipo_contrato
   WHERE id_contrato = p_id_contrato;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El contrato no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_contrato_actualizar;
/

CREATE OR REPLACE PROCEDURE sp_contrato_eliminar (p_id_contrato IN VARCHAR2) AS
BEGIN
  DELETE FROM contratos WHERE id_contrato = p_id_contrato;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'El contrato no existe');
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END sp_contrato_eliminar;
/

CREATE OR REPLACE PROCEDURE sp_contrato_obtener (p_id_contrato IN VARCHAR2, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT k.id_contrato, k.docentes_id_docente AS id_docente, d.codigo_docente,
           k.centro_regional_id_centro AS id_centro, c.nombre_centro,
           k.tipos_contratos_id_contrato AS id_tipo_contrato, t.tipo_contrato,
           k.salario, k.fecha_contratacion, k.fecha_fin_contrato
      FROM contratos k
      JOIN docentes d         ON d.id_docente = k.docentes_id_docente
      JOIN centro_regional c  ON c.id_centro = k.centro_regional_id_centro
      JOIN tipos_contratos t  ON t.id_contrato = k.tipos_contratos_id_contrato
     WHERE k.id_contrato = p_id_contrato;
END sp_contrato_obtener;
/

CREATE OR REPLACE PROCEDURE sp_contrato_listar (p_id_docente IN VARCHAR2 DEFAULT NULL, o_cursor OUT SYS_REFCURSOR) AS
BEGIN
  OPEN o_cursor FOR
    SELECT k.id_contrato, k.docentes_id_docente AS id_docente, d.codigo_docente,
           k.centro_regional_id_centro AS id_centro, c.nombre_centro,
           k.tipos_contratos_id_contrato AS id_tipo_contrato, t.tipo_contrato,
           k.salario, k.fecha_contratacion, k.fecha_fin_contrato
      FROM contratos k
      JOIN docentes d         ON d.id_docente = k.docentes_id_docente
      JOIN centro_regional c  ON c.id_centro = k.centro_regional_id_centro
      JOIN tipos_contratos t  ON t.id_contrato = k.tipos_contratos_id_contrato
     WHERE p_id_docente IS NULL OR k.docentes_id_docente = p_id_docente
     ORDER BY k.fecha_contratacion DESC;
END sp_contrato_listar;
/

SHOW ERRORS
SELECT object_name, status FROM user_objects WHERE object_name LIKE 'SP\_%' ESCAPE '\' OR object_name = 'FN_NUEVO_UUID' ORDER BY object_name;
