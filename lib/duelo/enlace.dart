/// Por dónde se hablan los dos teléfonos de un duelo.
library;

import 'enlace_local_nulo.dart'
    if (dart.library.js_interop) 'enlace_local_web.dart';

/// Una sala abierta. Solo lleva mensajes cortos en JSON, así sirve cualquier
/// canal de tiempo real.
abstract class Enlace {
  /// Lo que mandan los demás. No trae lo propio.
  Stream<Map<String, Object?>> get mensajes;
  void enviar(Map<String, Object?> mensaje);
  Future<void> cerrar();
}

/// Abre la sala de un código.
typedef AbrirEnlace = Future<Enlace> Function(String codigo);

/// Para probar en un computador, sin servidor: une dos pestañas del mismo
/// navegador y demora los mensajes como lo haría una conexión real. Se enciende al
/// compilar con --dart-define=DUELO_LOCAL=true.
const _local = bool.fromEnvironment('DUELO_LOCAL');

/// Cómo se abren las salas, o null si todavía no hay con qué.
AbrirEnlace? get abrirEnlace => _local ? abrirEnlaceLocal : null;
