/// El cerebro para la portada web, que está en React. herramientas/compilar_web.sh
/// lo pasa a JavaScript; queda en `globalThis.crearCerebro`.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'cerebro.dart';
import 'trozos.dart';

@JS()
external set crearCerebro(JSFunction funcion);

void main() {
  crearCerebro = _crear.toJS;
}

/// Recibe assets/lexico.json y devuelve una función que contesta un verso. La
/// función devuelve un JSON, o null si el texto no trae palabras.
JSFunction _crear(String lexico) {
  final cerebro = Cerebro(lexico);
  final historial = <Respuesta>[];

  String? contestar(String texto) {
    if (cerebro.leer(texto) == null) return null;
    final c = cerebro.contestar([texto], historial);
    final respuesta = c.versos.first;
    if (c.crisis) return jsonEncode({'aviso': respuesta.texto});
    historial.add(respuesta);
    return jsonEncode({
      'tuyo': trozos(texto, c.colores.first),
      'suyo': trozos(respuesta.texto, c.colores.last),
    });
  }

  return contestar.toJS;
}
