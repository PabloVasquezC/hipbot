import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../voz/rivales.dart';

/// El rival en la tarima: cabecea con la pista y, cuando le toca, se acerca al
/// micrófono y rapea.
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

  /// Cuánto se ha acercado al micrófono.
  late final _cerca = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: widget.hablando ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Así al cambiar de rival no queda la tarima vacía.
    for (final r in Rival.values) {
      precacheImage(AssetImage(_imagen(r)), context);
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
      _cerca.value = destino;
    } else {
      _cerca.animateTo(destino, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _ritmo.dispose();
    _cerca.dispose();
    super.dispose();
  }

  static String _imagen(Rival r) => 'assets/escena/${r.name}.webp';

  /// Baja en cada golpe, y al rapear se mece de un lado a otro.
  Matrix4 _pose() {
    final t = _ritmo.value * 2 * pi;
    final golpe = 1 - Curves.easeOutCubic.transform(widget.pulso.value);
    final habla = _cerca.value;
    return Matrix4.identity()
      ..translateByDouble(
        habla * 3 * sin(t),
        5 * golpe + habla * 3 * sin(t * 3).abs(),
        0,
        1,
      )
      ..rotateZ(habla * 0.014 * sin(t))
      ..scaleByDouble(1 + 0.05 * habla, 1 + 0.05 * habla, 1, 1);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: '${widget.rival.nombre}, ${widget.rival.aspecto}',
    child: LayoutBuilder(
      builder: (_, caja) {
        // Con poco alto se le ve solo la cara, en vez de achicarlo entero.
        final alto = max(caja.maxHeight, 240.0);
        return OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: alto,
          maxWidth: double.infinity,
          child: AnimatedBuilder(
            animation: Listenable.merge([_ritmo, _cerca, widget.pulso]),
            builder: (_, figura) => Transform(
              alignment: Alignment.bottomCenter,
              transform: _pose(),
              child: figura,
            ),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              child: Image.asset(
                _imagen(widget.rival),
                key: ValueKey(widget.rival),
                height: alto,
                excludeFromSemantics: true,
              ),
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
