import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../pantallas/ajustar_pista.dart';
import '../pantallas/creditos.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/tempo.dart';
import '../voz/voz.dart';
import 'pagina.dart';
import 'tornamesa.dart';

/// Elige un archivo de audio. Null si el usuario se arrepiente.
Future<(String, Uint8List)?> _elegirArchivo() async {
  final archivo = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Audio',
        mimeTypes: ['audio/*'],
        webWildCards: ['audio/*'],
        uniformTypeIdentifiers: ['public.audio'],
      ),
    ],
  );
  if (archivo == null) return null;
  return (archivo.name, await archivo.readAsBytes());
}

/// Un archivo más grande que esto no es una pista.
const _pesoMaximo = 80 * 1024 * 1024;

/// Las pistas para batallar: las de la app, las del usuario y cómo sumar otra.
class SelectorDePistas extends StatefulWidget {
  const SelectorDePistas({
    super.key,
    required this.perfil,
    required this.voz,
    required this.alElegir,
    required this.alAjustar,
    required this.suena,
    required this.alAlternar,
    this.conTornamesa = false,
    this.alCambiarVelocidad,
    this.elegirArchivo = _elegirArchivo,
  });

  final Perfil perfil;
  final Voz voz;
  final ValueChanged<Pista> alElegir;

  /// Avisa que se abre, y que se cierra, la pantalla que ajusta una pista.
  final ValueChanged<bool> alAjustar;

  /// Si la pista elegida está sonando, y cómo ponerla o pararla.
  final bool suena;
  final VoidCallback alAlternar;

  /// Muestra la pista en la tornamesa. Solo para quien hace de DJ.
  final bool conTornamesa;

  /// Recibe la pista elegida a otra velocidad. Solo se usa con la tornamesa.
  final ValueChanged<Pista>? alCambiarVelocidad;
  final Future<(String, Uint8List)?> Function() elegirArchivo;

  @override
  State<SelectorDePistas> createState() => _SelectorDePistasState();
}

class _SelectorDePistasState extends State<SelectorDePistas> {
  final _link = TextEditingController();
  var _pideLink = false;
  var _leyendo = false;
  String? _aviso;

  Perfil get _perfil => widget.perfil;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  static String _idNuevo() => 'propia-${DateTime.now().microsecondsSinceEpoch}';

  Future<void> _cargarArchivo() async {
    setState(() => _aviso = null);
    final (String, Uint8List)? elegido;
    try {
      elegido = await widget.elegirArchivo();
    } catch (e) {
      debugPrint('No se pudo elegir el archivo: $e');
      if (mounted) setState(() => _aviso = 'No pude abrir ese archivo.');
      return;
    }
    if (elegido == null || !mounted) return;
    final (archivo, bytes) = elegido;
    if (bytes.length > _pesoMaximo) {
      setState(() => _aviso = 'Ese archivo pesa demasiado. Prueba con un MP3.');
      return;
    }
    setState(() => _leyendo = true);
    final huella = await widget.voz.leerPista(bytes);
    final tempo = huella == null ? null : await detectarTempo(huella);
    // En los teléfonos no se puede oír el archivo, pero sí tocarlo.
    final ilegible = huella == null && widget.voz.puedeMarcarGolpes;
    final id = _idNuevo();
    if (!ilegible) await widget.voz.guardarPista(id, bytes);
    if (!mounted) return;
    setState(() {
      _leyendo = false;
      if (ilegible) {
        _aviso = 'No pude leer ese archivo. Prueba con un MP3, M4A o WAV.';
      }
    });
    if (ilegible) return;
    await _ajustar(
      Pista.propia(
        id: id,
        nombre: archivo.replaceFirst(RegExp(r'\.\w{2,4}$'), ''),
        bpm: tempo?.bpm ?? 90,
        primerGolpe: tempo?.primerGolpe ?? 0,
        fin: huella?.termina,
        // Las de la app suenan a 0,23. Lo muy bajo no se sube hasta el ruido.
        nivel: huella == null || huella.nivel <= 0
            ? 1
            : (0.23 / huella.nivel).clamp(0.3, 2.5),
      ),
      huella: huella,
      nueva: true,
      seguro: tempo?.seguro ?? false,
    );
  }

  Future<void> _usarLink() async {
    final video = videoDe(_link.text);
    if (video == null) {
      setState(() => _aviso = 'Ese no parece un link de un video de YouTube.');
      return;
    }
    setState(() {
      _aviso = null;
      _pideLink = false;
    });
    _link.clear();
    for (final p in _perfil.pistas) {
      // Ya tiene su pulso marcado.
      if (p.youtube == video) return widget.alElegir(p);
    }
    await _ajustar(
      Pista.propia(
        id: _idNuevo(),
        nombre: 'Pista de YouTube',
        bpm: 90,
        youtube: video,
      ),
      nueva: true,
      seguro: false,
    );
  }

  Future<void> _ajustar(
    Pista pista, {
    Huella? huella,
    bool nueva = false,
    bool seguro = true,
  }) async {
    // Se ajusta la grabación como es.
    pista = pista.aVelocidad(1);
    widget.alAjustar(true);
    final acento = Colores.de(context).acento;
    final ajuste = await Navigator.of(context).push(
      MaterialPageRoute<Ajuste>(
        builder: (_) => ConAcento(
          acento,
          child: AjustarPista(
            pista: pista,
            voz: widget.voz,
            huella: huella,
            nueva: nueva,
            seguro: seguro,
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (ajuste?.pista case final lista?) {
      _perfil.guardarPista(lista);
    } else if (ajuste != null) {
      _perfil.quitarPista(pista.id);
    }
    // También se va el archivo de una pista que no se quiso guardar.
    unawaited(
      widget.voz.conservarPistas({for (final p in _perfil.pistas) p.id}),
    );
    widget.alAjustar(false);
    if (ajuste?.pista case final lista?) widget.alElegir(lista);
  }

  void _borrar(Pista p) {
    // Avisar que se ajusta apaga la pista, que puede ser esta.
    final puesta = p.id == _perfil.pista.id;
    if (puesta) widget.alAjustar(true);
    // El archivo se queda hasta que la app se abra otra vez, por si se deshace.
    final deshacer = _perfil.quitarPista(p.id);
    if (puesta) widget.alAjustar(false);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Pista borrada'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(label: 'Deshacer', onPressed: deshacer),
        ),
      );
  }

  /// Las de la app, por velocidad: es lo que decide cómo se rapea encima.
  static final _grupos = {
    'Lentas': Pista.reales.where((p) => p.bpm < 78),
    'Medias': Pista.reales.where((p) => p.bpm >= 78 && p.bpm < 90),
    'Rápidas': Pista.reales.where((p) => p.bpm >= 90),
    'Hechas por Hipbot': Pista.nuestras,
  };

  void _verCreditos() {
    final acento = Colores.de(context).acento;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConAcento(acento, child: const Creditos()),
        ),
      ),
    );
  }

  Widget _ficha(Colores c, Pista p) {
    final elegida = p.id == _perfil.pista.id;
    return ChoiceChip(
      label: Text(p.nombre, overflow: TextOverflow.ellipsis),
      selected: elegida,
      onSelected: (_) => widget.alElegir(p),
      showCheckmark: false,
      backgroundColor: c.fondo,
      selectedColor: c.acento,
      side: BorderSide(color: elegida ? c.acento : c.borde),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      labelStyle: TextStyle(
        fontFamily: 'Barlow',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: elegida ? c.sobreAcento : c.tinta,
      ),
    );
  }

  /// El nombre de la pista elegida y cómo oírla.
  Widget _nombre(Colores c, Pista p) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              p.nombre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: titular(c.tinta, 21),
            ),
            Text(_detalle(p), style: TextStyle(fontSize: 15, color: c.apagada)),
          ],
        ),
      ),
      const SizedBox(width: 12),
      FilledButton.icon(
        onPressed: widget.alAlternar,
        style: botonLleno(c),
        icon: Icon(widget.suena ? Icons.stop : Icons.play_arrow),
        label: Text(widget.suena ? 'Parar' : 'Oír'),
      ),
    ],
  );

  /// La pista elegida en la tornamesa.
  Widget _tornamesa(Colores c, Pista p) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 330),
      child: Column(
        children: [
          GestureDetector(
            // Sonando, tocar el vinilo es agarrarlo.
            onTap: widget.suena ? null : widget.alAlternar,
            excludeFromSemantics: true,
            child: Tornamesa(
              pista: p,
              suena: widget.suena,
              alAgarrar: widget.voz.puedeScratchear ? widget.voz.agarrar : null,
              alGirar: widget.voz.girar,
              alSoltar: widget.voz.soltar,
              alCambiarVelocidad: switch (widget.alCambiarVelocidad) {
                null => null,
                final cambiar => (v) => cambiar(p.aVelocidad(v)),
              },
            ),
          ),
          const SizedBox(height: 10),
          _nombre(c, p),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _ayuda(p),
              style: TextStyle(fontSize: 14, height: 1.35, color: c.apagada),
            ),
          ),
          if (p.velocidad != 1)
            if (widget.alCambiarVelocidad case final cambiar?)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => cambiar(p.aVelocidad(1)),
                  style: botonTexto(c),
                  child: const Text('Volver a la velocidad normal'),
                ),
              ),
        ],
      ),
    ),
  );

  /// Qué se puede hacer con las manos.
  String _ayuda(Pista p) {
    if (!widget.voz.puedeScratchear) {
      return 'Mueve la perilla para cambiar la velocidad.';
    }
    if (p.youtube == null) {
      return 'Mueve la perilla para cambiar la velocidad. Mientras suena, '
          'arrastra el vinilo para scratchear.';
    }
    return 'YouTube solo deja tres velocidades y no deja tocar su audio: al '
        'arrastrar el vinilo scratcheas una voz de Hipbot sobre el video.';
  }

  static String _detalle(Pista p) {
    final tempo = '${p.tempo.round()} golpes por minuto';
    if (p.youtube != null) return 'YouTube, $tempo';
    return switch (p.credito) {
      null => tempo,
      final credito => 'De ${credito.autor}, $tempo',
    };
  }

  Widget _guardada(Colores c, Pista p) {
    final elegida = p.id == _perfil.pista.id;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: c.tarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: elegida ? c.acento : c.borde),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                selected: elegida,
                child: InkWell(
                  onTap: () => widget.alElegir(p),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Vinilo(
                          pista: p,
                          suena: elegida && widget.suena,
                          lado: 52,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.nombre,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.25,
                                  fontWeight: FontWeight.w600,
                                  color: c.tinta,
                                ),
                              ),
                              Text(
                                p.youtube == null ? 'Archivo tuyo' : 'YouTube',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: c.apagada,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () => _ajustar(p),
              color: c.tinta,
              tooltip: 'Ajustar ${p.nombre}',
              icon: const Icon(Icons.tune),
            ),
            IconButton(
              onPressed: () => _borrar(p),
              color: c.tinta,
              tooltip: 'Borrar ${p.nombre}',
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final letra = TextStyle(fontSize: 16, color: c.tinta);
    return ListenableBuilder(
      listenable: _perfil,
      builder: (context, _) {
        final guardadas = _perfil.pistas.reversed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            (widget.conTornamesa ? _tornamesa : _nombre)(c, _perfil.pista),
            for (final MapEntry(key: grupo, value: pistas)
                in _grupos.entries) ...[
              const SizedBox(height: 16),
              Text(grupo, style: letra.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final p in pistas) _ficha(c, p)],
              ),
            ],
            if (guardadas.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Tus pistas guardadas',
                style: letra.copyWith(fontWeight: FontWeight.w600),
              ),
              for (final p in guardadas) _guardada(c, p),
              const SizedBox(height: 8),
            ],
            Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: _leyendo ? null : _cargarArchivo,
                  style: botonTexto(c),
                  child: Text(
                    _leyendo ? 'Buscando el ritmo…' : 'Cargar una pista mía',
                  ),
                ),
                if (widget.voz.puedeYoutube)
                  TextButton(
                    onPressed: () => setState(() {
                      _pideLink = !_pideLink;
                      _aviso = null;
                    }),
                    style: botonTexto(c),
                    child: const Text('Usar un link de YouTube'),
                  ),
                TextButton(
                  onPressed: _verCreditos,
                  style: botonTexto(c),
                  child: const Text('Créditos de las pistas'),
                ),
              ],
            ),
            if (_pideLink)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _link,
                        autofocus: true,
                        keyboardType: TextInputType.url,
                        style: letra,
                        decoration: decorarCampo(c, etiqueta: 'Link del video'),
                        onSubmitted: (_) => _usarLink(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _usarLink,
                      style: botonLleno(c),
                      child: const Text('Usar'),
                    ),
                  ],
                ),
              ),
            if (_pideLink)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableText(
                  'Suena en el reproductor de YouTube, que queda a la vista, '
                  'con sus condiciones: youtube.com/t/terms',
                  style: letra,
                ),
              ),
            if (_aviso case final aviso?)
              Semantics(
                liveRegion: true,
                child: Text(aviso, style: letra.copyWith(color: c.rima)),
              ),
          ],
        );
      },
    );
  }
}
