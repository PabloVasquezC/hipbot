import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../voz/rivales.dart';
import 'figura.dart';

/// El rival en la tarima: lleva el ritmo con la cabeza y, cuando le toca, mueve
/// la boca. El cuerpo no se mueve.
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

  /// Cuánto se ha metido en lo que rapea.
  late final _rapea = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: widget.hablando ? 1 : 0,
  );

  /// Cuánto abre la boca: unas cinco sílabas por segundo, ninguna igual.
  late final _boca = _ritmo.drive(
    Animatable.fromCallback(
      // Abre y cierra rápido: a medias se verían dos bocas.
      (t) => widget.hablando && t > 0
          ? (sin(t * 14 * 2 * pi) * 3 + sin(t * 9 * 2 * pi) * 2 + 0.5).clamp(
              0.0,
              1.0,
            )
          : 0.0,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Así al cambiar de rival no queda la tarima vacía.
    for (final r in Rival.values) {
      for (final boca in [false, true]) {
        precacheImage(AssetImage(_imagen(r, boca: boca)), context);
      }
    }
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
      _rapea.value = destino;
    } else {
      _rapea.animateTo(destino, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _ritmo.dispose();
    _rapea.dispose();
    super.dispose();
  }

  static String _imagen(Rival r, {bool boca = false}) =>
      'assets/escena/${r.name}${boca ? '_boca' : ''}.webp';

  /// Cabecea en cada golpe, y al rapear mira a un lado y a otro.
  Pose _pose() {
    final t = _ritmo.value * 2 * pi;
    final rapea = _rapea.value;
    // Sin pista lleva su propio ritmo mientras rapea.
    final golpe = widget.pulso.isAnimating
        ? cabeceo(widget.pulso.value)
        : rapea * cabeceo(_ritmo.value * 4);
    return Pose(
      baja: 0.21 * golpe,
      gira: rapea * 0.09 * sin(t),
      ladea: rapea * 0.035 * sin(t + 1),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: '${widget.rival.nombre}, ${widget.rival.aspecto}',
    child: LayoutBuilder(
      builder: (_, caja) {
        // Con poco alto se le ve solo la cara, en vez de achicarlo entero.
        final alto = max(caja.maxHeight, 220.0);
        return OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: alto,
          maxWidth: double.infinity,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            child: Figura(
              _imagen(widget.rival),
              key: ValueKey(widget.rival),
              alto: alto,
              movimiento: Listenable.merge([_ritmo, _rapea, widget.pulso]),
              pose: _pose,
              boca: _imagen(widget.rival, boca: true),
              abre: () => _boca.value,
              microfono: true,
            ),
          ),
        );
      },
    ),
  );
}

/// La cara del rival, para elegirlo.
class Retrato extends StatelessWidget {
  const Retrato(this.rival, {super.key, required this.elegido});

  final Rival rival;
  final bool elegido;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: Container(
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: elegido
            ? Border.all(color: Color(rival.escenario), width: 2)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
      child: Opacity(
        opacity: elegido ? 1 : 0.7,
        child: Image.asset(
          'assets/escena/cara_${rival.name}.webp',
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}
