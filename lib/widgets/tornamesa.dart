import 'dart:math';

import 'package:flutter/gestures.dart';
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

/// La ranura de la perilla de velocidad: su centro y cuánto corre a cada lado.
const _ranura = Offset(4.15, 2.5);
const _recorrido = 0.56;
const _perilla = Size(0.44, 0.32);

/// La pista que pasa en una vuelta de la mano, en segundos, como a 33
/// revoluciones por minuto.
const _pistaPorVuelta = 1.8;

/// Lo que demora una vuelta cuando gira solo. A 33 revoluciones se ve apurado.
const _vueltaALaVista = 6.0;

/// La pista sobre una tornamesa: al sonar gira el vinilo y baja la aguja.
class Tornamesa extends StatelessWidget {
  const Tornamesa({
    super.key,
    required this.pista,
    required this.suena,
    this.alAgarrar,
    this.alGirar,
    this.alSoltar,
    this.alCambiarVelocidad,
  });

  final Pista pista;
  final bool suena;

  /// La mano sobre el vinilo que suena: lo agarra, lo lleva a tantos segundos de
  /// grabación y lo suelta. Sin [alAgarrar] no se puede tocar.
  final VoidCallback? alAgarrar;
  final ValueChanged<double>? alGirar;
  final VoidCallback? alSoltar;

  /// La perilla pide otra velocidad. Null si no se puede mover.
  final ValueChanged<double>? alCambiarVelocidad;

  /// Cuánto se puede acelerar o frenar. YouTube va de a un cuarto.
  double get _rango => pista.youtube == null ? 0.2 : 0.25;
  double get _paso => pista.youtube == null ? 0.01 : 0.25;

  void _pedir(double velocidad) {
    var v = (velocidad / _paso).round() * _paso;
    // La velocidad normal se encuentra sin puntería.
    if ((v - 1).abs() < 0.015) v = 1;
    v = double.parse(v.clamp(1 - _rango, 1 + _rango).toStringAsFixed(2));
    if (v != pista.velocidad) alCambiarVelocidad?.call(v);
  }

  Widget _control(double u) {
    String dicho(double v) => '${(pista.bpm * v).round()} golpes por minuto';
    final v = pista.velocidad;
    final paso = pista.youtube == null ? 0.02 : 0.25;
    final mas = min(v + paso, 1 + _rango), menos = max(v - paso, 1 - _rango);
    final alto = 2 * (_recorrido + _perilla.height) * u;
    void mover(Offset lugar) =>
        _pedir(1 + (alto / 2 - lugar.dy) / (_recorrido * u) * _rango);
    return Semantics(
      slider: true,
      label: 'Velocidad de la pista',
      value: dicho(v),
      increasedValue: dicho(mas),
      decreasedValue: dicho(menos),
      onIncrease: () => _pedir(mas),
      onDecrease: () => _pedir(menos),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (d) => mover(d.localPosition),
          onVerticalDragUpdate: (d) => mover(d.localPosition),
          child: SizedBox(height: alto),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final quieto = MediaQuery.disableAnimationsOf(context);
    return AspectRatio(
      aspectRatio: _ancho / _alto,
      child: LayoutBuilder(
        builder: (context, caja) {
          final u = caja.maxWidth / _ancho;
          Widget foto(String nombre, {Color? color}) => Image.asset(
            'assets/escena/$nombre.webp',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            color: color,
          );
          Widget brazo({Color? color}) => AnimatedRotation(
            turns: suena ? _enElSurco : 0,
            duration: Duration(milliseconds: quieto ? 0 : 700),
            curve: Curves.easeInOut,
            alignment: FractionalOffset(
              _giroDelBrazo.dx / _brazo.width,
              _giroDelBrazo.dy / _brazo.height,
            ),
            child: foto('brazo', color: color),
          );
          Widget enBrazo(Offset corrido, Widget hijo) => Positioned(
            left: (_pivote.dx - _giroDelBrazo.dx + corrido.dx) * u,
            top: (_pivote.dy - _giroDelBrazo.dy + corrido.dy) * u,
            width: _brazo.width * u,
            height: _brazo.height * u,
            child: IgnorePointer(child: hijo),
          );
          final corrida = (pista.velocidad - 1) / _rango * _recorrido;
          // Alcanza para un dedo aunque la tornamesa sea chica.
          final dedo = max(48.0, 0.75 * u);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: foto('tornamesa')),
              Positioned(
                left: (_eje.dx - _radio) * u,
                top: (_eje.dy - _radio) * u,
                child: _Disco(
                  pista: pista,
                  suena: suena,
                  radio: _radio * u,
                  alAgarrar: alAgarrar,
                  alGirar: alGirar,
                  alSoltar: alSoltar,
                ),
              ),
              enBrazo(
                const Offset(0.05, 0.08),
                brazo(color: const Color(0x73000000)),
              ),
              enBrazo(Offset.zero, brazo()),
              for (final (signo, y) in const [('+', 1.62), ('\u2212', 3.36)])
                Positioned(
                  left: (_ranura.dx - 0.2) * u,
                  top: (y - 0.13) * u,
                  width: 0.4 * u,
                  height: 0.26 * u,
                  child: ExcludeSemantics(
                    child: FittedBox(
                      child: Text(
                        signo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          height: 1,
                          color: Color(0xFFC9CDD2),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: (_ranura.dx - _perilla.width / 2) * u,
                top: (_ranura.dy - corrida - _perilla.height / 2) * u,
                width: _perilla.width * u,
                height: _perilla.height * u,
                child: IgnorePointer(child: foto('perilla')),
              ),
              if (alCambiarVelocidad != null)
                Positioned(
                  left: min(_ranura.dx * u - dedo / 2, caja.maxWidth - dedo),
                  top: (_ranura.dy - _recorrido - _perilla.height) * u,
                  width: dedo,
                  child: _control(u),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// El vinilo de una pista, sin la tornamesa.
class Vinilo extends StatelessWidget {
  const Vinilo({
    super.key,
    required this.pista,
    required this.suena,
    required this.lado,
    this.alAgarrar,
    this.alGirar,
    this.alSoltar,
  });

  final Pista pista;
  final bool suena;
  final double lado;
  final VoidCallback? alAgarrar;
  final ValueChanged<double>? alGirar;
  final VoidCallback? alSoltar;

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
        child: _Disco(
          pista: pista,
          suena: suena,
          radio: lado / 2,
          alAgarrar: alAgarrar,
          alGirar: alGirar,
          alSoltar: alSoltar,
        ),
      ),
    ),
  );
}

/// Lo que gira: la etiqueta o, si la pista es un video, todo el vinilo con su
/// miniatura. La luz en los surcos se queda quieta.
class _Disco extends StatefulWidget {
  const _Disco({
    required this.pista,
    required this.suena,
    required this.radio,
    this.alAgarrar,
    this.alGirar,
    this.alSoltar,
  });

  final Pista pista;
  final bool suena;
  final double radio;
  final VoidCallback? alAgarrar;
  final ValueChanged<double>? alGirar;
  final VoidCallback? alSoltar;

  @override
  State<_Disco> createState() => _DiscoState();
}

class _DiscoState extends State<_Disco> with SingleTickerProviderStateMixin {
  late final _vuelta = AnimationController(vsync: this);

  /// El dedo que tiene el vinilo, dónde va y cuánto lo ha girado, en vueltas.
  int? _dedo;
  var _angulo = 0.0;
  var _girado = 0.0;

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
    if (_dedo != null && !widget.suena) _soltar();
    final gira =
        widget.suena &&
        _dedo == null &&
        !MediaQuery.disableAnimationsOf(context);
    final dura = Duration(
      microseconds: (_vueltaALaVista * 1e6 / widget.pista.velocidad).round(),
    );
    if (gira == _vuelta.isAnimating && dura == _vuelta.duration) return;
    _vuelta.duration = dura;
    gira ? _vuelta.repeat() : _vuelta.stop();
  }

  double _anguloDe(PointerEvent e) =>
      (e.localPosition - Offset(widget.radio, widget.radio)).direction;

  void _agarrar(PointerDownEvent e) {
    if (_dedo != null) return;
    _dedo = e.pointer;
    _angulo = _anguloDe(e);
    _girado = 0;
    _vuelta.stop();
    widget.alAgarrar!();
  }

  void _arrastrar(PointerMoveEvent e) {
    if (e.pointer != _dedo) return;
    final ahora = _anguloDe(e);
    // El camino corto, también al pasar de un lado al otro del cero.
    final d = (ahora - _angulo + 3 * pi) % (2 * pi) - pi;
    _angulo = ahora;
    _girado += d / (2 * pi);
    _vuelta.value = (_vuelta.value + d / (2 * pi)) % 1;
    widget.alGirar?.call(_girado * _pistaPorVuelta);
  }

  void _soltar() {
    _dedo = null;
    widget.alSoltar?.call();
  }

  void _levantar(PointerEvent e) {
    if (e.pointer != _dedo) return;
    _soltar();
    _girar();
  }

  @override
  void dispose() {
    if (_dedo != null) _soltar();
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
    final disco = SizedBox.square(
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
    if (!widget.suena || widget.alAgarrar == null) {
      return ExcludeSemantics(child: disco);
    }
    return ExcludeSemantics(
      child: ClipOval(
        child: MouseRegion(
          cursor: _dedo == null
              ? SystemMouseCursors.grab
              : SystemMouseCursors.grabbing,
          // Se queda con el dedo desde que toca: si no, la página se desplaza.
          child: RawGestureDetector(
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            excludeFromSemantics: true,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _agarrar,
              onPointerMove: _arrastrar,
              onPointerUp: _levantar,
              onPointerCancel: _levantar,
              child: disco,
            ),
          ),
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

  /// El papel de cada pista de la app, en su orden. Se van repitiendo.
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
    final lugar = Pista.values.indexWhere((p) => p.id == pista.id);
    final papel = lugar < 0
        ? Colores.de(context).acento
        : _papeles[lugar % _papeles.length];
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

/// El reproductor de YouTube como la carátula del disco, con el vinilo asomado
/// por detrás. YouTube exige que se vea mientras suena, de 200 por 200 como
/// mínimo y sin nada encima: más chico o dentro del vinilo no se puede. No cambia
/// de lugar en el árbol, porque moverlo lo haría partir de nuevo.
class Caratula extends StatelessWidget {
  const Caratula({
    super.key,
    required this.pista,
    required this.suena,
    required this.conVinilo,
    required this.video,
    this.alAgarrar,
    this.alGirar,
    this.alSoltar,
  });

  final Pista pista;
  final bool suena;

  /// Falso si la tornamesa ya se ve en otra parte: ahí va una explicación.
  final bool conVinilo;
  final Widget video;
  final VoidCallback? alAgarrar;
  final ValueChanged<double>? alGirar;
  final VoidCallback? alSoltar;

  static const _lado = 202.0;
  static const _disco = 186.0;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return LayoutBuilder(
      builder: (context, caja) {
        final asoma = min(_disco * 0.8, caja.maxWidth - _lado - 16);
        return SizedBox(
          height: _lado,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: _lado, child: video),
              if (conVinilo)
                ClipRect(
                  child: SizedBox(
                    width: asoma,
                    child: OverflowBox(
                      maxWidth: _disco,
                      alignment: Alignment.centerRight,
                      child: Vinilo(
                        pista: pista,
                        suena: suena,
                        lado: _disco,
                        alAgarrar: alAgarrar,
                        alGirar: alGirar,
                        alSoltar: alSoltar,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: min(260, caja.maxWidth - _lado),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'YouTube exige que su video se vea mientras suena. Para '
                    'usar solo el vinilo, carga la pista como archivo.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: c.apagada,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
