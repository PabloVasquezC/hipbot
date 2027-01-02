import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Hacia dónde tiene la cabeza un personaje, en radianes. En cero es su foto.
@immutable
class Pose {
  const Pose({this.baja = 0, this.gira = 0, this.ladea = 0});

  /// Con el mentón hacia el pecho.
  final double baja;

  /// Hacia un lado, como quien dice que no.
  final double gira;

  /// Hacia un hombro.
  final double ladea;

  @override
  bool operator ==(Object other) =>
      other is Pose &&
      other.baja == baja &&
      other.gira == gira &&
      other.ladea == ladea;

  @override
  int get hashCode => Object.hash(baja, gira, ladea);
}

/// Cuánto baja la cabeza, de 0 a 1, en cada parte del golpe [t]: llega abajo
/// justo cuando suena, y sube entre uno y otro.
double cabeceo(double t) => pow((1 + cos(2 * pi * t)) / 2, 1.4).toDouble();

/// El tamaño de las imágenes de los personajes. Todas tienen el mismo encuadre.
const _ancho = 900.0, _alto = 923.0;

/// El cuello, donde se dobla la cabeza.
const _cuello = Offset(450, 530);

/// Hasta aquí es todo cabeza; desde [_pecho] para abajo nada se mueve.
const _menton = 490.0, _pecho = 640.0;

/// A dónde va el punto ([x], [y]) de la imagen con la cabeza en esa [pose].
Offset mover(double x, double y, Pose pose) {
  if (y >= _pecho) return Offset(x, y);
  // El relieve aproximado de la cabeza: la nariz adelante, los bordes atrás.
  final lejos = pow((x - 450) / 250, 2) + pow((y - 290) / 300, 2);
  final z = 200 * max(0.0, 1 - lejos);
  final dx = x - _cuello.dx, dy = y - _cuello.dy;

  final (sb, cb) = (sin(pose.baja), cos(pose.baja));
  final (sg, cg) = (sin(pose.gira), cos(pose.gira));
  final (sl, cl) = (sin(pose.ladea), cos(pose.ladea));
  final x1 = dx * cg + z * sg, z1 = z * cg - dx * sg;
  final y2 = dy * cb + z1 * sb, z2 = z1 * cb - dy * sb;
  // Lo que se acerca a la cámara se agranda.
  final cerca = (_lejania - z) / (_lejania - z2);
  final x3 = (x1 * cl - y2 * sl) * cerca, y3 = (x1 * sl + y2 * cl) * cerca;

  // El cuello reparte el movimiento entre la cabeza y el pecho.
  final baja = ((y - _menton) / (_pecho - _menton)).clamp(0.0, 1.0);
  final peso = 1 - baja * baja * (3 - 2 * baja);
  return Offset(x + (x3 - dx) * peso, y + (y3 - dy) * peso);
}

const _lejania = 2200.0;

/// Un personaje de cuerpo quieto que solo mueve la cabeza: la imagen va sobre
/// una malla que se dobla en el cuello.
class Figura extends StatefulWidget {
  const Figura(
    this.imagen, {
    super.key,
    required this.alto,
    required this.movimiento,
    required this.pose,
    this.boca,
    this.abre,
    this.tinte,
    this.microfono = false,
  });

  final String imagen;
  final double alto;

  /// Avisa cuando cambian [pose] o [abre].
  final Listenable movimiento;
  final Pose Function() pose;

  /// La imagen de la boca abierta, y cuánto se ve, de 0 a 1.
  final String? boca;
  final double Function()? abre;

  /// Multiplica los colores.
  final Color? tinte;

  /// Hay un micrófono delante, que no se mueve con la cabeza.
  final bool microfono;

  @override
  State<Figura> createState() => _FiguraState();
}

class _FiguraState extends State<Figura> {
  final _cuerpo = _Foto();
  final _boca = _Foto();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cargar();
  }

  @override
  void didUpdateWidget(Figura anterior) {
    super.didUpdateWidget(anterior);
    _cargar();
  }

  void _cargar() {
    void listo() {
      if (mounted) setState(() {});
    }

    final como = createLocalImageConfiguration(context);
    _cuerpo.cargar(widget.imagen, como, listo);
    _boca.cargar(widget.boca, como, listo);
  }

  @override
  void dispose() {
    _cuerpo.soltar();
    _boca.soltar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(widget.alto * _ancho / _alto, widget.alto),
    painter: _PintorFigura(
      cuerpo: _cuerpo.imagen,
      boca: _boca.imagen,
      pose: widget.pose,
      abre: widget.abre,
      tinte: widget.tinte,
      microfono: widget.microfono,
      movimiento: widget.movimiento,
    ),
  );
}

/// Una imagen de la app, lista para pintar.
class _Foto {
  ui.Image? get imagen => _info?.image;

  String? _nombre;
  ImageInfo? _info;
  ImageStream? _canal;
  late ImageStreamListener _oyente;

  void cargar(String? nombre, ImageConfiguration como, VoidCallback listo) {
    if (nombre == _nombre) return;
    soltar();
    _nombre = nombre;
    if (nombre == null) return;
    _oyente = ImageStreamListener((info, inmediata) {
      _info?.dispose();
      _info = info;
      if (!inmediata) listo();
    });
    _canal = AssetImage(nombre).resolve(como)..addListener(_oyente);
  }

  void soltar() {
    _canal?.removeListener(_oyente);
    _info?.dispose();
    _canal = _info = _nombre = null;
  }
}

class _PintorFigura extends CustomPainter {
  _PintorFigura({
    required this.cuerpo,
    required this.boca,
    required this.pose,
    required this.abre,
    required this.tinte,
    required this.microfono,
    required Listenable movimiento,
  }) : super(repaint: movimiento);

  final ui.Image? cuerpo;
  final ui.Image? boca;
  final Pose Function() pose;
  final double Function()? abre;
  final Color? tinte;
  final bool microfono;

  static const _columnas = 20, _filas = 24;

  /// Los puntos de la malla sobre la imagen: parejos hasta el pecho y, abajo,
  /// una sola fila hasta el borde.
  static final _puntos = [
    for (var f = 0; f <= _filas + 1; f++)
      for (var c = 0; c <= _columnas; c++)
        Offset(
          c * _ancho / _columnas,
          f > _filas ? _alto : f * _pecho / _filas,
        ),
  ];

  static final _triangulos = Uint16List.fromList([
    for (var f = 0; f <= _filas; f++)
      for (var c = 0; c < _columnas; c++)
        for (final (i, j) in const [
          (0, 0), (0, 1), (1, 0), //
          (0, 1), (1, 1), (1, 0),
        ])
          (f + i) * (_columnas + 1) + c + j,
  ]);

  static Float32List _lista(Iterable<Offset> puntos) => Float32List.fromList([
    for (final p in puntos) ...[p.dx, p.dy],
  ]);

  static final _enLaImagen = _lista(_puntos);

  /// La silueta del micrófono, la misma en todos.
  static final _micro = Path()
    ..addPolygon(const [
      Offset(508, 545),
      Offset(511, 522),
      Offset(528, 508),
      Offset(552, 505),
      Offset(574, 514),
      Offset(588, 532),
      Offset(612, 590),
      Offset(616, 620),
      Offset(630, 660),
      Offset(560, 660),
      Offset(524, 606),
    ], true);

  @override
  void paint(Canvas canvas, Size size) {
    final cuerpo = this.cuerpo;
    if (cuerpo == null) return;
    canvas.scale(size.width / _ancho, size.height / _alto);
    final p = pose();
    final malla = ui.Vertices.raw(
      VertexMode.triangles,
      _lista(_puntos.map((q) => mover(q.dx, q.dy, p))),
      textureCoordinates: _enLaImagen,
      indices: _triangulos,
    );
    // Con `dst`, Android y iPhone cierran la app al dibujar una malla sin
    // colores propios. En la web los dos modos se ven igual.
    canvas.drawVertices(malla, BlendMode.src, _pincel(cuerpo));
    final boca = this.boca;
    final abierta = abre?.call() ?? 0;
    if (boca != null && abierta > 0) {
      canvas.drawVertices(
        malla,
        BlendMode.src,
        _pincel(boca)..color = Color.fromRGBO(0, 0, 0, abierta),
      );
    }
    malla.dispose();
    if (microfono) {
      canvas
        ..clipPath(_micro)
        ..drawRect(const Rect.fromLTWH(0, 0, _ancho, _alto), _pincel(cuerpo));
    }
  }

  Paint _pincel(ui.Image imagen) {
    final pincel = Paint()
      ..shader = ImageShader(
        imagen,
        TileMode.clamp,
        TileMode.clamp,
        (Matrix4.identity()..scaleByDouble(
              _ancho / imagen.width,
              _alto / imagen.height,
              1,
              1,
            ))
            .storage,
        filterQuality: FilterQuality.medium,
      );
    if (tinte case final tinte?) {
      pincel.colorFilter = ColorFilter.mode(tinte, BlendMode.modulate);
    }
    return pincel;
  }

  @override
  bool shouldRepaint(_PintorFigura otro) =>
      otro.cuerpo != cuerpo ||
      otro.boca != boca ||
      otro.tinte != tinte ||
      otro.microfono != microfono;
}
