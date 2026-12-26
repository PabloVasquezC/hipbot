import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// El bot: un parlante portátil con ojos de altavoz y boca de casetera.
class Robot extends StatefulWidget {
  const Robot({
    super.key,
    required this.hablando,
    this.color = const Color(0xFF2560D8),
  });

  final bool hablando;

  /// El color de los ojos, que distingue a cada rival.
  final Color color;

  @override
  State<Robot> createState() => _RobotState();
}

class _RobotState extends State<Robot> with SingleTickerProviderStateMixin {
  late final _ritmo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Robot anterior) {
    super.didUpdateWidget(anterior);
    _ajustar();
  }

  void _ajustar() {
    if (widget.hablando && !MediaQuery.disableAnimationsOf(context)) {
      if (!_ritmo.isAnimating) _ritmo.repeat();
    } else {
      _ritmo
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _ritmo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Hipbot, un parlante con ojos y boca',
    child: AnimatedBuilder(
      animation: _ritmo,
      builder: (_, _) => CustomPaint(
        size: Size.infinite,
        painter: _PintorRobot(_ritmo.value, widget.hablando, widget.color),
      ),
    ),
  );
}

class _PintorRobot extends CustomPainter {
  _PintorRobot(this.t, this.hablando, this.color);

  /// Avance del compás, de 0 a 1.
  final double t;
  final bool hablando;
  final Color color;

  static const _negro = Color(0xFF121318);
  static const _carcasa = Color(0xFF2C2E36);
  static const _luz = Color(0xFF50535E);
  static const _metal = Color(0xFFC9CDD0);
  static const _rojo = Color(0xFFE4321F);
  static const _blanco = Color(0xFFFFFFFF);

  Paint _p(Color c) => Paint()..color = c;
  RRect _caja(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  @override
  void paint(Canvas canvas, Size size) {
    // Se dibuja en un lienzo de 360 x 230 y se escala al espacio disponible.
    final escala = min(size.width / 360, size.height / 230);
    canvas
      ..translate(
        (size.width - 360 * escala) / 2,
        (size.height - 230 * escala) / 2,
      )
      ..scale(escala);
    final golpe = hablando ? sin(t * 4 * pi).abs() : 0.0;

    canvas.drawOval(
      const Rect.fromLTWH(34, 212, 292, 14),
      _p(const Color(0x40000000)),
    );
    canvas.translate(0, -3 * golpe);

    // Manija y antena.
    canvas.drawRRect(
      _caja(84, 14, 192, 60, 22),
      Paint()
        ..color = _metal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.drawLine(
      const Offset(300, 52),
      const Offset(336, 8),
      _p(_metal)..strokeWidth = 5,
    );
    canvas.drawCircle(const Offset(336, 8), 7, _p(_rojo));

    // Carcasa, con luz arriba y sombra abajo.
    canvas
      ..drawRRect(_caja(18, 46, 324, 170, 26), _p(_negro))
      ..drawRRect(_caja(18, 46, 324, 160, 26), _p(_luz))
      ..drawRRect(_caja(18, 51, 324, 155, 24), _p(_carcasa));

    // Botones; el rojo se enciende al rapear.
    for (var i = 0; i < 5; i++) {
      canvas.drawRRect(
        _caja(122.0 + i * 24, 62, 19, 13, 3),
        _p(i == 0 ? (hablando ? _rojo : const Color(0xFF8E2418)) : _metal),
      );
    }

    for (final x in [82.0, 278.0]) {
      _ojo(canvas, Offset(x, 128), golpe);
    }
    _boca(canvas);
  }

  void _ojo(Canvas canvas, Offset c, double golpe) {
    canvas
      ..drawCircle(c, 53, _p(_metal))
      ..drawCircle(c, 47, _p(_negro))
      ..drawCircle(c, 36 + 4 * golpe, _p(color))
      ..drawCircle(c, 27 + 3 * golpe, _p(_blanco))
      ..drawCircle(c + const Offset(0, 3), 14, _p(_negro))
      ..drawCircle(c + const Offset(5, -3), 5, _p(_blanco));
    // Párpado: la mirada de quien viene a ganar.
    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 47)));
    final lado = c.dx < 180 ? 1 : -1;
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx - 60, c.dy - 60)
          ..lineTo(c.dx + 60, c.dy - 60)
          ..lineTo(c.dx + 60, c.dy - 20 + 9 * lado)
          ..lineTo(c.dx - 60, c.dy - 20 - 9 * lado)
          ..close(),
        _p(_carcasa),
      )
      ..restore();
  }

  void _boca(Canvas canvas) {
    canvas
      ..drawRRect(_caja(139, 104, 82, 72, 10), _p(_metal))
      ..drawRRect(_caja(144, 109, 72, 62, 7), _p(_negro));
    if (hablando) {
      for (var i = 0; i < 7; i++) {
        final alto = 10 + 40 * sin(t * 6 * pi + i * 1.1).abs();
        canvas.drawRRect(
          _caja(150.5 + i * 8.7, 140 - alto / 2, 6, alto, 3),
          _p(i.isEven ? const Color(0xFFFFCB14) : _rojo),
        );
      }
    } else {
      // Sonrisa de lado.
      canvas.drawPath(
        Path()
          ..moveTo(155, 142)
          ..quadraticBezierTo(182, 160, 205, 130),
        Paint()
          ..color = const Color(0xFFFFCB14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawRRect(_caja(139, 183, 82, 7, 3.5), _p(_negro));
  }

  @override
  bool shouldRepaint(_PintorRobot otro) =>
      otro.t != t || otro.hablando != hablando || otro.color != color;
}
