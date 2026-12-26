import 'package:material_ui/material_ui.dart';

import 'cerebro/pares.dart';

/// Colores de la app: un escenario oscuro y un [acento] que lo ilumina. El
/// acento es el del rival en la batalla y uno propio en cada módulo.
class Colores extends ThemeExtension<Colores> {
  const Colores({required this.acento});

  final Color acento;

  /// Letra legible sobre el [acento].
  Color get sobreAcento => tintaSobre(acento);

  Color get fondo => const Color(0xFF0E0D12);
  Color get tinta => const Color(0xFFFFFFFF);

  /// Respuesta del bot y campo de texto.
  Color get tarjeta => const Color(0xFF1C1B24);
  Color get borde => const Color(0xFF3A3846);

  /// Avisos y cursor.
  Color get rima => const Color(0xFFFFCB14);

  /// Línea del usuario.
  Color get verso => const Color(0xFF262430);
  Color get versoTexto => const Color(0xFFFFFFFF);

  /// El acento de cada módulo. El de la batalla es el del rival.
  static const etapas = Color(0xFFFF7A3D);
  static const aprende = Color(0xFF2CD3A7);
  static const perfil = Color(0xFFFF6FA3);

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

  static const tintaOscura = Color(0xFF17150F);

  /// Negro o blanco, el que más contraste con [color].
  static Color tintaSobre(Color color) =>
      color.computeLuminance() > 0.179 ? tintaOscura : const Color(0xFFFFFFFF);

  static Colores de(BuildContext context) =>
      Theme.of(context).extension<Colores>()!;

  @override
  Colores copyWith({Color? acento}) => Colores(acento: acento ?? this.acento);

  @override
  Colores lerp(Colores? otro, double t) =>
      Colores(acento: Color.lerp(acento, otro?.acento, t)!);
}

ThemeData crearTema(Color acento) {
  final c = Colores(acento: acento);
  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Rubik',
    scaffoldBackgroundColor: c.fondo,
    colorScheme: ColorScheme.fromSeed(
      seedColor: acento,
      brightness: Brightness.dark,
      primary: c.tinta,
      onPrimary: c.fondo,
      surface: c.fondo,
      onSurface: c.tinta,
    ),
    extensions: [c],
  );
}

/// Tiñe lo que contiene con [color], pasando de un acento a otro sin saltos.
class ConAcento extends StatelessWidget {
  const ConAcento(this.color, {super.key, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedTheme(
    data: crearTema(color),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 350),
    child: child,
  );
}
