import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// La parte iluminada de cada pantalla: el acento de fondo, con ondas de
/// parlante que salen del centro. Con [golpe] empujan al ritmo de la pista.
class Escenario extends StatefulWidget {
  const Escenario({super.key, this.golpe, required this.builder});

  /// Lo que dura un golpe de la pista, o null si no suena.
  final Duration? golpe;

  /// Recibe el avance del golpe, de 0 a 1, para moverse con él.
  final Widget Function(BuildContext context, Animation<double> pulso) builder;

  @override
  State<Escenario> createState() => _EscenarioState();
}

class _EscenarioState extends State<Escenario>
    with SingleTickerProviderStateMixin {
  // En reposo queda al final del golpe.
  late final _pulso = AnimationController(vsync: this, value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Escenario anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.golpe != widget.golpe) _ajustar();
  }

  void _ajustar() {
    final golpe = widget.golpe;
    if (golpe == null || MediaQuery.disableAnimationsOf(context)) {
      _pulso.value = 1;
    } else if (!_pulso.isAnimating || _pulso.duration != golpe) {
      _pulso
        ..duration = golpe
        ..value = 0
        ..repeat();
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final oscura = c.sobreAcento == Colores.tintaOscura;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: oscura ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: ClipPath(
        clipper: const _Corte(),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _PintorOndas(
                    _pulso,
                    c.acento,
                    // Hacia el lado contrario de la letra, que se lee mejor.
                    oscura ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
                  ),
                ),
              ),
            ),
            widget.builder(context, _pulso),
          ],
        ),
      ),
    );
  }
}

/// El borde de abajo, en diagonal.
class _Corte extends CustomClipper<Path> {
  const _Corte();

  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height - 22)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Corte otro) => false;
}

class _PintorOndas extends CustomPainter {
  _PintorOndas(this.pulso, this.acento, this.luz) : super(repaint: pulso);

  final Animation<double> pulso;
  final Color acento;
  final Color luz;

  static const _paso = 46.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = acento);
    final centro = Offset(size.width / 2, size.height * 0.6);
    final lejos = centro.distance + _paso;
    // Cada golpe empuja las ondas un paso: rápido al principio y frenando.
    final empuje = Curves.easeOutCubic.transform(pulso.value) * _paso;
    for (var r = empuje; r < lejos; r += _paso) {
      canvas.drawCircle(
        centro,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20
          ..color = luz.withValues(alpha: 0.3 * (1 - r / lejos)),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorOndas otro) =>
      otro.acento != acento || otro.luz != luz;
}

/// Entra subiendo desde abajo la primera vez que aparece.
class Entra extends StatelessWidget {
  const Entra({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 28 * (1 - t)), child: child),
    ),
    child: child,
  );
}
