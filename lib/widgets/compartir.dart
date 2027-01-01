import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../imagen/entrega.dart';
import '../imagen/lamina.dart';
import '../tema.dart';
import 'pagina.dart';

/// Abre la lámina de una letra para compartirla o descargarla.
class Compartir extends StatelessWidget {
  const Compartir(this.lamina, {super.key, this.soloIcono = false});

  /// Se arma al tocar el botón.
  final Lamina Function() lamina;
  final bool soloIcono;

  void _abrir(BuildContext context) {
    final hecha = lamina();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colores.de(context).tarjeta,
      builder: (_) => _Hoja(hecha),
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
  const _Hoja(this.lamina);

  final Lamina lamina;

  @override
  State<_Hoja> createState() => _HojaState();
}

class _HojaState extends State<_Hoja> {
  final _dibujo = GlobalKey();
  var _ocupado = false;
  String? _aviso;

  /// La misma lámina que se está viendo, a tamaño completo.
  Future<Uint8List> _png() async {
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

  Future<void> _entregar({required bool descarga}) async {
    final hoja = context.findRenderObject()! as RenderBox;
    final origen = hoja.localToGlobal(Offset.zero) & hoja.size;
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    String? aviso;
    try {
      final png = await _png();
      final nombre = 'hipbot-${DateTime.now().millisecondsSinceEpoch}';
      if (descarga) {
        await descargar(png, nombre);
        aviso = destino;
      } else {
        await compartir(png, nombre, origen);
      }
    } catch (e) {
      debugPrint('La imagen no salió: $e');
      aviso = descarga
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
    final bajar = _ocupado ? null : () => _entregar(descarga: true);
    return SafeArea(
      top: false,
      child: Padding(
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
                        child: RepaintBoundary(
                          key: _dibujo,
                          child: widget.lamina,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_aviso case final aviso?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    aviso,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: c.tinta),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (puedeCompartir) ...[
              FilledButton(
                onPressed: _ocupado ? null : () => _entregar(descarga: false),
                style: botonLleno(c),
                child: const Text('Compartir'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: bajar,
                style: botonTexto(c),
                child: const Text('Descargar'),
              ),
            ] else
              FilledButton(
                onPressed: bajar,
                style: botonLleno(c),
                child: const Text('Descargar'),
              ),
          ],
        ),
      ),
    );
  }
}
