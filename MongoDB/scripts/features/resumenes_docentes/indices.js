module.exports = [
  {
    claves: { id_periodo: 1, id_docente: 1, id_seccion: 1 },
    opciones: {
      name: "uq_resumen_periodo_docente_seccion",
      unique: true
    }
  },
  {
    claves: { id_periodo: 1, id_docente: 1, codigo_clase: 1, seccion: 1 },
    opciones: {
      name: "ix_resumen_q3_docente_clase_seccion"
    }
  }
];
