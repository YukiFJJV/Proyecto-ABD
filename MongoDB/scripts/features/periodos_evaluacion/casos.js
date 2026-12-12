module.exports = (t) => ({
  invalido: () => {
    const documento = t.cargarDocumento("periodos_evaluacion");
    delete documento._id;
    delete documento.nombre;
    return documento;
  },
  duplicado: () => {
    const documento = t.cargarDocumento("periodos_evaluacion");
    documento._id = "7f3c9a2e-4b1d-4e8a-9c2f-1a6b8d3e5f02";
    return documento;
  }
});
