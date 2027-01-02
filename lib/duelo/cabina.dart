/// El sonido de un duelo: la pista en un instante exacto, la voz del otro pegada a
/// su compás y el micrófono crudo.
library;

import 'dart:typed_data';

import '../voz/pistas.dart';
import 'cabina_nula.dart' if (dart.library.js_interop) 'cabina_web.dart';

/// Recibe lo que oye el micrófono: el segundo en que empieza, las muestras y
/// cuántas hay por segundo.
typedef AlOir = void Function(double cuando, Float32List x, double hz);

abstract class Cabina {
  /// Null donde todavía no se puede: hoy, las apps de Android y iPhone.
  static Cabina? crear() => crearCabina();

  /// Enciende el sonido y el micrófono. Hay que llamarla al tocar algo. Lanza
  /// FallaDeVoz si no puede.
  Future<void> abrir();

  /// El reloj de todo el duelo, en segundos.
  double get ahora;

  /// Cuántas muestras por segundo pide [sonar].
  double get hz;

  /// Lo que demora en oírse lo que se programa.
  double get salida;

  /// Lo que demora en total desde que se programa un golpe hasta que llega al
  /// micrófono la voz de quien lo siguió. Es una estimación.
  double get vuelta;

  set alOir(AlOir? valor);

  /// Deja la [pista] lista para que parta sin demora.
  Future<void> cargar(Pista pista);

  /// Programa [pista], con su primer golpe en el segundo [cuando].
  void poner(Pista pista, double cuando);

  /// Programa [x] en el segundo [cuando]. Lo que ya pasó se pierde. [fuerza] es
  /// el volumen, de 0 a 1.
  void sonar(Float32List x, double cuando, {double fuerza = 1});

  /// Calla todo, sin cerrar el micrófono.
  void parar();
  Future<void> cerrar();
}
