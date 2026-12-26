/// El sonido de la batalla: la base, la voz del bot y el oído que entiende al
/// usuario. La web usa el navegador directamente y los teléfonos, plugins.
library;

import 'voz_nativa.dart' if (dart.library.js_interop) 'voz_web.dart';

/// Por qué no se pudo escuchar al usuario.
enum Falla {
  permiso(
    'No tengo permiso para usar el micrófono. Actívalo y vuelve a tocar.',
  ),
  microfono('No encuentro un micrófono en este dispositivo.'),
  servicio(
    'El reconocimiento de voz no responde. Revisa tu conexión o escribe '
    'tu verso.',
  );

  const Falla(this.mensaje);

  final String mensaje;
}

class FallaDeVoz implements Exception {
  const FallaDeVoz(this.falla);

  final Falla falla;
}

/// Cuánto suena la base según quién tenga la palabra.
enum Volumen {
  libre(0.6),
  bot(0.35),

  /// Casi nada, para que el micrófono oiga la voz y no la base.
  usuario(0.1);

  const Volumen(this.nivel);

  final double nivel;
}

abstract class Voz {
  factory Voz() => crearVoz();

  /// Falso si el navegador no trae reconocimiento de voz.
  bool get puedeEscuchar;

  /// Pone la base a sonar en bucle. En la web hay que llamarla al tocar algo,
  /// porque el navegador no deja sonar nada antes.
  Future<void> sonarBase();
  void pararBase();
  void volumenBase(Volumen volumen);

  /// Cuánto lleva sonando la base, o null si está callada.
  Duration? get avanceBase;

  /// Dice el texto y termina cuando se calla. Si no hay voz, termina igual.
  Future<void> decir(String texto, {bool rapeando = true});

  /// Escucha un verso, hasta la primera pausa larga. Devuelve null si no oyó
  /// nada y lanza [FallaDeVoz] si no pudo escuchar.
  Future<String?> escuchar(void Function(String parcial) alOir);

  /// Da el verso por terminado sin esperar la pausa.
  void cerrarVerso();

  /// Corta la voz del bot y deja de escuchar. La base sigue.
  void callar();
}

/// Dos tiempos de la base, que va a 90 BPM (ver herramientas/crear_base.py).
const _medioCompas = Duration(microseconds: 1333333);

/// Espera al próximo golpe fuerte de la base, para que el bot entre a tiempo.
Future<void> alGolpe(Voz voz) async {
  final avance = voz.avanceBase;
  if (avance == null) return;
  final pasado = avance.inMicroseconds % _medioCompas.inMicroseconds;
  await Future<void>.delayed(_medioCompas - Duration(microseconds: pasado));
}

/// Tope para una frase, por si el motor de voz nunca avisa que terminó.
Duration topeAlDecir(String texto) =>
    Duration(milliseconds: 4000 + 130 * texto.length);

/// Si nadie habla en este tiempo, se deja de escuchar.
const esperaSinVoz = Duration(seconds: 12);

/// El silencio que cierra un verso.
const pausaDeCierre = Duration(milliseconds: 1800);

/// Los acentos preferidos para el bot, del más cercano al más lejano.
const _acentos = ['es-419', 'es-us', 'es-mx', 'es-cl', 'es-co', 'es-ar', 'es'];

/// Elige la voz en español más latinoamericana, según el idioma de cada una.
T? elegirVoz<T>(Iterable<T> voces, String Function(T) idioma) {
  for (final acento in _acentos) {
    for (final v in voces) {
      final suyo = idioma(v).toLowerCase().replaceAll('_', '-');
      if (suyo.startsWith(acento)) return v;
    }
  }
  return null;
}
