import 'package:material_ui/material_ui.dart';

import 'cerebro/pares.dart';

/// Colores de la app: una tarima a oscuras y un [acento] que la ilumina. El
/// acento es el del rival en la batalla y uno propio en cada módulo.
class Colores extends ThemeExtension<Colores> {
  const Colores({required this.acento});

  final Color acento;

  /// Letra legible sobre el [acento].
  Color get sobreAcento => tintaSobre(acento);

  Color get fondo => const Color(0xFF0C0B0C);
  Color get tinta => const Color(0xFFF5F2EE);

  /// Rótulos y datos de menos peso.
  Color get apagada => const Color(0xFFB5AEA8);

  Color get tarjeta => const Color(0xFF171517);
  Color get borde => const Color(0xFF3B3739);

  /// Detrás de las palabras que arman un recurso literario. Oscuro, para que se
  /// sigan leyendo los colores de las rimas.
  Color get marca => const Color(0xFF4A4550);

  /// Avisos y cursor.
  Color get rima => const Color(0xFFF2B93B);

  /// El acento de cada módulo. El de la batalla es el del rival.
  static const etapas = Color(0xFFF0531C);
  static const entrena = Color(0xFFB9D531);
  static const aprende = Color(0xFF1A7F73);
  static const perfil = Color(0xFF3F68C9);
  static const cabina = Color(0xFFC42D6B);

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
    fontFamily: 'Barlow',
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
