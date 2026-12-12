(function () {
  "use strict";

  globalThis.coleccionesVerify = [
    "periodos_evaluacion",
    "instrumentos_evaluacion",
    "evaluaciones_docentes",
    "comentarios_evaluacion",
    "resumenes_docentes"
  ];

  globalThis.esperarError = function (fn, codigo) {
    try {
      fn();
    } catch (error) {
      if (error.code === codigo) {
        return;
      }
      throw error;
    }
    throw new Error(`Se esperaba el error ${codigo}`);
  };

  globalThis.limpiarColeccionesVerify = function (database) {
    coleccionesVerify.forEach((nombre) => {
      database.getCollection(nombre).deleteMany({});
    });
  };

  globalThis.cargarDocumentoVerify = function (fs, nombre) {
    const ruta = `/MongoDB/Colecciones/${nombre}.json`;
    const texto = fs.readFileSync(ruta, "utf8");
    const documento = EJSON.parse(texto);
    convertirFechasVerify(documento);
    return documento;
  };

  function convertirFechasVerify(valor) {
    if (Array.isArray(valor)) {
      valor.forEach(convertirFechasVerify);
      return;
    }
    if (valor === null || typeof valor !== "object") {
      return;
    }

    const camposFecha = new Set([
      "apertura",
      "cierre",
      "publicacion_resultados",
      "fecha_envio",
      "fecha_registro",
      "fecha_consolidacion"
    ]);

    Object.keys(valor).forEach((clave) => {
      if (camposFecha.has(clave) && typeof valor[clave] === "string") {
        valor[clave] = new Date(valor[clave]);
      } else {
        convertirFechasVerify(valor[clave]);
      }
    });
  }
})();
