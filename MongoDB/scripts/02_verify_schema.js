(function () {
  "use strict";

  const path = require("path");
  load(path.join(__dirname, "shared", "config.js"));
  load(path.join(__dirname, "shared", "pruebas.js"));
  const config = obtenerMongoConfig({ requireVerify: true });
  const dbName = config.dbName;
  const database = config.database;
  const fs = require("fs");
  const cargar = (nombre) => cargarDocumentoVerify(fs, nombre);
  const casos = (nombre) => require(path.join(__dirname, "features", nombre, "casos.js"))({ cargarDocumento: cargar });

  try {
    limpiarColeccionesVerify(database);
    coleccionesVerify.forEach((nombre) => database.getCollection(nombre).insertOne(cargar(nombre)));
    const periodos = casos("periodos_evaluacion");
    const instrumentos = casos("instrumentos_evaluacion");
    const evaluaciones = casos("evaluaciones_docentes");
    const comentarios = casos("comentarios_evaluacion");
    const resumenes = casos("resumenes_docentes");
    esperarError(() => database.periodos_evaluacion.insertOne(periodos.invalido()), 121);
    esperarError(() => database.instrumentos_evaluacion.insertOne(instrumentos.invalido()), 121);
    evaluaciones.invalidosPuntaje().forEach((documento) => esperarError(() => database.evaluaciones_docentes.insertOne(documento), 121));
    esperarError(() => database.comentarios_evaluacion.insertOne(comentarios.invalido()), 121);
    esperarError(() => database.resumenes_docentes.insertOne(resumenes.invalido()), 121);
    esperarError(() => database.periodos_evaluacion.insertOne(periodos.duplicado()), 11000);
    esperarError(() => database.evaluaciones_docentes.insertOne(evaluaciones.duplicado()), 11000);
    esperarError(() => database.resumenes_docentes.insertOne(resumenes.duplicado()), 11000);
  } finally {
    if (dbName.endsWith("_verify")) {
      database.dropDatabase();
    }
  }
})();
