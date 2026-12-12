(function () {
  "use strict";

  globalThis.asegurarColeccion = function (database, nombre, schema) {
    const opciones = {
      validator: { $jsonSchema: schema },
      validationLevel: "strict",
      validationAction: "error"
    };

    if (database.getCollectionNames().includes(nombre)) {
      const resultado = database.runCommand({
        collMod: nombre,
        ...opciones
      });
      if (resultado.ok !== 1) {
        throw new Error(`No se pudo configurar la colección ${nombre}`);
      }
      return;
    }

    database.createCollection(nombre, opciones);
  };
})();
