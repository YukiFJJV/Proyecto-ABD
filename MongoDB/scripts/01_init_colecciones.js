(function () {
  "use strict";

  const path = require("path");
  load(path.join(__dirname, "shared", "config.js"));
  load(path.join(__dirname, "shared", "colecciones.js"));
  load(path.join(__dirname, "shared", "indices.js"));
  const config = obtenerMongoConfig();
  const database = config.database;
  const t = config;
  const nombres = [
    "periodos_evaluacion",
    "instrumentos_evaluacion",
    "evaluaciones_docentes",
    "comentarios_evaluacion",
    "resumenes_docentes"
  ];
  nombres.forEach((nombre) => {
    const schema = require(path.join(__dirname, "features", nombre, "schema.js"))(t);
    const indices = require(path.join(__dirname, "features", nombre, "indices.js"));
    asegurarColeccion(database, nombre, schema);
    crearIndices(database, nombre, indices);
  });
})();