module.exports = (t) => ({
  bsonType: "object",
  required: [
    "_id", "id_periodo", "codigo_periodo", "id_centro_regional",
    "id_facultad", "codigo_clase", "id_seccion", "id_docente",
    "texto", "estado_moderacion", "etiquetas", "fecha_registro"
  ],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: t.guidPattern },
    id_evaluacion: { bsonType: "string", pattern: t.guidPattern },
    id_periodo: { bsonType: "string", pattern: t.guidPattern },
    codigo_periodo: {
      bsonType: "string", pattern: t.periodCodePattern, maxLength: 16
    },
    id_centro_regional: { bsonType: "string", pattern: t.guidPattern },
    id_facultad: { bsonType: "string", pattern: t.guidPattern },
    codigo_clase: {
      bsonType: "string", pattern: t.classCodePattern, maxLength: 16
    },
    id_seccion: { bsonType: "string", pattern: t.guidPattern },
    id_docente: { bsonType: "string", pattern: t.guidPattern },
    texto: { bsonType: "string", minLength: 1, maxLength: 5000 },
    estado_moderacion: {
      bsonType: "string", enum: ["pendiente", "aprobado", "rechazado"]
    },
    etiquetas: {
      bsonType: "array",
      maxItems: 20,
      uniqueItems: true,
      items: {
        bsonType: "string", pattern: "^[a-z0-9_]{1,64}$", maxLength: 64
      }
    },
    fecha_registro: { bsonType: "date" }
  }
});
