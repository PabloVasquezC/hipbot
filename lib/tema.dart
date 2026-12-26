import 'package:material_ui/material_ui.dart';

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

  /// Fondos para las sílabas que riman, siempre con letra [tintaPar]. Son los
  /// mismos en todas partes para que cada par se reconozca de una línea a otra.
  static const pares = [
    Color(0xFF7CCBFF), // celeste
    Color(0xFFFFA35C), // naranja
    Color(0xFF8DE58B), // verde
    Color(0xFFCBA8FF), // lila
    Color(0xFFFF9DBB), // rosa
    Color(0xFF5FE0D0), // turquesa
  ];
  static const tintaPar = Color(0xFF17150F);

  /// Negro o blanco, el que más contraste con [color].
  static Color tintaSobre(Color color) =>
      color.computeLuminance() > 0.179 ? tintaPar : const Color(0xFFFFFFFF);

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
