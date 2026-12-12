(function () {
  "use strict";

  globalThis.crearIndices = function (database, nombre, indices) {
    const coleccion = database.getCollection(nombre);
    indices.forEach((indice) => {
      coleccion.createIndex(indice.claves, indice.opciones);
    });
  };
})();
