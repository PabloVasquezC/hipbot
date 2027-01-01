import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// La tarima de cada pantalla: humo, un foco blanco por la izquierda y otro del
/// color del acento por la derecha. Con [golpe] las luces laten con la pista.
class Escenario extends StatefulWidget {
  const Escenario({
    super.key,
    this.golpe,
    this.lugar,
    this.dj = false,
    this.figura,
    required this.child,
  });

  /// Lo que dura un golpe de la pista, o null si no suena.
  final Duration? golpe;

  /// La foto del lugar, detrás del humo. Sin ella es una tarima a oscuras.
  final String? lugar;

  /// Si el DJ está atrás, a un lado.
  final bool dj;

  /// Quien está en la tarima, detrás de [child]. Recibe el avance del golpe,
  /// de 0 a 1, para moverse con él.
  final Widget Function(Animation<double> pulso)? figura;
  final Widget child;

  @override
  State<Escenario> createState() => _EscenarioState();
}

class _EscenarioState extends State<Escenario>
    with SingleTickerProviderStateMixin {
  // En reposo queda al final del golpe.
  late final _pulso = AnimationController(vsync: this, value: 1);

  /// Cada golpe enciende las luces y se van apagando.
  late final _luz = _pulso.drive(
    Tween(begin: 1.0, end: 0.72).chain(CurveTween(curve: Curves.easeOutCubic)),
  );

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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRect(
        child: Stack(
          children: [
            if (widget.lugar case final lugar?)
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
                  child: SizedBox.expand(
                    key: ValueKey(lugar),
                    child: Image.asset(
                      lugar,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.35),
                      // La luz del rival también pinta el lugar.
                      color: Color.lerp(Colors.white, c.acento, 0.3),
                      colorBlendMode: BlendMode.modulate,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: RepaintBoundary(
                child: FadeTransition(
                  opacity: _luz,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Con un lugar atrás, el humo no lo tapa.
                      if (widget.lugar == null) const _Humo(Colors.white),
                      Transform.flip(flipX: true, child: _Humo(c.acento)),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.dj)
              Positioned.fill(
                top: MediaQuery.viewPaddingOf(context).top + 28,
                child: _Dj(_pulso),
              ),
            if (widget.figura case final figura?)
              Positioned.fill(
                top: MediaQuery.viewPaddingOf(context).top + 28,
                child: figura(_pulso),
              ),
            // Se funde con la página, y ahí se apoya la letra.
            Positioned.fill(
              child: LayoutBuilder(
                builder: (_, caja) => DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // Con poco alto no hay letra abajo, y se ve más la cara.
                      stops: caja.maxHeight < 240
                          ? const [0.75, 0.94, 1]
                          : const [0.5, 0.86, 1],
                      colors: [
                        c.fondo.withValues(alpha: 0),
                        c.fondo.withValues(alpha: 0.72),
                        c.fondo,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _Humo extends StatelessWidget {
  const _Humo(this.luz);

  final Color luz;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/escena/humo.webp',
    fit: BoxFit.cover,
    alignment: Alignment.topLeft,
    color: luz,
    excludeFromSemantics: true,
  );
}

/// El DJ, más atrás que el rival y cabeceando con la pista.
class _Dj extends StatelessWidget {
  const _Dj(this.pulso);

  final Animation<double> pulso;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, caja) {
      // Con poco alto solo cabe la cara del rival.
      if (caja.maxHeight < 200) return const SizedBox();
      final alto = caja.maxHeight * 0.62;
      return Center(
        child: SizedBox(
          width: 390,
          height: caja.maxHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -alto * 0.12,
                bottom: caja.maxHeight * 0.16,
                child: AnimatedBuilder(
                  animation: pulso,
                  builder: (_, figura) => Transform.translate(
                    offset: Offset(
                      0,
                      4 * (1 - Curves.easeOutCubic.transform(pulso.value)),
                    ),
                    child: figura,
                  ),
                  child: Image.asset(
                    'assets/escena/dj.webp',
                    height: alto,
                    // Queda en la penumbra: el que manda es el rival.
                    color: const Color(0xFFB0B0B8),
                    colorBlendMode: BlendMode.modulate,
                    semanticLabel: 'DJ Surco, de jockey y audífonos',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Lo que hay en la tarima de cada módulo, a la derecha de su título.
class Objeto extends StatelessWidget {
  const Objeto(this.nombre, {super.key});

  /// El de su imagen en assets/escena.
  final String nombre;

  /// Lo que debe dejarle libre el texto.
  static const ancho = 120.0;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ClipRect(
        child: OverflowBox(
          alignment: const Alignment(1, -0.4),
          minWidth: 0,
          maxWidth: 300,
          maxHeight: 300,
          child: Transform.translate(
            offset: const Offset(72, 0),
            child: Image.asset(
              'assets/escena/$nombre.webp',
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    ),
  );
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
      child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
    ),
    child: child,
  );
}
