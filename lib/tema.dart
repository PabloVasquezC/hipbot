import 'package:material_ui/material_ui.dart';

/// Colores de la app: amarillo de parlante portátil, tinta y rojo de grabar.
class Colores extends ThemeExtension<Colores> {
  const Colores({
    required this.fondo,
    required this.tinta,
    required this.tarjeta,
    required this.rima,
    required this.verso,
    required this.versoTexto,
    required this.versoRima,
  });

  final Color fondo;
  final Color tinta;

  /// Respuesta del bot y campo de texto.
  final Color tarjeta;
  final Color rima;

  /// Línea del usuario.
  final Color verso;
  final Color versoTexto;
  final Color versoRima;

  static const dia = Colores(
    fondo: Color(0xFFFFCB14),
    tinta: Color(0xFF17150F),
    tarjeta: Color(0xFFFFFFFF),
    rima: Color(0xFFD42513),
    verso: Color(0xFF17150F),
    versoTexto: Color(0xFFFFFFFF),
    versoRima: Color(0xFFFFCB14),
  );
  static const noche = Colores(
    fondo: Color(0xFF2B2205),
    tinta: Color(0xFFFFF3C9),
    tarjeta: Color(0xFF43370F),
    rima: Color(0xFFFF9080),
    verso: Color(0xFFFFCB14),
    versoTexto: Color(0xFF17150F),
    versoRima: Color(0xFFB01A0B),
  );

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
      seedColor: const Color(0xFFFFCB14),
      brightness: brillo,
      primary: c.tinta,
      onPrimary: c.fondo,
      surface: c.fondo,
      onSurface: c.tinta,
    ),
    extensions: [c],
  );
}
