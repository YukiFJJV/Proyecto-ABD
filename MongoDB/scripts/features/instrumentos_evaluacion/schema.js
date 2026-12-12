module.exports = (t) => ({
  bsonType: "object",
  required: [
    "_id", "codigo_instrumento", "nombre", "version", "activo",
    "escala", "dimensiones"
  ],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: t.guidPattern },
    codigo_instrumento: {
      bsonType: "string", pattern: "^[A-Z0-9-]{1,40}$", maxLength: 40
    },
    nombre: { bsonType: "string", minLength: 1, maxLength: 200 },
    version: { bsonType: "int", minimum: 1, maximum: 10000 },
    activo: { bsonType: "bool" },
    escala: {
      bsonType: "object",
      required: ["min", "max", "etiquetas"],
      additionalProperties: false,
      properties: {
        min: { bsonType: "int", minimum: 1, maximum: 5 },
        max: { bsonType: "int", minimum: 1, maximum: 5 },
        etiquetas: {
          bsonType: "object",
          required: ["1", "2", "3", "4", "5"],
          additionalProperties: false,
          properties: {
            "1": { bsonType: "string", minLength: 1, maxLength: 160 },
            "2": { bsonType: "string", minLength: 1, maxLength: 160 },
            "3": { bsonType: "string", minLength: 1, maxLength: 160 },
            "4": { bsonType: "string", minLength: 1, maxLength: 160 },
            "5": { bsonType: "string", minLength: 1, maxLength: 160 }
          }
        }
      }
    },
    dimensiones: {
      bsonType: "array",
      minItems: 1,
      maxItems: 50,
      items: {
        bsonType: "object",
        required: ["codigo_dimension", "nombre", "peso_dimension", "preguntas"],
        additionalProperties: false,
        properties: {
          codigo_dimension: {
            bsonType: "string", pattern: "^DIM-[0-9]{2}$", maxLength: 8
          },
          nombre: { bsonType: "string", minLength: 1, maxLength: 100 },
          peso_dimension: {
            bsonType: "number", minimum: 0, maximum: 1
          },
          preguntas: {
            bsonType: "array",
            minItems: 1,
            maxItems: 100,
            items: {
              bsonType: "object",
              required: ["codigo", "enunciado", "tipo", "obligatoria"],
              additionalProperties: false,
              properties: {
                codigo: {
                  bsonType: "string", pattern: "^P[0-9]{1,3}$", maxLength: 4
                },
                enunciado: { bsonType: "string", minLength: 1, maxLength: 1024 },
                tipo: { bsonType: "string", enum: ["escala_likert"] },
                obligatoria: { bsonType: "bool" }
              }
            }
          }
        }
      }
    }
  }
});
