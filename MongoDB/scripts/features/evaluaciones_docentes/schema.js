module.exports = (t) => ({
  bsonType: "object",
  required: [
    "_id", "id_periodo", "codigo_periodo", "id_instrumento",
    "version_instrumento", "referencias_matricula", "hash_participacion",
    "fecha_envio", "puntaje_ponderado", "puntaje_porcentual",
    "respuestas", "tiene_comentario"
  ],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: t.guidPattern },
    id_periodo: { bsonType: "string", pattern: t.guidPattern },
    codigo_periodo: {
      bsonType: "string", pattern: t.periodCodePattern, maxLength: 16
    },
    id_instrumento: { bsonType: "string", pattern: t.guidPattern },
    version_instrumento: { bsonType: "int", minimum: 1, maximum: 10000 },
    referencias_matricula: {
      bsonType: "object",
      required: [
        "id_centro_regional", "codigo_centro", "id_facultad",
        "codigo_clase", "id_seccion", "seccion", "id_docente"
      ],
      additionalProperties: false,
      properties: {
        id_centro_regional: { bsonType: "string", pattern: t.guidPattern },
        codigo_centro: {
          bsonType: "string", pattern: "^[A-Z0-9_]{2,20}$", maxLength: 20
        },
        id_facultad: { bsonType: "string", pattern: t.guidPattern },
        codigo_clase: {
          bsonType: "string", pattern: t.classCodePattern, maxLength: 16
        },
        id_seccion: { bsonType: "string", pattern: t.guidPattern },
        seccion: { bsonType: "string", pattern: "^[0-9]{4}$" },
        id_docente: { bsonType: "string", pattern: t.guidPattern }
      }
    },
    hash_participacion: {
      bsonType: "string", pattern: "^[a-f0-9]{64}$"
    },
    fecha_envio: { bsonType: "date" },
    puntaje_ponderado: { bsonType: "number", minimum: 1, maximum: 5 },
    puntaje_porcentual: { bsonType: "number", minimum: 0, maximum: 100 },
    respuestas: {
      bsonType: "array",
      minItems: 1,
      maxItems: 500,
      items: {
        bsonType: "object",
        required: ["codigo_pregunta", "codigo_dimension", "valor"],
        additionalProperties: false,
        properties: {
          codigo_pregunta: {
            bsonType: "string", pattern: "^P[0-9]{1,3}$", maxLength: 4
          },
          codigo_dimension: {
            bsonType: "string", pattern: "^DIM-[0-9]{2}$", maxLength: 8
          },
          valor: { bsonType: "number", minimum: 1, maximum: 5 }
        }
      }
    },
    tiene_comentario: { bsonType: "bool" }
  }
});
