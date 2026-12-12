// Carga las 4 colecciones de ./Colecciones en MongoDB (idempotente: borra y vuelve a cargar).
// Uso: docker compose exec mongo mongosh --quiet --file /MongoDB/cargar_mongo.js
(function () {
  "use strict";
  const fs = require("fs");
  const dbName = process.env.MONGO_DB || "evaluacion_docente";
  const database = db.getSiblingDB(dbName);
  const base = "/MongoDB/Colecciones/";
  const colecciones = [
    "evaluaciones",
    "valoraciones_docentes",
    "expedientes_academicos",
    "bitacora_calificaciones"
  ];
  // Los JSON usan {"$date": "..."} para las fechas: se convierten a Date.
  const reviver = (k, v) =>
    v !== null && typeof v === "object" && typeof v.$date === "string" ? new Date(v.$date) : v;

  colecciones.forEach((nombre) => {
    const dir = base + nombre + "/";
    const archivos = fs.readdirSync(dir + "data").filter((f) => f.endsWith(".json")).sort();
    const col = database.getCollection(nombre);
    col.drop();
    database.createCollection(nombre);
    let total = 0;
    archivos.forEach((f) => {
      const docs = JSON.parse(fs.readFileSync(dir + "data/" + f, "utf8"), reviver);
      for (let i = 0; i < docs.length; i += 5000) {
        col.insertMany(docs.slice(i, i + 5000), { ordered: false });
      }
      total += docs.length;
    });
    JSON.parse(fs.readFileSync(dir + "indexes.json", "utf8")).forEach((ix) =>
      col.createIndex(ix.key, ix.options)
    );
    const schema = JSON.parse(fs.readFileSync(dir + "schema.json", "utf8"));
    const r = database.runCommand({
      collMod: nombre,
      validator: schema,
      validationLevel: "strict",
      validationAction: "error"
    });
    if (r.ok !== 1) throw new Error("No se pudo aplicar el schema de " + nombre);
    print(dbName + "." + nombre + ": " + total + " documentos en " + archivos.length + " archivos");
  });
})();
