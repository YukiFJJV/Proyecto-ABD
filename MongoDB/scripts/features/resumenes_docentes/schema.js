module.exports = (t) => ({
  bsonType: "object",
  required: [
    "_id", "id_periodo", "codigo_periodo", "id_docente",
    "id_centro_regional", "id_facultad", "codigo_clase", "id_seccion",
    "seccion", "participacion", "resultados", "fecha_consolidacion"
  ],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: t.guidPattern },
    id_periodo: { bsonType: "string", pattern: t.guidPattern },
    codigo_periodo: {
      bsonType: "string", pattern: t.periodCodePattern, maxLength: 16
    },
    id_docente: { bsonType: "string", pattern: t.guidPattern },
    id_centro_regional: { bsonType: "string", pattern: t.guidPattern },
    id_facultad: { bsonType: "string", pattern: t.guidPattern },
    codigo_clase: {
      bsonType: "string", pattern: t.classCodePattern, maxLength: 16
    },
    id_seccion: { bsonType: "string", pattern: t.guidPattern },
    seccion: { bsonType: "string", pattern: "^[0-9]{4}$" },
    participacion: {
      bsonType: "object",
      required: [
        "estudiantes_matriculados", "evaluaciones_recibidas",
        "porcentaje_participacion", "cumple_minimo_publicacion"
      ],
      additionalProperties: false,
      properties: {
        estudiantes_matriculados: { bsonType: "int", minimum: 0 },
        evaluaciones_recibidas: { bsonType: "int", minimum: 0 },
        porcentaje_participacion: {
          bsonType: ["number", "null"], minimum: 0, maximum: 100
        },
        cumple_minimo_publicacion: { bsonType: "bool" }
      }
    },
    resultados: {
      bsonType: "object",
      required: ["promedio_general", "porcentaje_general", "por_dimension"],
      additionalProperties: false,
      properties: {
        promedio_general: { bsonType: "number", minimum: 1, maximum: 5 },
        porcentaje_general: { bsonType: "number", minimum: 0, maximum: 100 },
        por_dimension: {
          bsonType: "array",
          maxItems: 50,
          items: {
            bsonType: "object",
            required: ["codigo_dimension", "nombre", "promedio"],
            additionalProperties: false,
            properties: {
              codigo_dimension: {
                bsonType: "string", pattern: "^DIM-[0-9]{2}$", maxLength: 8
              },
              nombre: { bsonType: "string", minLength: 1, maxLength: 100 },
              promedio: { bsonType: "number", minimum: 1, maximum: 5 }
            }
          }
        }
      }
    },
    fecha_consolidacion: { bsonType: "date" }
  }
});
