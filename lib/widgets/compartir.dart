import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../imagen/entrega.dart';
import '../imagen/lamina.dart';
import '../tema.dart';
import 'lista_de_lineas.dart';
import 'pagina.dart';

/// Abre la lámina de una letra para compartirla o descargarla.
class Compartir extends StatelessWidget {
  const Compartir(
    this.lamina, {
    super.key,
    this.soloIcono = false,
    this.entera = false,
  });

  /// Se arma al tocar el botón.
  final Lamina Function() lamina;
  final bool soloIcono;

  /// Muestra la imagen de una vez, sin preguntar antes qué líneas van.
  final bool entera;

  void _abrir(BuildContext context) {
    final hecha = lamina();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colores.de(context).tarjeta,
      builder: (_) => _Hoja(hecha, entera: entera),
    );
  }

  @override
  Widget build(BuildContext context) => soloIcono
      ? IconButton(
          onPressed: () => _abrir(context),
          tooltip: 'Compartir imagen',
          color: Colores.de(context).tinta,
          icon: const Icon(Icons.ios_share),
        )
      : TextButton(
          onPressed: () => _abrir(context),
          style: botonTexto(Colores.de(context))
              .copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero)),
          child: const Text('Compartir imagen'),
        );
}

class _Hoja extends StatefulWidget {
  const _Hoja(this.lamina, {required this.entera});

  final Lamina lamina;
  final bool entera;

  @override
  State<_Hoja> createState() => _HojaState();
}

enum _Salida { instagram, compartir, descargar }

class _HojaState extends State<_Hoja> {
  final _dibujo = GlobalKey();

  late final _lineas = [for (final e in widget.lamina.estrofas) ...e.lineas];
  late final Map<int, String> _voces = () {
    final voces = <int, String>{};
    var van = 0;
    for (final e in widget.lamina.estrofas) {
      if (e.quien case final quien?) voces[van] = quien;
      van += e.lineas.length;
    }
    return voces;
  }();

  // Un verso y su respuesta son una rima: no hay nada que elegir.
  late var _eligiendo = !widget.entera && _lineas.length > 2;
  late final Set<int> _elegidas = {
    if (!_eligiendo) ...Iterable.generate(_lineas.length),
  };
  late Lamina _lamina = widget.lamina;

  /// La imagen ya hecha, para entregarla en el mismo toque: Safari no abre el
  /// menú de compartir si antes hay que esperarla.
  Uint8List? _png;
  Object? _pedido;
  var _ocupado = false;
  String? _aviso;

  @override
  void initState() {
    super.initState();
    if (!_eligiendo) _preparar();
  }

  void _verImagen() {
    setState(() {
      _lamina = _elegidas.length == _lineas.length
          ? widget.lamina
          : widget.lamina.solo(_elegidas);
      _eligiendo = false;
      _aviso = null;
    });
    _preparar();
  }

  Future<void> _preparar() async {
    final pedido = _pedido = Object();
    _png = null;
    try {
      // Que el dibujo esté completo: con su fondo, y con las letras que el
      // navegador baja aparte, como los emojis.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await precacheImage(const AssetImage('assets/escena/humo.webp'), context);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted || pedido != _pedido || _eligiendo) return;
      await WidgetsBinding.instance.endOfFrame;
      final png = await _dibujar();
      if (mounted && pedido == _pedido) setState(() => _png = png);
    } catch (e) {
      debugPrint('La imagen no se pudo dibujar: $e');
      if (mounted && pedido == _pedido) {
        setState(
          () =>
              _aviso = 'No se pudo crear la imagen. Cierra y prueba otra vez.',
        );
      }
    }
  }

  /// La misma lámina que se está viendo, a tamaño completo.
  Future<Uint8List> _dibujar() async {
    final caja =
        _dibujo.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final imagen = await caja.toImage(
      pixelRatio: min(1, Lamina.altoMaximo / caja.size.height),
    );
    try {
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      return datos!.buffer.asUint8List();
    } finally {
      imagen.dispose();
    }
  }

  Future<void> _entregar(_Salida salida) async {
    final png = _png!;
    final hoja = context.findRenderObject()! as RenderBox;
    final origen = hoja.localToGlobal(Offset.zero) & hoja.size;
    final nombre = 'hipbot-${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    String? aviso;
    try {
      switch (salida) {
        case _Salida.instagram:
          aviso = await publicarEnInstagram(png, nombre, origen);
        case _Salida.compartir:
          await compartir(png, nombre, origen);
        case _Salida.descargar:
          await descargar(png, nombre);
          aviso = destino;
      }
    } catch (e) {
      debugPrint('La imagen no salió: $e');
      aviso = salida == _Salida.descargar
          ? 'No se pudo guardar. Revisa si la app tiene permiso y prueba '
                'otra vez.'
          : 'No se pudo compartir. Prueba a descargarla.';
    }
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _aviso = aviso;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return SafeArea(top: false, child: _eligiendo ? _lista(c) : _imagen(c));
  }

  Widget _lista(Colores c) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text('¿Qué líneas compartes?', style: titular(c.tinta, 20)),
      ),
      Flexible(
        child: ListaDeLineas(
          _lineas,
          voces: _voces,
          elegidas: _elegidas,
          alTocar: (i) =>
              setState(() => _elegidas.remove(i) || _elegidas.add(i)),
          alTocarTodas: () => setState(
            () => _elegidas.length == _lineas.length
                ? _elegidas.clear()
                : _elegidas.addAll(Iterable.generate(_lineas.length)),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: FilledButton(
          onPressed: _elegidas.isEmpty ? null : _verImagen,
          style: botonLleno(c),
          child: Text(
            _elegidas.isEmpty ? 'Elige al menos una' : 'Ver la imagen',
          ),
        ),
      ),
    ],
  );

  Widget _imagen(Colores c) {
    VoidCallback? tocar(_Salida salida) =>
        _ocupado || _png == null ? null : () => _entregar(salida);
    final principal = instagramDirecto
        ? _Salida.instagram
        : puedeCompartir
        ? _Salida.compartir
        : _Salida.descargar;
    final texto =
        _aviso ??
        (principal == _Salida.compartir
            ? 'Para publicarla, elige Instagram en el menú que se abre.'
            : null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SingleChildScrollView(
                    child: FittedBox(
                      fit: BoxFit.fitWidth,
                      child: RepaintBoundary(key: _dibujo, child: _lamina),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (texto != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  texto,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: c.tinta),
                ),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: tocar(principal),
            style: botonLleno(c),
            child: Text(switch (principal) {
              _Salida.instagram => 'Publicar en Instagram',
              _Salida.compartir => 'Compartir',
              _Salida.descargar => 'Descargar',
            }),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              if (puedeCompartir && principal != _Salida.compartir)
                TextButton(
                  onPressed: tocar(_Salida.compartir),
                  style: botonTexto(c),
                  child: const Text('Compartir'),
                ),
              if (principal != _Salida.descargar)
                TextButton(
                  onPressed: tocar(_Salida.descargar),
                  style: botonTexto(c),
                  child: const Text('Descargar'),
                ),
              if (_lineas.length > 1)
                TextButton(
                  onPressed: _ocupado
                      ? null
                      : () => setState(() {
                          _eligiendo = true;
                          _aviso = null;
                        }),
                  style: botonTexto(c),
                  child: const Text('Elegir líneas'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
