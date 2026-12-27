import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../pantallas/ajustar_pista.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/tempo.dart';
import '../voz/voz.dart';
import 'pagina.dart';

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
    this.elegirArchivo = _elegirArchivo,
  });

  final Perfil perfil;
  final Voz voz;
  final ValueChanged<Pista> alElegir;

  /// Avisa que se abre, y que se cierra, la pantalla que ajusta una pista.
  final ValueChanged<bool> alAjustar;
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

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final letra = TextStyle(fontSize: 16, color: c.tinta);
    return ListenableBuilder(
      listenable: _perfil,
      builder: (context, _) {
        final elegida = _perfil.pista;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in [...Pista.values, ..._perfil.pistas])
                  _ficha(c, p),
              ],
            ),
            Wrap(
              spacing: 4,
              children: [
                if (elegida.propia)
                  TextButton(
                    onPressed: () => _ajustar(elegida),
                    style: botonTexto(c),
                    child: const Text('Ajustar o borrar esta pista'),
                  ),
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
