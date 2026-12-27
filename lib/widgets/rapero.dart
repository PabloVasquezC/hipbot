import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../voz/rivales.dart';
import 'dibujo_rapero.dart';

/// El rival en el escenario: cabecea con la pista y, cuando le toca, se lleva
/// el micrófono a la boca y rapea.
class Rapero extends StatefulWidget {
  const Rapero({
    super.key,
    required this.rival,
    required this.hablando,
    this.pulso = kAlwaysCompleteAnimation,
  });

  final Rival rival;
  final bool hablando;

  /// El avance del golpe de la pista, de 0 a 1.
  final Animation<double> pulso;

  @override
  State<Rapero> createState() => _RaperoState();
}

class _RaperoState extends State<Rapero> with TickerProviderStateMixin {
  late final _ritmo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  /// El brazo que sube el micrófono.
  late final _brazo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: widget.hablando ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Rapero anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.hablando != widget.hablando) _ajustar();
  }

  void _ajustar() {
    final quieto = MediaQuery.disableAnimationsOf(context);
    if (widget.hablando && !quieto) {
      if (!_ritmo.isAnimating) _ritmo.repeat();
    } else {
      _ritmo
        ..stop()
        ..value = 0;
    }
    final destino = widget.hablando ? 1.0 : 0.0;
    if (quieto) {
      _brazo.value = destino;
    } else {
      _brazo.animateTo(destino, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _ritmo.dispose();
    _brazo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: '${widget.rival.nombre}, ${widget.rival.aspecto}',
    child: CustomPaint(
      size: Size.infinite,
      painter: _EnEscena(
        widget.rival,
        widget.hablando,
        ritmo: _ritmo,
        brazo: _brazo,
        pulso: widget.pulso,
      ),
    ),
  );
}

class _EnEscena extends CustomPainter {
  _EnEscena(
    this.rival,
    this.hablando, {
    required this.ritmo,
    required this.brazo,
    required this.pulso,
  }) : super(repaint: Listenable.merge([ritmo, brazo, pulso]));

  final Rival rival;
  final bool hablando;
  final Animation<double> ritmo;
  final Animation<double> brazo;
  final Animation<double> pulso;

  @override
  void paint(Canvas canvas, Size size) {
    // Con poco alto se acerca a la cara en vez de achicar todo el cuerpo.
    final visible = 205 + 85 * ((size.height - 76) / 130).clamp(0.0, 1.0);
    final escala = size.height / visible;
    canvas
      ..translate(size.width / 2 - 150 * escala, 0)
      ..scale(escala);
    final t = ritmo.value;
    dibujarRapero(
      canvas,
      rival,
      Pose(
        // Baja la cabeza en cada golpe, y también al rapear sin pista.
        cabeceo: max(
          1 - Curves.easeOutCubic.transform(pulso.value),
          hablando ? 0.6 * sin(t * 6 * pi).abs() : 0,
        ),
        brazo: brazo.value,
        boca: hablando ? 0.25 + 0.75 * sin(t * 16 * pi).abs() : 0,
        parpadea: t > 0.62 && t < 0.67,
      ),
    );
  }

  @override
  bool shouldRepaint(_EnEscena otro) =>
      otro.rival != rival || otro.hablando != hablando;
}

/// La cara del rival en un círculo de su color.
class Retrato extends StatelessWidget {
  const Retrato(this.rival, {super.key, required this.borde, this.lado = 48});

  final Rival rival;
  final Color borde;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
    width: lado,
    height: lado,
    foregroundDecoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: borde, width: 2),
    ),
    child: ClipOval(
      child: ColoredBox(
        color: Color(rival.escenario),
        child: CustomPaint(painter: _Cara(rival)),
      ),
    ),
  );
}

class _Cara extends CustomPainter {
  const _Cara(this.rival);

  final Rival rival;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 176)
      ..translate(-62, -20);
    dibujarRapero(canvas, rival, const Pose());
  }

  @override
  bool shouldRepaint(_Cara otro) => otro.rival != rival;
}
