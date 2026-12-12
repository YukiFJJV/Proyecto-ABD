module.exports = [
  {
    claves: { id_periodo: 1, id_docente: 1, fecha_registro: -1 },
    opciones: {
      name: "ix_comentarios_q4_docente_aprobado_fecha",
      partialFilterExpression: { estado_moderacion: "aprobado" }
    }
  },
  {
    claves: { id_periodo: 1, id_seccion: 1, fecha_registro: -1 },
    opciones: {
      name: "ix_comentarios_q4_seccion_aprobado_fecha",
      partialFilterExpression: { estado_moderacion: "aprobado" }
    }
  },
  {
    claves: { id_periodo: 1, id_docente: 1, etiquetas: 1, fecha_registro: -1 },
    opciones: {
      name: "ix_comentarios_q4_docente_etiqueta_fecha",
      partialFilterExpression: { estado_moderacion: "aprobado" }
    }
  },
  {
    claves: { id_periodo: 1, id_seccion: 1, etiquetas: 1, fecha_registro: -1 },
    opciones: {
      name: "ix_comentarios_q4_seccion_etiqueta_fecha",
      partialFilterExpression: { estado_moderacion: "aprobado" }
    }
  }
];
