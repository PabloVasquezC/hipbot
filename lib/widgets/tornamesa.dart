import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import '../voz/pistas.dart';
import 'pagina.dart';

// Las medidas de herramientas/crear_tornamesa.py, en decímetros.
const _ancho = 4.5;
const _alto = 3.5;
const _eje = Offset(1.7, 1.75);
const _radio = 1.5;
const _etiqueta = 0.53;
const _pivote = Offset(3.75, 0.8);

/// La foto del brazo, y dónde queda en ella el punto en que gira.
const _brazo = Size(0.9, 3.6);
const _giroDelBrazo = Offset(0.45, 0.85);

/// Cuánto gira el brazo para que la aguja llegue a los surcos.
const _enElSurco = 34 / 360;

/// La pista sobre una tornamesa: al sonar gira el vinilo y baja la aguja.
class Tornamesa extends StatelessWidget {
  const Tornamesa({super.key, required this.pista, required this.suena});

  final Pista pista;
  final bool suena;

  @override
  Widget build(BuildContext context) {
    final quieto = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: _ancho / _alto,
        child: LayoutBuilder(
          builder: (context, caja) {
            final u = caja.maxWidth / _ancho;
            Widget brazo({Color? color}) => AnimatedRotation(
              turns: suena ? _enElSurco : 0,
              duration: Duration(milliseconds: quieto ? 0 : 700),
              curve: Curves.easeInOut,
              alignment: FractionalOffset(
                _giroDelBrazo.dx / _brazo.width,
                _giroDelBrazo.dy / _brazo.height,
              ),
              child: Image.asset(
                'assets/escena/brazo.webp',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                color: color,
              ),
            );
            Widget enBrazo(Offset corrido, Widget hijo) => Positioned(
              left: (_pivote.dx - _giroDelBrazo.dx + corrido.dx) * u,
              top: (_pivote.dy - _giroDelBrazo.dy + corrido.dy) * u,
              width: _brazo.width * u,
              height: _brazo.height * u,
              child: hijo,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/escena/tornamesa.webp',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                Positioned(
                  left: (_eje.dx - _radio) * u,
                  top: (_eje.dy - _radio) * u,
                  child: _Disco(pista: pista, suena: suena, radio: _radio * u),
                ),
                enBrazo(
                  const Offset(0.05, 0.08),
                  brazo(color: const Color(0x73000000)),
                ),
                enBrazo(Offset.zero, brazo()),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// El vinilo de una pista, en chico.
class Vinilo extends StatelessWidget {
  const Vinilo({
    super.key,
    required this.pista,
    required this.suena,
    required this.lado,
  });

  final Pista pista;
  final bool suena;
  final double lado;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Opacity(
      opacity: suena ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF141414),
          border: Border.all(
            color: const Color(0xFF6E6E70),
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: _Disco(pista: pista, suena: suena, radio: lado / 2),
      ),
    ),
  );
}

/// Lo que gira: la etiqueta o, si la pista es un video, todo el vinilo con su
/// miniatura. La luz en los surcos se queda quieta.
class _Disco extends StatefulWidget {
  const _Disco({required this.pista, required this.suena, required this.radio});

  final Pista pista;
  final bool suena;
  final double radio;

  @override
  State<_Disco> createState() => _DiscoState();
}

class _DiscoState extends State<_Disco> with SingleTickerProviderStateMixin {
  /// Una vuelta a 33 revoluciones por minuto.
  late final _vuelta = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _girar();
  }

  @override
  void didUpdateWidget(_Disco anterior) {
    super.didUpdateWidget(anterior);
    _girar();
  }

  void _girar() {
    final gira = widget.suena && !MediaQuery.disableAnimationsOf(context);
    if (gira == _vuelta.isAnimating) return;
    gira ? _vuelta.repeat() : _vuelta.stop();
  }

  @override
  void dispose() {
    _vuelta.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final r = widget.radio;
    final video = widget.pista.youtube;
    final etiqueta = Center(
      child: _Etiqueta(widget.pista, radio: r * _etiqueta / _radio),
    );
    return SizedBox.square(
      dimension: 2 * r,
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (video == null && r < 40)
              Image.asset('assets/escena/surcos.webp', fit: BoxFit.fill),
            RotationTransition(
              turns: _vuelta,
              child: video == null
                  ? etiqueta
                  : ClipOval(
                      // La miniatura trae franjas negras arriba y abajo.
                      child: Transform.scale(
                        scale: 4 / 3,
                        child: Image.network(
                          'https://i.ytimg.com/vi/$video/hqdefault.jpg',
                          key: ValueKey('miniatura $video'),
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, _, _) =>
                              Transform.scale(scale: 3 / 4, child: etiqueta),
                        ),
                      ),
                    ),
            ),
            if (video != null)
              Image.asset(
                'assets/escena/surcos.webp',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                opacity: const AlwaysStoppedAnimation(0.6),
              ),
            Center(
              child: Container(
                width: max(3, r * 0.07),
                height: max(3, r * 0.07),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE8E8EA), Color(0xFF6A6A6E)],
                  ),
                  boxShadow: [BoxShadow(color: c.fondo, blurRadius: 2)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// El papel del centro, con el nombre de la pista.
class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.pista, {required this.radio});

  final Pista pista;
  final double radio;

  /// El papel de cada pista de la app, en su orden.
  static const _papeles = [
    Color(0xFFD8342B),
    Color(0xFF7A3FC4),
    Color(0xFF2C8C86),
    Color(0xFFE2B21F),
    Color(0xFFC9CDD2),
    Color(0xFFD83A7C),
  ];

  @override
  Widget build(BuildContext context) {
    final lugar = Pista.values.indexOf(pista);
    final papel = lugar < 0 ? Colores.de(context).acento : _papeles[lugar];
    final tinta = papel.computeLuminance() > 0.3 ? Colors.black : Colors.white;
    return Container(
      width: 2 * radio,
      height: 2 * radio,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [papel, Color.lerp(papel, Colors.black, 0.25)!],
          stops: const [0.6, 1],
        ),
      ),
      // En un vinilo chico el nombre no se alcanza a leer: queda una línea.
      child: radio < 20
          ? Align(
              alignment: const Alignment(0, -0.6),
              child: Container(width: radio, height: 1.5, color: tinta),
            )
          : Padding(
              padding: EdgeInsets.all(radio * 0.2),
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: radio * 0.1),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          pista.nombre.length > 18
                              ? '${pista.nombre.substring(0, 17).trim()}…'
                              : pista.nombre,
                          style: titular(tinta, radio * 0.42),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: radio * 0.2),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '33 RPM',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: radio * 0.24,
                          fontWeight: FontWeight.w600,
                          color: tinta,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// El reproductor de YouTube, con la tornamesa al lado si caben los dos. El
/// video no cambia de lugar en el árbol: moverlo lo haría partir de nuevo.
class FranjaDeVideo extends StatelessWidget {
  const FranjaDeVideo({
    super.key,
    required this.pista,
    required this.suena,
    required this.conTornamesa,
    required this.video,
  });

  final Pista pista;
  final bool suena;
  final bool conTornamesa;
  final Widget video;

  static const _altura = 202.0;
  static const _anchoDelVideo = _altura * 16 / 9;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, caja) {
      final caben =
          conTornamesa &&
          caja.maxWidth >= _anchoDelVideo + _altura * _ancho / _alto + 40;
      return SizedBox(
        height: _altura,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: SizedBox(
                width: caben ? _anchoDelVideo : double.infinity,
                child: video,
              ),
            ),
            if (caben) ...[
              const SizedBox(width: 20),
              Tornamesa(pista: pista, suena: suena),
            ],
          ],
        ),
      );
    },
  );
}
