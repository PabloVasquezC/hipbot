/// El sonido de la batalla: la pista, la voz del rival y el oído que entiende al
/// usuario. La web usa el navegador directamente y los teléfonos, plugins.
library;

import 'pistas.dart';
import 'rivales.dart';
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

abstract class Voz {
  factory Voz() => crearVoz();

  /// Falso si el navegador no trae reconocimiento de voz.
  bool get puedeEscuchar;

  /// Pone [pista] a sonar en bucle, siempre al mismo volumen. En la web hay que
  /// llamarla al tocar algo, porque el navegador no deja sonar nada antes.
  Future<void> sonarPista(Pista pista);
  void pararPista();

  /// Pide permiso para el micrófono, si falta. Lanza [FallaDeVoz] si no se
  /// puede. En la web hay que llamarla al tocar algo.
  Future<void> prepararOido();

  /// [rival] cuenta «tres, dos, uno, ¡tiempo!», una palabra por golpe y a tiempo
  /// con la pista. Termina en el primer golpe, cuando la cuenta empieza, y
  /// sigue sonando durante el compás.
  Future<void> contar(Rival rival, Pista pista);

  /// [rival] rapea un verso por compás, a tiempo con la pista si está sonando,
  /// y termina al cerrar el último. [alEmpezar] avisa que ya entró.
  Future<void> rapear(
    List<String> versos,
    Rival rival,
    Pista pista, {
    void Function()? alEmpezar,
  });

  /// Dice [texto] con la voz del dispositivo, sin ritmo. Termina cuando se
  /// calla, y si no hay voz termina igual.
  Future<void> decir(String texto);

  /// Escucha un turno. Con [durante] lo corta el reloj, haya o no silencio; sin
  /// él, la primera pausa larga. Lo que se dijo entre pausas cortas va en
  /// renglones aparte. Devuelve null si no oyó nada y lanza [FallaDeVoz] si no
  /// pudo escuchar.
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    Duration? durante,
  });

  /// Da el turno por terminado sin esperar la pausa.
  void cerrarVerso();

  /// Corta al rival y deja de escuchar. La pista sigue.
  void callar();
}

/// Tope para una frase, por si el motor de voz nunca avisa que terminó.
Duration topeAlDecir(String texto) =>
    Duration(milliseconds: 4000 + 130 * texto.length);

/// Si nadie habla en este tiempo, se deja de escuchar.
const esperaSinVoz = Duration(seconds: 12);

/// El silencio que cierra un turno sin reloj.
const pausaDeCierre = Duration(milliseconds: 1800);

/// Al cerrar el turno, cuánto se espera a que el reconocimiento entregue las
/// últimas palabras: siempre va un poco atrás de la voz.
const esperaFinal = Duration(milliseconds: 1200);

/// El final de la cuenta, si el micrófono alcanzó a oírla por el parlante.
final _restoDeCuenta = RegExp(
  r'^(?:(?:3|tres|2|dos|1|uno)\W+|321\W*)*tiempo\b\W*',
  caseSensitive: false,
);

/// Lo que dijo el usuario, sin el «¡tiempo!» que le dio la entrada.
String sinCuenta(String oido) => oido.replaceFirst(_restoDeCuenta, '');

/// Une en renglones lo que el micrófono entregó por partes. Chrome en Android
/// repite en cada parte lo anterior: ahí queda solo la última versión.
String unirPartes(Iterable<String> partes) {
  final salida = <String>[];
  for (final parte in partes) {
    final texto = parte.trim();
    if (texto.isEmpty) continue;
    if (salida.isNotEmpty &&
        '$texto '.toLowerCase().startsWith('${salida.last} '.toLowerCase())) {
      salida.removeLast();
    }
    salida.add(texto);
  }
  return salida.join('\n');
}

/// Los acentos preferidos para la voz del dispositivo, del más cercano al más lejano.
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
