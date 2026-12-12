module.exports = (t) => ({
  invalido: () => {
    const documento = t.cargarDocumento("resumenes_docentes");
    delete documento._id;
    documento.participacion.porcentaje_participacion = "80";
    return documento;
  },
  duplicado: () => {
    const documento = t.cargarDocumento("resumenes_docentes");
    documento._id = "5e7b3d1a-9f2c-4a6e-b8d0-1c3e5f7a9b23";
    return documento;
  }
});
