import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/tempo.dart';
import '../voz/voz.dart';
import '../widgets/pagina.dart';

/// Lo que se decidió al ajustar una pista: guardarla o borrarla.
class Ajuste {
  const Ajuste.guardar(Pista this.pista);
  const Ajuste.borrar() : pista = null;

  final Pista? pista;
}

/// Revisa el ritmo de una pista del usuario: se oye con baquetas, y si no
/// calzan se marca el pulso con toques o se corre de a poco.
class AjustarPista extends StatefulWidget {
  const AjustarPista({
    super.key,
    required this.pista,
    required this.voz,
    this.huella,
    this.nueva = false,
    this.seguro = true,
  });

  final Pista pista;
  final Voz voz;

  /// Lo que se oyó en el archivo, si se pudo leer.
  final Huella? huella;

  final bool nueva;

  /// Falso si el ritmo todavía hay que marcarlo.
  final bool seguro;

  @override
  State<AjustarPista> createState() => _AjustarPistaState();
}

class _AjustarPistaState extends State<AjustarPista>
    with SingleTickerProviderStateMixin {
  late var _pista = widget.pista;
  late var _seguro = widget.seguro;
  late final _nombre = TextEditingController(text: _pista.nombre);
  late final Ticker _reloj = createTicker((_) => _mirar());

  /// El golpe del compás que se oye, de 0 a 3.
  final _golpe = ValueNotifier<int?>(null);
  final _toques = <double>[];

  /// Las tandas de toques que ya se marcaron en otras partes del video.
  final _tandas = <List<double>>[];
  Timer? _finDeToques;
  var _suena = false;
  var _cargando = false;
  var _baquetas = true;
  String? _aviso;

  /// Ya se eligió qué hacer, y la pantalla se está yendo.
  var _cerrada = false;

  /// Fuera de la vista no suena nada.
  late final _ciclo = AppLifecycleListener(
    onHide: () {
      if (_suena || _cargando) _parar();
    },
  );

  Voz get _voz => widget.voz;
  bool get _esVideo => _pista.youtube != null;

  @override
  void initState() {
    super.initState();
    _ciclo;
    // Un video espera a que el usuario lo ponga: el navegador lo prefiere así.
    if (!_esVideo) unawaited(_sonar());
  }

  @override
  void dispose() {
    _finDeToques?.cancel();
    _ciclo.dispose();
    _reloj.dispose();
    _golpe.dispose();
    _nombre.dispose();
    super.dispose();
  }

  /// Calla al salir y no al desmontarse: para entonces la batalla ya puede
  /// estar tocando la pista.
  void _cerrar() {
    _finDeToques?.cancel();
    _parar();
    setState(() => _cerrada = true);
  }

  Future<void> _sonar() async {
    setState(() {
      _cargando = true;
      _aviso = null;
    });
    final sono = await _voz.sonarPista(_pista);
    if (!mounted || _cerrada) return;
    setState(() {
      _cargando = false;
      _suena = sono;
      if (!sono) {
        _aviso = _esVideo
            ? 'El video no partió. Toca el play del video y después '
                  '«Escuchar». Si dice que no está disponible, su dueño no '
                  'deja usarlo fuera de YouTube.'
            : 'No pude abrir esta pista. Prueba con otro archivo.';
      }
    });
    if (!sono) return;
    if (!_reloj.isActive) unawaited(_reloj.start());
    _marcar();
    _nombrarVideo();
  }

  /// El video dice cómo se llama cuando carga, y a veces trae el tempo.
  void _nombrarVideo() {
    final titulo = _voz.tituloDelVideo;
    if (titulo == null || titulo.isEmpty || !widget.nueva) return;
    if (_nombre.text == _pista.nombre) {
      _nombre.text = titulo;
      _pista = _pista.con(nombre: titulo);
    }
  }

  void _parar() {
    _tandas.clear();
    _voz
      ..marcarGolpes = false
      ..pararPista();
    _reloj.stop();
    _golpe.value = null;
    setState(() => _suena = false);
  }

  /// Las baquetas callan mientras se marca el pulso, para no estorbar.
  void _marcar() => _voz.marcarGolpes =
      _suena && _baquetas && _seguro && _finDeToques == null;

  void _mirar() {
    final van = _voz.avance;
    _golpe.value = van == null || !_seguro
        ? null
        : ((van - _pista.primerGolpe) % _pista.compas ~/ (_pista.compas / 4))
              .clamp(0, 3);
  }

  void _cambiar(Pista pista) {
    setState(() => _pista = pista);
    if (_suena) unawaited(_voz.sonarPista(pista));
    _marcar();
  }

  /// Corre los golpes de la pista [segundos].
  void _correr(double segundos) => _cambiar(
    _pista.con(primerGolpe: (_pista.primerGolpe + segundos) % _pista.compas),
  );

  /// Cambia el tempo sin mover el compás que se está oyendo.
  void _acelerar(double bpm) {
    final nuevo = (_pista.bpm + bpm).clamp(bpmMinimo, bpmMaximo);
    final van = _voz.avance ?? _pista.primerGolpe;
    final uno =
        _pista.primerGolpe +
        ((van - _pista.primerGolpe) / _pista.compas).round() * _pista.compas;
    _cambiar(_pista.con(bpm: nuevo, primerGolpe: uno % (240 / nuevo)));
  }

  /// Cuántos segundos avanza el video después de cada tanda. Un tempo sacado de un
  /// solo tramo se corre a la larga: la rima caería fuera del golpe.
  static const _saltos = [15.0, 45.0];

  /// Los toques que pide esta tanda.
  int get _piden =>
      _tandas.isNotEmpty || widget.huella != null || _bpmDelTitulo() != null
      ? toquesMinimos
      : toquesSinTempo;

  void _tocar() {
    final van = _voz.avance;
    if (van == null) {
      setState(() => _aviso = 'Primero pon a sonar la pista.');
      return;
    }
    // Si la pista dio la vuelta, los toques de antes ya no sirven.
    if (_toques.isNotEmpty && van <= _toques.last) _toques.clear();
    _finDeToques?.cancel();
    _finDeToques = Timer(const Duration(milliseconds: 2200), _cerrarToques);
    setState(() {
      _aviso = null;
      _toques.add(van);
    });
    _marcar();
  }

  Future<void> _cerrarToques() async {
    _finDeToques = null;
    final tanda = [..._toques];
    _toques.clear();
    final faltan = _piden;
    var tempo = tanda.length < faltan
        ? null
        : _tandas.isEmpty
        ? tempoDeToques(tanda)
        : tempoDeToques(_tandas.first, [..._tandas.skip(1), tanda]);
    if (tempo == null) {
      setState(() {
        if (tanda.length < faltan) {
          _aviso = 'Necesito al menos $faltan toques seguidos.';
        } else if (_tandas.isEmpty) {
          _aviso = 'Los toques no salieron parejos. Prueba otra vez.';
        } else {
          _tandas.clear();
          _aviso =
              'Esta parte no calzó con la anterior. Marca el pulso desde el '
              'principio, con el primer toque en el 1.';
        }
      });
      _marcar();
      return;
    }
    if (widget.huella case final huella?) {
      tempo = await detectarTempo(huella, cerca: tempo) ?? tempo;
      if (!mounted || _cerrada) return;
    } else if (_bpmDelTitulo() case final dicho?
        when (dicho / tempo.bpm - 1).abs() < 0.03) {
      // El título trae el tempo exacto; los toques, dónde cae.
      tempo = Tempo(dicho, tempo.primerGolpe);
    } else if (_esVideo &&
        _tandas.length < _saltos.length &&
        _voz.saltar(_saltos[_tandas.length])) {
      setState(() {
        _seguro = false;
        _tandas.add(tanda);
      });
      _marcar();
      return;
    }
    _tandas.clear();
    _seguro = true;
    _cambiar(
      _pista.con(
        bpm: tempo.bpm,
        primerGolpe: tempo.primerGolpe % (240 / tempo.bpm),
      ),
    );
  }

  double? _bpmDelTitulo() {
    final titulo = _voz.tituloDelVideo ?? '';
    final dicho = RegExp(
      r'(\d{2,3}(?:[.,]\d+)?)\s*bpm',
      caseSensitive: false,
    ).firstMatch(titulo);
    final bpm = double.tryParse(dicho?[1]?.replaceAll(',', '.') ?? '');
    return bpm == null || bpm < 40 || bpm > 240 ? null : bpmDeRap(bpm);
  }

  void _guardar() {
    final nombre = _nombre.text.trim();
    Navigator.of(
      context,
    ).pop(Ajuste.guardar(nombre.isEmpty ? _pista : _pista.con(nombre: nombre)));
  }

  static String _numero(double x) =>
      x.toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', ',');

  String get _explicacion {
    if (_tandas.isNotEmpty) {
      return 'Adelanté el video para afinar el tempo, así la rima no se corre '
          'del golpe más adelante. Toca otra vez con cada golpe.';
    }
    if (_seguro) {
      return _voz.puedeMarcarGolpes
          ? 'Las baquetas tienen que caer junto con la pista, y la más aguda '
                'en el primer golpe del compás. Si no calzan, marca el pulso.'
          : 'El número marca los golpes, y el 1 es el comienzo del compás. Si '
                'no calza con lo que oyes, marca el pulso.';
    }
    return _esVideo
        ? 'YouTube no deja que Hipbot oiga el audio, así que el pulso lo marcas '
              'tú. Pon a sonar el video y toca con cada golpe.'
        : 'No tengo claro el ritmo de esta pista. Ponla a sonar y toca con cada '
              'golpe.';
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final letra = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    return PopScope(
      onPopInvokedWithResult: (salio, _) {
        if (salio) _cerrar();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: c.fondo,
          foregroundColor: c.tinta,
          title: const Text('Ajustar la pista'),
          actions: [
            if (!widget.nueva)
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(const Ajuste.borrar()),
                style: botonTexto(c),
                child: const Text('Borrar'),
              ),
          ],
        ),
        body: Column(
          children: [
            // Fuera de lo que se desplaza: el video tiene que verse siempre.
            if (!_cerrada)
              if (_voz.video(_pista) case final video?)
                SizedBox(height: 210, child: video),
            Expanded(
              child: Pagina(
                hijos: [
                  Text(_explicacion, style: letra),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _cargando
                            ? null
                            : _suena
                            ? _parar
                            : _sonar,
                        style: botonLleno(c),
                        icon: Icon(_suena ? Icons.stop : Icons.play_arrow),
                        label: Text(
                          _cargando
                              ? 'Cargando…'
                              : _suena
                              ? 'Parar'
                              : 'Escuchar',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: _golpes(c)),
                    ],
                  ),
                  if (_aviso case final aviso?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          aviso,
                          style: letra.copyWith(color: c.rima),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _tambor(c),
                  if (_seguro) ...[
                    const SizedBox(height: 8),
                    if (_voz.puedeMarcarGolpes)
                      SwitchListTile(
                        value: _baquetas,
                        onChanged: (v) {
                          setState(() => _baquetas = v);
                          _marcar();
                        },
                        contentPadding: EdgeInsets.zero,
                        title: Text('Oír las baquetas', style: letra),
                      ),
                    _perilla(
                      c,
                      'Tempo: ${_numero(_pista.bpm)}',
                      ('Más lento', () => _acelerar(-0.5)),
                      ('Más rápido', () => _acelerar(0.5)),
                    ),
                    _perilla(
                      c,
                      'Primer golpe del compás',
                      ('Un golpe antes', () => _correr(-_pista.compas / 4)),
                      ('Un golpe después', () => _correr(_pista.compas / 4)),
                    ),
                    _perilla(
                      c,
                      'Ajuste fino',
                      ('Apenas antes', () => _correr(-0.01)),
                      ('Apenas después', () => _correr(0.01)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _nombre,
                    maxLength: 60,
                    style: letra,
                    decoration: decorarCampo(c, etiqueta: 'Nombre'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _seguro ? _guardar : null,
                    style: botonLleno(c),
                    child: Text(_seguro ? 'Usar esta pista' : 'Falta el pulso'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 1, 2, 3, 4: se enciende el golpe que suena.
  Widget _golpes(Colores c) => ExcludeSemantics(
    child: ValueListenableBuilder(
      valueListenable: _golpe,
      builder: (_, golpe, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var k = 0; k < 4; k++)
            Text(
              '${k + 1}',
              style: titular(
                k == golpe ? (k == 0 ? c.rima : c.tinta) : c.borde,
                30,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _tambor(Colores c) {
    final van = _toques.length;
    final texto = switch (van) {
      0 when _tandas.isNotEmpty =>
        'Otra vez: parte ${_tandas.length + 1} de ${_saltos.length + 1}',
      0 => 'Toca aquí con cada golpe',
      _ when van < _piden => 'Sigue: $van de $_piden',
      _ => '$van toques. Mientras más, mejor calza',
    };
    return Semantics(
      button: true,
      label: texto,
      onTap: _tocar,
      excludeSemantics: true,
      // Cuenta al apoyar el dedo, no al levantarlo.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _tocar(),
        child: Container(
          constraints: const BoxConstraints(minHeight: 130),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.tarjeta,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: van > 0 ? c.rima : c.borde, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                texto,
                textAlign: TextAlign.center,
                style: titular(c.tinta, 19),
              ),
              const SizedBox(height: 6),
              Text(
                _tandas.isEmpty
                    ? 'El primer toque, en el 1. Para cuando termines.'
                    : 'Parte en cualquier golpe. Para cuando termines.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: c.tinta),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _perilla(
    Colores c,
    String titulo,
    (String, VoidCallback) menos,
    (String, VoidCallback) mas,
  ) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: TextStyle(fontSize: 16, color: c.tinta)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, (nombre, accion)) in [menos, mas].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: accion,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.tinta,
                    side: BorderSide(color: c.borde, width: 2),
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: Text(
                    nombre,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}
