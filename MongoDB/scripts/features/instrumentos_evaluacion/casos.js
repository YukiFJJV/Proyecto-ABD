module.exports = (t) => ({
  invalido: () => {
    const documento = t.cargarDocumento("instrumentos_evaluacion");
    delete documento._id;
    documento.dimensiones = "DIM-01";
    return documento;
  }
});
