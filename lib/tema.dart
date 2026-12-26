import 'package:material_ui/material_ui.dart';

import 'cerebro/pares.dart';

/// Colores de la app: amarillo de parlante portátil de día y azul
/// cobalto, el de los ojos del bot, de noche.
class Colores extends ThemeExtension<Colores> {
  const Colores({
    required this.fondo,
    required this.tinta,
    required this.tarjeta,
    required this.rima,
    required this.verso,
    required this.versoTexto,
  });

  final Color fondo;
  final Color tinta;

  /// Respuesta del bot y campo de texto.
  final Color tarjeta;
  final Color rima;

  /// Línea del usuario.
  final Color verso;
  final Color versoTexto;

  static const dia = Colores(
    fondo: Color(0xFFFFCB14),
    tinta: Color(0xFF17150F),
    tarjeta: Color(0xFFFFFFFF),
    rima: Color(0xFFD42513),
    verso: Color(0xFF17150F),
    versoTexto: Color(0xFFFFFFFF),
  );
  static const noche = Colores(
    fondo: Color(0xFF14297F),
    tinta: Color(0xFFFFFFFF),
    tarjeta: Color(0xFF2341B0),
    rima: Color(0xFFFFCB14),
    verso: Color(0xFFFFCB14),
    versoTexto: Color(0xFF17150F),
  );

  /// La letra de las sílabas que riman, según su sonido. Son los mismos en toda
  /// la app y van siempre sobre fondo oscuro.
  static const timbres = {
    Timbre.a: Color(0xFF7BDB5C), // verde
    Timbre.e: Color(0xFF35D6D0), // turquesa
    Timbre.i: Color(0xFFFFEB3B), // amarillo
    Timbre.o: Color(0xFFFF6257), // rojo
    Timbre.u: Color(0xFFFF5CF4), // fucsia
    Timbre.ue: Color(0xFFA98BFF), // morado
    Timbre.ie: Color(0xFFFFAB4A), // naranja
  };

  static Colores de(BuildContext context) =>
      Theme.of(context).extension<Colores>()!;

  @override
  Colores copyWith() => this;

  @override
  Colores lerp(Colores? otro, double t) => t < 0.5 ? this : otro ?? this;
}

ThemeData crearTema(Brightness brillo) {
  final c = brillo == Brightness.light ? Colores.dia : Colores.noche;
  return ThemeData(
    brightness: brillo,
    fontFamily: 'Rubik',
    scaffoldBackgroundColor: c.fondo,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2560D8),
      brightness: brillo,
      primary: c.tinta,
      onPrimary: c.fondo,
      surface: c.fondo,
      onSurface: c.tinta,
    ),
    extensions: [c],
  );
}
