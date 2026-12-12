module.exports = (t) => ({
  invalido: () => {
    const documento = t.cargarDocumento("comentarios_evaluacion");
    delete documento._id;
    documento.estado_moderacion = "spam";
    return documento;
  }
});
