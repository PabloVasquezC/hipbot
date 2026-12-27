import 'dart:math';
import 'dart:ui';

import '../voz/rivales.dart';

/// Cómo está el rapero en un cuadro.
class Pose {
  const Pose({
    this.cabeceo = 0,
    this.brazo = 0,
    this.boca = 0,
    this.parpadea = false,
  });

  /// Cuánto baja la cabeza, de 0 a 1.
  final double cabeceo;

  /// De 0, con el micrófono abajo, a 1, con el micrófono en la boca.
  final double brazo;

  /// Cuánto abre la boca. En 0 sonríe de lado.
  final double boca;
  final bool parpadea;
}

/// Dibuja al rival de la cintura para arriba en un lienzo de 300 de ancho. La
/// cabeza va centrada en x = 150 y el cuerpo sigue más abajo de y = 290.
void dibujarRapero(Canvas canvas, Rival rival, Pose pose) {
  final d = switch (rival) {
    Rival.hipbot => _Hipbot(canvas, pose),
    Rival.dora => _Dora(canvas, pose),
    Rival.bruno => _Bruno(canvas, pose),
    Rival.alex => _Alex(canvas, pose),
    Rival.chispa => _Chispa(canvas, pose),
  };
  d.dibujar();
}

const _negro = Color(0xFF17161D);
const _blanco = Color(0xFFFFFFFF);
const _oro = Color(0xFFFFC21A);
const _oroOscuro = Color(0xFFC98A00);
const _metal = Color(0xFFD5DADF);
const _metalOscuro = Color(0xFF969DA8);

/// Lo que comparten todos: el orden de las capas, la cara y el micrófono.
abstract class _Dibujo {
  _Dibujo(this.canvas, this.pose);

  final Canvas canvas;
  final Pose pose;

  Color get piel;
  Color get sombra;
  Color get ropa;
  Color get ropaOscura;

  /// Mitad del ancho de la cara y de la mandíbula.
  double get ancho => 49;
  double get quijada => 27;

  void pelo() {}
  void torso();
  void cabeza();

  void dibujar() {
    _conCabeza(pelo);
    torso();
    _conCabeza(cabeza);
    _brazo();
  }

  void _conCabeza(void Function() dibujo) {
    canvas
      ..save()
      ..translate(150, 200 + 6 * pose.cabeceo)
      ..rotate(0.035 * pose.cabeceo)
      ..translate(-150, -200);
    dibujo();
    canvas.restore();
  }

  Paint p(Color c) => Paint()..color = c;

  Paint linea(Color c, double grosor) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = grosor
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  RRect caja(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  void circulo(double x, double y, double r, Color c) =>
      canvas.drawCircle(Offset(x, y), r, p(c));

  void poligono(List<Offset> puntos, Color c) =>
      canvas.drawPath(Path()..addPolygon(puntos, true), p(c));

  /// Dibuja lo mismo de los dos lados de la cara.
  void espejo(void Function() dibujo) {
    dibujo();
    canvas
      ..save()
      ..translate(300, 0)
      ..scale(-1, 1);
    dibujo();
    canvas.restore();
  }

  /// Hombros y pecho. [caida] baja los hombros y [nuca] es la mitad del cuello
  /// de la ropa.
  Path cuerpo({double hombros = 98, double caida = 0, double nuca = 30}) =>
      Path()
        ..moveTo(150 - nuca, 198)
        ..cubicTo(
          150 - 50,
          212 + caida,
          150 - hombros,
          208 + caida,
          150 - hombros - 8,
          262 + caida,
        )
        ..lineTo(150 - hombros - 16, 400)
        ..lineTo(150 + hombros + 16, 400)
        ..lineTo(150 + hombros + 8, 262 + caida)
        ..cubicTo(
          150 + hombros,
          208 + caida,
          150 + 50,
          212 + caida,
          150 + nuca,
          198,
        )
        ..close();

  void cuello(double mitad) {
    canvas.drawPath(
      Path()
        ..moveTo(150 - mitad, 150)
        ..lineTo(150 - mitad, 204)
        ..quadraticBezierTo(150, 236, 150 + mitad, 204)
        ..lineTo(150 + mitad, 150)
        ..close(),
      p(sombra),
    );
  }

  Path get contorno => Path()
    ..moveTo(150 - ancho, 102)
    ..cubicTo(150 - ancho, 48, 150 + ancho, 48, 150 + ancho, 102)
    ..lineTo(150 + ancho - 1, 132)
    ..cubicTo(150 + ancho - 4, 158, 150 + quijada, 184, 150, 184)
    ..cubicTo(150 - quijada, 184, 150 - ancho + 4, 158, 150 - ancho + 1, 132)
    ..close();

  /// Orejas y cara, con la luz de la izquierda.
  void cara() {
    espejo(() {
      canvas
        ..drawOval(Rect.fromLTWH(150 - ancho - 11, 114, 22, 30), p(piel))
        ..drawOval(Rect.fromLTWH(150 - ancho - 6, 120, 11, 18), p(sombra));
    });
    canvas
      ..drawPath(contorno, p(piel))
      ..save()
      ..clipPath(contorno)
      ..drawPath(
        Path()
          ..moveTo(150 + ancho + 4, 80)
          ..lineTo(150 + ancho - 13, 96)
          ..quadraticBezierTo(150 + ancho - 8, 150, 150 + 4, 178)
          ..lineTo(150, 190)
          ..lineTo(150 + ancho + 4, 190)
          ..close(),
        p(sombra),
      )
      ..restore();
  }

  void nariz({double mitad = 9}) => canvas.drawPath(
    Path()
      ..moveTo(150 - 2, 128)
      ..lineTo(150 - mitad, 143)
      ..quadraticBezierTo(150 - 2, 149, 150 + mitad - 3, 145),
    linea(sombra, 4.5),
  );

  /// Los dos ojos. [parpado] dice cuánto los tapa, de 0 a 1.
  void ojos(Color iris, {double parpado = 0.35, bool delineado = false}) =>
      espejo(() {
        const c = Offset(128, 122);
        final borde = Path()
          ..moveTo(c.dx - 14, c.dy - 3)
          ..quadraticBezierTo(c.dx - 1, c.dy - 16, c.dx + 12, c.dy + 3)
          ..quadraticBezierTo(c.dx - 2, c.dy + 13, c.dx - 14, c.dy - 3)
          ..close();
        if (pose.parpadea) {
          canvas.drawPath(
            Path()
              ..moveTo(c.dx - 14, c.dy)
              ..quadraticBezierTo(c.dx - 1, c.dy + 9, c.dx + 12, c.dy + 3),
            linea(_negro, 4),
          );
          return;
        }
        final y = c.dy - 11 + 15 * parpado;
        canvas
          ..save()
          ..clipPath(borde)
          ..drawPath(borde, p(_blanco))
          ..drawCircle(c + const Offset(1, 0), 7.5, p(iris))
          ..drawCircle(c + const Offset(1, 0), 4, p(_negro))
          ..drawCircle(c + const Offset(-1.5, -2), 1.8, p(_blanco))
          ..drawPath(
            Path()
              ..moveTo(c.dx - 18, c.dy - 20)
              ..lineTo(c.dx + 18, c.dy - 20)
              ..lineTo(c.dx + 18, y + 3)
              ..lineTo(c.dx - 18, y - 2)
              ..close(),
            p(sombra),
          )
          ..drawLine(
            Offset(c.dx - 18, y - 2),
            Offset(c.dx + 18, y + 3),
            linea(_negro, 3.5),
          )
          ..restore()
          ..drawPath(
            Path()
              ..moveTo(
                c.dx - (delineado ? 21 : 14),
                c.dy - (delineado ? 10 : 3),
              )
              ..lineTo(c.dx - 14, c.dy - 3)
              ..quadraticBezierTo(c.dx - 1, c.dy - 16, c.dx + 12, c.dy + 3),
            linea(_negro, delineado ? 4.5 : 3),
          );
      });

  void cejas(Color c, {double grosor = 7, double enojo = 5}) => espejo(
    () => canvas.drawPath(
      Path()
        ..moveTo(110, 107)
        ..quadraticBezierTo(122, 97 - enojo / 2, 141, 104 + enojo),
      linea(c, grosor),
    ),
  );

  void boca({Color labios = const Color(0xFF7A2E2E), double grosor = 4.5}) {
    if (pose.boca == 0) {
      canvas.drawPath(
        Path()
          ..moveTo(135, 161)
          ..quadraticBezierTo(152, 168, 167, 155),
        linea(labios, grosor),
      );
      return;
    }
    final alto = 6 + 16 * pose.boca;
    final forma = RRect.fromRectAndCorners(
      Rect.fromLTWH(134, 154, 32, alto),
      topLeft: const Radius.circular(7),
      topRight: const Radius.circular(7),
      bottomLeft: const Radius.circular(15),
      bottomRight: const Radius.circular(15),
    );
    canvas
      ..drawRRect(forma, p(const Color(0xFF3A0F18)))
      ..save()
      ..clipRRect(forma)
      ..drawRect(const Rect.fromLTWH(134, 153, 32, 6), p(_blanco))
      ..drawOval(
        Rect.fromLTWH(139, 154 + alto - 7, 22, 14),
        p(const Color(0xFFE2566B)),
      )
      ..restore()
      ..drawRRect(forma, linea(labios, grosor * 0.7));
  }

  /// Una cadena en U, de eslabones, y donde cuelga el dije.
  void cadena({double mitad = 34, double fondo = 262, double eslabon = 4}) {
    final curva = Path()
      ..moveTo(150 - mitad, 206)
      ..quadraticBezierTo(150, fondo * 2 - 206, 150 + mitad, 206);
    final medida = curva.computeMetrics().first;
    for (var d = 0.0; d <= medida.length; d += eslabon * 1.8) {
      final punto = medida.getTangentForOffset(d)!.position;
      canvas
        ..drawCircle(punto + const Offset(0, 1.5), eslabon, p(_oroOscuro))
        ..drawCircle(punto, eslabon, p(_oro));
    }
  }

  void _brazo() {
    final k = pose.brazo;
    final punta = Offset.lerp(
      const Offset(206, 232),
      const Offset(182, 190),
      k,
    )!.translate(0, 5 * pose.cabeceo);
    final giro = lerpDouble(-0.25, -0.62, k)!;
    final mano = punta + Offset(-sin(giro), cos(giro)) * 50;
    const codo = Offset(262, 372);
    canvas
      ..drawLine(mano, codo, linea(ropaOscura, 56))
      ..drawLine(mano, codo, linea(ropa, 48));
    // El puño de la manga.
    final eje = (codo - mano) / (codo - mano).distance;
    canvas.drawLine(
      mano + eje * 12,
      mano + eje * 20,
      linea(ropaOscura, 46)..strokeCap = StrokeCap.butt,
    );
    canvas
      ..save()
      ..translate(punta.dx, punta.dy)
      ..rotate(giro)
      // Micrófono.
      ..drawRRect(caja(-7, 12, 14, 76, 6), p(_negro))
      ..drawCircle(Offset.zero, 17, p(_metalOscuro))
      ..drawCircle(const Offset(-2, -2), 14, p(_metal));
    for (var i = -1; i <= 1; i++) {
      canvas
        ..drawLine(
          Offset(i * 8.0, -11),
          Offset(i * 8.0, 11),
          linea(_metalOscuro, 2),
        )
        ..drawLine(
          Offset(-11, i * 8.0),
          Offset(11, i * 8.0),
          linea(_metalOscuro, 2),
        );
    }
    canvas
      ..drawRRect(caja(-13, 12, 26, 8, 4), p(_negro))
      // Dorso y dedos.
      ..drawRRect(caja(-10, 32, 32, 38, 13), p(sombra));
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(caja(-15, 31.0 + i * 10, 27, 9, 4.5), p(piel));
    }
    canvas.restore();
  }
}

/// Robot con gorra al revés. La radio de antes ahora le cuelga de la cadena.
class _Hipbot extends _Dibujo {
  _Hipbot(super.canvas, super.pose);

  static const _azul = Color(0xFF2560D8);
  static const _azulOscuro = Color(0xFF173F96);
  static const _led = Color(0xFF5FE3FF);
  static const _rojo = Color(0xFFE4321F);

  @override
  Color get piel => _metal;
  @override
  Color get sombra => _metalOscuro;
  @override
  Color get ropa => _azul;
  @override
  Color get ropaOscura => _azulOscuro;

  @override
  void torso() {
    canvas
      ..drawRRect(caja(128, 160, 44, 60, 6), p(const Color(0xFF50535E)))
      ..drawRect(const Rect.fromLTWH(128, 188, 44, 5), p(_negro))
      ..drawRect(const Rect.fromLTWH(128, 199, 44, 5), p(_negro))
      ..drawPath(cuerpo(hombros: 100), p(_azul))
      // Capucha caída sobre los hombros.
      ..drawPath(
        Path()
          ..moveTo(98, 206)
          ..quadraticBezierTo(150, 178, 202, 206)
          ..quadraticBezierTo(196, 242, 150, 252)
          ..quadraticBezierTo(104, 242, 98, 206)
          ..close(),
        p(_azulOscuro),
      )
      ..drawPath(
        Path()
          ..moveTo(120, 206)
          ..quadraticBezierTo(150, 196, 180, 206)
          ..quadraticBezierTo(174, 230, 150, 234)
          ..quadraticBezierTo(126, 230, 120, 206)
          ..close(),
        p(const Color(0xFF50535E)),
      );
    cadena(mitad: 40, fondo: 252, eslabon: 4.5);
    canvas
      ..drawRRect(caja(131, 247, 38, 26, 5), p(_oroOscuro))
      ..drawRRect(caja(131, 245, 38, 25, 5), p(_oro));
    for (final x in [141.0, 159.0]) {
      circulo(x, 259, 6.5, _negro);
      circulo(x, 259, 2.5, _oro);
    }
  }

  @override
  void cabeza() {
    // Audífonos y antena.
    canvas.drawLine(
      const Offset(206, 116),
      const Offset(222, 66),
      linea(_metalOscuro, 5),
    );
    circulo(222, 64, 7, _rojo);
    espejo(() {
      canvas
        ..drawRRect(caja(84, 104, 22, 44, 9), p(_negro))
        ..drawRRect(caja(88, 110, 10, 32, 5), p(_rojo));
    });
    canvas
      ..drawRRect(caja(98, 62, 104, 122, 30), p(_metalOscuro))
      ..drawRRect(caja(98, 62, 94, 118, 28), p(_metal))
      ..drawRRect(caja(106, 104, 88, 38, 17), p(_negro));
    // Ojos de luz.
    espejo(() {
      if (pose.parpadea) {
        canvas.drawLine(
          const Offset(118, 124),
          const Offset(138, 124),
          linea(_led, 4),
        );
        return;
      }
      canvas.drawPath(
        Path()
          ..moveTo(115, 113)
          ..lineTo(141, 121)
          ..quadraticBezierTo(140, 135, 128, 135)
          ..quadraticBezierTo(115, 134, 115, 113)
          ..close(),
        p(_led),
      );
      circulo(130, 126, 4, _blanco);
    });
    // Boca de ecualizador.
    canvas.drawRRect(caja(120, 149, 60, 24, 9), p(_negro));
    for (var i = 0; i < 6; i++) {
      final alto = pose.boca == 0
          ? 3.0 + i
          : 4 + 14 * (0.5 + 0.5 * sin(pose.boca * 5 + i * 1.7));
      canvas.drawRRect(
        caja(126.5 + i * 8, 161 - alto / 2, 5, alto, 2.5),
        p(i.isEven ? _oro : _rojo),
      );
    }
    // Gorra al revés, con su broche.
    canvas
      ..drawPath(
        Path()
          ..moveTo(92, 98)
          ..cubicTo(90, 26, 210, 26, 208, 98)
          ..quadraticBezierTo(150, 82, 92, 98)
          ..close(),
        p(_azul),
      )
      ..drawPath(
        Path()
          ..moveTo(176, 50)
          ..cubicTo(198, 60, 208, 74, 208, 98)
          ..quadraticBezierTo(196, 94, 182, 92)
          ..close(),
        p(_azulOscuro),
      )
      ..drawPath(
        Path()
          ..moveTo(126, 89)
          ..cubicTo(128, 62, 172, 62, 174, 89)
          ..quadraticBezierTo(150, 86, 126, 89)
          ..close(),
        p(_metal),
      )
      ..drawPath(
        Path()
          ..moveTo(92, 97)
          ..quadraticBezierTo(150, 81, 208, 97),
        linea(_azulOscuro, 8),
      );
    circulo(150, 45, 5, _azulOscuro);
  }
}

/// Afro enorme, corona y aros de oro.
class _Dora extends _Dibujo {
  _Dora(super.canvas, super.pose);

  static const _pelo = Color(0xFF24162F);
  static const _brillo = Color(0xFF45295A);

  @override
  Color get piel => const Color(0xFFA9643F);
  @override
  Color get sombra => const Color(0xFF87492D);
  @override
  Color get ropa => const Color(0xFF17C3B2);
  @override
  Color get ropaOscura => const Color(0xFF0B8379);
  @override
  double get ancho => 46;
  @override
  double get quijada => 20;

  @override
  void pelo() {
    for (var i = 0; i < 13; i++) {
      final a = pi * (0.86 + 1.28 * i / 12);
      circulo(150 + 66 * cos(a), 104 + 56 * sin(a), 27, _pelo);
    }
    circulo(150, 100, 66, _pelo);
    for (final (x, y) in const [
      (84.0, 92.0),
      (96.0, 66.0),
      (76.0, 116.0),
      (208.0, 70.0),
      (222.0, 100.0),
    ]) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, y), radius: 11),
        pi,
        pi * 0.9,
        false,
        linea(_brillo, 4.5),
      );
    }
  }

  @override
  void torso() {
    canvas.drawPath(cuerpo(hombros: 84, nuca: 16), p(ropa));
    // Escote de la polera, bajo la chaqueta abierta.
    canvas.drawPath(
      Path()
        ..moveTo(134, 200)
        ..lineTo(114, 220)
        ..lineTo(104, 400)
        ..lineTo(196, 400)
        ..lineTo(186, 220)
        ..lineTo(166, 200)
        ..close(),
      p(_negro),
    );
    cuello(17);
    canvas.drawPath(
      Path()
        ..moveTo(122, 204)
        ..quadraticBezierTo(150, 262, 178, 204)
        ..quadraticBezierTo(150, 214, 122, 204)
        ..close(),
      p(piel),
    );
    cadena(mitad: 24, fondo: 240, eslabon: 3);
    // Cuello de la chaqueta.
    espejo(() {
      canvas
        ..drawPath(
          Path()
            ..moveTo(124, 192)
            ..quadraticBezierTo(98, 200, 94, 216)
            ..lineTo(112, 262)
            ..lineTo(126, 212)
            ..close(),
          p(_oro),
        )
        ..drawLine(
          const Offset(113, 262),
          const Offset(106, 340),
          linea(_oro, 5),
        );
    });
  }

  @override
  void cabeza() {
    cara();
    // Nacimiento del pelo.
    canvas.drawPath(
      Path()
        ..moveTo(100, 116)
        ..cubicTo(94, 46, 206, 46, 200, 116)
        ..cubicTo(194, 92, 178, 82, 150, 84)
        ..cubicTo(122, 82, 106, 92, 100, 116)
        ..close(),
      p(_pelo),
    );
    cejas(_pelo, grosor: 5.5, enojo: 3);
    espejo(
      () => canvas.drawOval(
        const Rect.fromLTWH(111, 104, 32, 20),
        p(const Color(0xFFB0227A)),
      ),
    );
    ojos(const Color(0xFF5A2A12), parpado: 0.2, delineado: true);
    nariz(mitad: 8);
    boca(labios: const Color(0xFFE23A6E), grosor: 8);
    circulo(163, 146, 2, _oro);
    espejo(
      () => canvas
        ..drawCircle(const Offset(96, 158), 15, linea(_oroOscuro, 6))
        ..drawCircle(const Offset(96, 157), 15, linea(_oro, 4.5)),
    );
    // Corona.
    final corona = Path()
      ..moveTo(114, 74)
      ..lineTo(106, 30)
      ..lineTo(130, 50)
      ..lineTo(150, 18)
      ..lineTo(170, 50)
      ..lineTo(194, 30)
      ..lineTo(186, 74)
      ..quadraticBezierTo(150, 62, 114, 74)
      ..close();
    canvas
      ..drawPath(corona, p(_oro))
      ..drawPath(
        Path()
          ..moveTo(113, 70)
          ..quadraticBezierTo(150, 58, 187, 70),
        linea(_oroOscuro, 5),
      );
    for (final (x, y) in const [(106.0, 29.0), (150.0, 17.0), (194.0, 29.0)]) {
      circulo(x, y, 6, _oro);
    }
    circulo(150, 50, 5.5, const Color(0xFF17C3B2));
  }
}

/// Boina, barba canosa y una cadena de las gruesas.
class _Bruno extends _Dibujo {
  _Bruno(super.canvas, super.pose);

  static const _cana = Color(0xFFDADDE3);
  static const _canaOscura = Color(0xFFAEB3BE);
  static const _rojo = Color(0xFFD2302B);

  @override
  Color get piel => const Color(0xFFDDA27C);
  @override
  Color get sombra => const Color(0xFFB97B57);
  @override
  Color get ropa => const Color(0xFFF4EEE0);
  @override
  Color get ropaOscura => const Color(0xFFCBC2AD);
  @override
  double get ancho => 55;
  @override
  double get quijada => 42;

  @override
  void torso() {
    canvas.drawPath(cuerpo(hombros: 116, caida: -4), p(ropa));
    // Franjas de los hombros.
    espejo(() {
      for (final x in [0.0, 13.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(92 - x, 208 + x / 3)
            ..quadraticBezierTo(62 - x, 222, 50 - x, 330),
          linea(_rojo, 6),
        );
      }
    });
    canvas.drawLine(
      const Offset(150, 230),
      const Offset(150, 400),
      linea(ropaOscura, 5),
    );
    cuello(32);
    canvas.drawPath(
      Path()
        ..moveTo(108, 192)
        ..lineTo(150, 236)
        ..lineTo(192, 192)
        ..lineTo(204, 212)
        ..lineTo(150, 262)
        ..lineTo(96, 212)
        ..close(),
      p(_rojo),
    );
    cadena(mitad: 52, fondo: 264, eslabon: 7.5);
    circulo(150, 284, 21, _oroOscuro);
    circulo(150, 281, 21, _oro);
    canvas.drawCircle(const Offset(150, 281), 14, linea(_oroOscuro, 3.5));
  }

  @override
  void cabeza() {
    cara();
    // Barba: la mitad de abajo de la cara, un poco más ancha.
    canvas
      ..drawPath(
        Path()
          ..moveTo(93, 118)
          ..cubicTo(92, 176, 118, 208, 150, 208)
          ..cubicTo(182, 208, 208, 176, 207, 118)
          ..quadraticBezierTo(200, 146, 172, 147)
          ..quadraticBezierTo(150, 141, 128, 147)
          ..quadraticBezierTo(100, 146, 93, 118)
          ..close(),
        p(_cana),
      )
      ..drawPath(
        Path()
          ..moveTo(207, 118)
          ..cubicTo(208, 176, 182, 208, 150, 208)
          ..cubicTo(178, 196, 192, 170, 194, 141)
          ..close(),
        p(_canaOscura),
      );
    boca(labios: const Color(0xFF8E4038), grosor: 5);
    // Bigote.
    canvas.drawPath(
      Path()
        ..moveTo(150, 146)
        ..quadraticBezierTo(136, 141, 120, 158)
        ..quadraticBezierTo(138, 160, 150, 154)
        ..quadraticBezierTo(162, 160, 180, 158)
        ..quadraticBezierTo(164, 141, 150, 146)
        ..close(),
      p(_canaOscura),
    );
    nariz(mitad: 12);
    cejas(_canaOscura, grosor: 8, enojo: 2);
    // Lentes a medio teñir: se le ven los ojos.
    ojos(const Color(0xFF4A3420), parpado: 0.5);
    espejo(() {
      final lente = caja(107, 108, 38, 30, 11);
      canvas
        ..drawRRect(lente, p(const Color(0x70E08A00)))
        ..drawRRect(lente, linea(_oro, 4));
    });
    canvas.drawLine(
      const Offset(145, 118),
      const Offset(155, 118),
      linea(_oro, 4),
    );
    // Boina.
    canvas
      ..drawPath(
        Path()
          ..moveTo(88, 92)
          ..cubicTo(70, 40, 128, 26, 160, 30)
          ..cubicTo(206, 32, 226, 62, 212, 92)
          ..quadraticBezierTo(150, 72, 88, 92)
          ..close(),
        p(_negro),
      )
      ..drawPath(
        Path()
          ..moveTo(86, 94)
          ..quadraticBezierTo(150, 68, 214, 94)
          ..quadraticBezierTo(208, 104, 196, 101)
          ..quadraticBezierTo(150, 84, 104, 101)
          ..quadraticBezierTo(92, 104, 86, 94)
          ..close(),
        p(const Color(0xFF3B3946)),
      )
      ..drawPath(
        Path()
          ..moveTo(104, 60)
          ..quadraticBezierTo(122, 42, 150, 42),
        linea(const Color(0xFF3B3946), 5),
      );
  }
}

/// Flaco, rapado a los lados y con un corte en la ceja.
class _Alex extends _Dibujo {
  _Alex(super.canvas, super.pose);

  static const _pelo = Color(0xFF17161D);

  @override
  Color get piel => const Color(0xFFF3C9A5);
  @override
  Color get sombra => const Color(0xFFD59F78);
  @override
  Color get ropa => const Color(0xFF2D2F3A);
  @override
  Color get ropaOscura => const Color(0xFF17181F);
  @override
  double get ancho => 44;
  @override
  double get quijada => 15;

  @override
  void torso() {
    canvas.drawPath(cuerpo(hombros: 86, caida: 4, nuca: 16), p(ropa));
    canvas.drawPath(
      Path()
        ..moveTo(134, 200)
        ..lineTo(118, 212)
        ..lineTo(150, 262)
        ..lineTo(182, 212)
        ..lineTo(166, 200)
        ..close(),
      p(_blanco),
    );
    cuello(18);
    // Capucha y cordones.
    espejo(() {
      canvas
        ..drawPath(
          Path()
            ..moveTo(122, 188)
            ..quadraticBezierTo(90, 196, 88, 218)
            ..quadraticBezierTo(112, 258, 150, 272)
            ..quadraticBezierTo(122, 232, 122, 188)
            ..close(),
          p(ropaOscura),
        )
        ..drawLine(
          const Offset(130, 250),
          const Offset(127, 288),
          linea(_blanco, 4.5),
        );
    });
  }

  @override
  void cabeza() {
    cara();
    // Los lados rapados y el pómulo marcado.
    espejo(() {
      canvas
        ..drawPath(
          Path()
            ..moveTo(105, 122)
            ..cubicTo(100, 80, 112, 66, 130, 62)
            ..lineTo(128, 82)
            ..quadraticBezierTo(113, 92, 112, 118)
            ..close(),
          p(const Color(0xFF6B5A55)),
        )
        ..drawLine(
          const Offset(110, 148),
          const Offset(124, 156),
          linea(sombra, 3.5),
        );
    });
    cejas(_pelo, grosor: 7, enojo: 7);
    // El corte de la ceja.
    canvas.drawLine(
      const Offset(181, 92),
      const Offset(176, 110),
      linea(piel, 4)..strokeCap = StrokeCap.butt,
    );
    ojos(const Color(0xFF2E7D6B), parpado: 0.5);
    nariz(mitad: 8);
    boca(labios: const Color(0xFF9C4A3C));
    circulo(97, 143, 3.5, _metal);
    // Jopo en punta.
    canvas
      ..drawPath(
        Path()
          ..moveTo(108, 92)
          ..cubicTo(100, 66, 112, 44, 134, 40)
          ..lineTo(130, 28)
          ..lineTo(158, 34)
          ..lineTo(160, 16)
          ..lineTo(182, 34)
          ..lineTo(204, 26)
          ..cubicTo(204, 54, 200, 74, 190, 94)
          ..cubicTo(184, 82, 172, 76, 158, 78)
          ..cubicTo(140, 74, 118, 78, 108, 92)
          ..close(),
        p(_pelo),
      )
      ..drawPath(
        Path()
          ..moveTo(122, 66)
          ..quadraticBezierTo(140, 48, 176, 50),
        linea(const Color(0xFF454354), 5),
      );
  }
}

/// Pelo de fuego, antiparras y pecas.
class _Chispa extends _Dibujo {
  _Chispa(super.canvas, super.pose);

  static const _fuego = Color(0xFFFF6A1F);
  static const _llama = Color(0xFFFFC21A);

  @override
  Color get piel => const Color(0xFFF6C29C);
  @override
  Color get sombra => const Color(0xFFDD9670);
  @override
  Color get ropa => const Color(0xFFC6F135);
  @override
  Color get ropaOscura => const Color(0xFF86AB12);
  @override
  double get ancho => 46;
  @override
  double get quijada => 24;

  static const _puntas = [
    Offset(98, 150),
    Offset(62, 142),
    Offset(84, 116),
    Offset(50, 94),
    Offset(86, 84),
    Offset(68, 42),
    Offset(108, 58),
    Offset(116, 14),
    Offset(142, 46),
    Offset(166, 6),
    Offset(178, 48),
    Offset(220, 26),
    Offset(208, 72),
    Offset(250, 78),
    Offset(218, 108),
    Offset(242, 136),
    Offset(202, 150),
  ];

  @override
  void pelo() {
    poligono(_puntas, _fuego);
    // Las mismas puntas, más adentro y amarillas.
    poligono([
      for (final q in _puntas) Offset.lerp(q, const Offset(150, 106), 0.24)!,
    ], _llama);
  }

  @override
  void torso() {
    canvas.drawPath(cuerpo(hombros: 82), p(ropa));
    cuello(17);
    canvas
      ..drawPath(
        Path()
          ..moveTo(74, 226)
          ..quadraticBezierTo(150, 296, 226, 226)
          ..lineTo(238, 400)
          ..lineTo(62, 400)
          ..close(),
        p(const Color(0xFFFF3D7F)),
      )
      // Cuello alto de la cortaviento.
      ..drawPath(
        Path()
          ..moveTo(112, 190)
          ..quadraticBezierTo(150, 226, 188, 190)
          ..lineTo(196, 216)
          ..quadraticBezierTo(150, 262, 104, 216)
          ..close(),
        p(ropaOscura),
      )
      ..drawLine(
        const Offset(150, 214),
        const Offset(150, 400),
        linea(_blanco, 5),
      );
    // El rayo del pecho.
    poligono(const [
      Offset(112, 256),
      Offset(94, 286),
      Offset(106, 286),
      Offset(98, 310),
      Offset(124, 276),
      Offset(111, 276),
      Offset(122, 256),
    ], _llama);
  }

  @override
  void cabeza() {
    cara();
    for (final (x, y) in const [
      (117.0, 141.0),
      (124.0, 145.0),
      (112.0, 147.0),
      (176.0, 145.0),
      (183.0, 141.0),
      (187.0, 147.0),
    ]) {
      circulo(x, y, 1.9, const Color(0xFFC46F47));
    }
    ojos(const Color(0xFF7A3BE0), parpado: 0.05);
    cejas(const Color(0xFFC9430A), grosor: 5.5, enojo: 0);
    nariz(mitad: 6);
    if (pose.boca == 0) {
      // Sonrisa con dientes.
      final sonrisa = Path()
        ..moveTo(131, 155)
        ..quadraticBezierTo(150, 160, 170, 152)
        ..quadraticBezierTo(164, 172, 149, 172)
        ..quadraticBezierTo(136, 171, 131, 155)
        ..close();
      canvas
        ..drawPath(sonrisa, p(_blanco))
        ..drawPath(sonrisa, linea(const Color(0xFFB23A4B), 3.5));
    } else {
      boca(labios: const Color(0xFFB23A4B));
    }
    // Flequillo en llamas.
    poligono(const [
      Offset(101, 122),
      Offset(96, 84),
      Offset(118, 54),
      Offset(184, 54),
      Offset(204, 84),
      Offset(199, 122),
      Offset(188, 92),
      Offset(178, 104),
      Offset(166, 84),
      Offset(152, 100),
      Offset(140, 84),
      Offset(124, 104),
      Offset(114, 90),
    ], _fuego);
    // Antiparras en la frente.
    canvas.drawPath(
      Path()
        ..moveTo(98, 84)
        ..quadraticBezierTo(150, 62, 202, 84),
      linea(_negro, 11),
    );
    for (final x in [128.0, 172.0]) {
      circulo(x, 70, 20, _negro);
      circulo(x, 70, 14.5, const Color(0xFF39D5F2));
      canvas.drawLine(Offset(x - 7, 72), Offset(x + 2, 62), linea(_blanco, 4));
    }
    // Aros de rayo.
    espejo(
      () => poligono(const [
        Offset(100, 144),
        Offset(90, 160),
        Offset(97, 160),
        Offset(92, 174),
        Offset(106, 156),
        Offset(99, 156),
        Offset(106, 144),
      ], _llama),
    );
  }
}
