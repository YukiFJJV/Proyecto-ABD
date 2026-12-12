(function () {
  "use strict";

  globalThis.obtenerMongoConfig = function (opciones) {
    const dbName = process.env.MONGO_DB;
    if (!dbName) {
      throw new Error("MONGO_DB es obligatorio");
    }
    if (opciones && opciones.requireVerify && !dbName.endsWith("_verify")) {
      throw new Error("MONGO_DB debe terminar en _verify");
    }

    return {
      dbName: dbName,
      database: db.getSiblingDB(dbName),
      guidPattern: "^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$",
      periodCodePattern: "^[0-9]{4}-[1-3]-PAC$",
      classCodePattern: "^[A-Z0-9]{1,4}-[A-Z0-9]{1,6}$"
    };
  };
})();
