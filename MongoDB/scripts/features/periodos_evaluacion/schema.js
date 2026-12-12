module.exports = (t) => ({
  bsonType: "object",
  required: [
    "_id", "codigo_periodo", "anio", "pac", "nombre", "estado",
    "fechas", "reglas", "instrumentos_por_modalidad"
  ],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: t.guidPattern },
    codigo_periodo: {
      bsonType: "string", pattern: t.periodCodePattern, maxLength: 16
    },
    anio: { bsonType: "int", minimum: 2000, maximum: 2100 },
    pac: { bsonType: "int", minimum: 1, maximum: 3 },
    nombre: { bsonType: "string", minLength: 1, maxLength: 120 },
    estado: {
      bsonType: "string",
      enum: ["borrador", "programado", "abierto", "cerrado", "publicado", "cancelado"]
    },
    fechas: {
      bsonType: "object",
      required: ["apertura", "cierre", "publicacion_resultados"],
      additionalProperties: false,
      properties: {
        apertura: { bsonType: "date" },
        cierre: { bsonType: "date" },
        publicacion_resultados: { bsonType: "date" }
      }
    },
    reglas: {
      bsonType: "object",
      required: [
        "es_obligatoria_para_ver_nota", "porcentaje_minimo_participacion",
        "minimo_respuestas_para_publicar", "escala_minima", "escala_maxima"
      ],
      additionalProperties: false,
      properties: {
        es_obligatoria_para_ver_nota: { bsonType: "bool" },
        porcentaje_minimo_participacion: {
          bsonType: "number", minimum: 0, maximum: 100
        },
        minimo_respuestas_para_publicar: {
          bsonType: "int", minimum: 1, maximum: 1000000
        },
        escala_minima: { bsonType: "int", minimum: 1, maximum: 5 },
        escala_maxima: { bsonType: "int", minimum: 1, maximum: 5 }
      }
    },
    instrumentos_por_modalidad: {
      bsonType: "array",
      minItems: 1,
      maxItems: 2,
      items: {
        bsonType: "object",
        required: ["modalidad", "id_instrumento"],
        additionalProperties: false,
        properties: {
          modalidad: {
            bsonType: "string", enum: ["presencial", "virtual"]
          },
          id_instrumento: { bsonType: "string", pattern: t.guidPattern }
        }
      }
    }
  }
});
