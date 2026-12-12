module.exports = (t) => ({
  invalidosPuntaje: () => [0.5, 5.5].map((valor) => {
    const documento = t.cargarDocumento("evaluaciones_docentes");
    delete documento._id;
    documento.puntaje_ponderado = valor;
    return documento;
  }),
  duplicado: () => {
    const documento = t.cargarDocumento("evaluaciones_docentes");
    documento._id = "3c8e2a19-7d4b-4f0e-8b1a-6c5d9e2f4a12";
    return documento;
  }
});
