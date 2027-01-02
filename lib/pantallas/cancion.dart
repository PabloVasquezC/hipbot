import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../cancion/letra.dart';
import '../cancion/transcriptor.dart';
import '../cerebro/estrofa.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/puntaje.dart';
import '../entrena/minuto.dart';
import '../pantalla_encendida/pantalla_encendida.dart';
import '../tema.dart';
import '../widgets/analisis.dart';
import '../widgets/elegir_audio.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/verso.dart';

/// Una canción más larga que esto, en segundos, llena la memoria de un teléfono.
const _largoMaximo = 10 * 60;
const _pesoMaximo = 80 * 1024 * 1024;

enum _Momento { eleccion, oyendo, resultado }

/// Hace sonar una canción del usuario mientras su letra aparece pintada, y le
/// da puntaje con las mismas reglas de la batalla.
class Cancion extends StatefulWidget {
  const Cancion({
    super.key,
    required this.tildar,
    required this.crear,
    this.elegirArchivo = elegirAudio,
  });

  final Tildar tildar;
  final Transcriptor Function() crear;
  final Future<(String, Uint8List)?> Function() elegirArchivo;

  @override
  State<Cancion> createState() => _CancionState();
}

class _CancionState extends State<Cancion> {
  late final _transcriptor = widget.crear();
  final _vista = ScrollController();
  var _momento = _Momento.eleccion;
  var _abriendo = false;
  String? _aviso;

  var _nombre = '';
  var _dura = 0.0;
  var _letra = Letra();
  Analisis? _analisis;

  /// Hasta qué segundo está escrita la letra.
  var _escrito = 0.0;

  /// Cuánto falta por bajar, o null si ya se puede oír.
  double? _baja;
  var _oye = false;
  final _cronometro = Stopwatch();
  StreamSubscription<Aviso>? _avisos;

  /// El usuario le dio play. Puede estar detenida, esperando la letra.
  var _suena = false;
  var _espera = false;
  Timer? _reloj;
  var _segundo = 0.0;

  bool get _completa => _escrito >= _dura;

  @override
  void dispose() {
    _reloj?.cancel();
    unawaited(_avisos?.cancel());
    _transcriptor.soltar();
    _vista.dispose();
    super.dispose();
  }

  Future<void> _elegir() async {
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
    setState(() => _abriendo = true);
    final dura = await _transcriptor.abrir(bytes);
    if (!mounted) return;
    setState(() {
      _abriendo = false;
      if (dura == null) {
        _aviso = 'No pude leer ese archivo. Prueba con un MP3, M4A o WAV.';
      } else if (dura > _largoMaximo) {
        _aviso =
            'Esa canción es muy larga. Prueba con una de hasta 10 minutos.';
      }
    });
    if (_aviso != null) return;
    setState(() {
      _momento = _Momento.oyendo;
      _nombre = archivo.replaceFirst(RegExp(r'\.\w{2,4}$'), '');
      _dura = dura!;
      _letra = Letra();
      _analisis = null;
      _escrito = _segundo = 0;
      _baja = null;
      _oye = _suena = _espera = false;
    });
    _cronometro
      ..stop()
      ..reset();
    _avisos = _transcriptor.transcribir().listen(
      _alAvisar,
      onError: (Object e) {
        debugPrint('No se pudo transcribir: $e');
        _dejar(
          'No pude sacar la letra. Revisa tu conexión y cierra otras pestañas, '
          'que esto ocupa harta memoria.',
        );
      },
      onDone: _alTerminarDeEscribir,
    );
  }

  void _alAvisar(Aviso aviso) {
    setState(() {
      switch (aviso) {
        case Bajando(:final avance):
          _baja = avance;
        case Oyendo():
          _baja = null;
          _oye = true;
          _cronometro.start();
        case MasLetra(:final palabras, :final hasta):
          _letra.sumar(palabras, visto: _segundo);
          _escrito = hasta;
          _analizar([for (final l in _letra.lineas) l.texto]);
      }
    });
    _alcanzar();
  }

  void _analizar(List<String> versos) => _analisis = versos.isEmpty
      ? null
      : Analisis(versos, tildar: widget.tildar);

  void _alTerminarDeEscribir() {
    if (!mounted || _momento != _Momento.oyendo) return;
    _cronometro.stop();
    if (_analisis == null) {
      return _dejar('No oí ninguna letra en español en esa canción.');
    }
    setState(() => _escrito = _dura);
    _alcanzar();
  }

  /// Vuelve a elegir, con un [aviso] de por qué.
  void _dejar([String? aviso]) {
    if (!mounted) return;
    unawaited(_avisos?.cancel());
    _avisos = null;
    _parar();
    setState(() {
      _momento = _Momento.eleccion;
      _aviso = aviso;
    });
  }

  // La canción

  Future<void> _tocar() async {
    if (_suena) return _parar();
    final partio = await _transcriptor.sonar();
    if (!mounted || _momento != _Momento.oyendo) return _transcriptor.pausar();
    if (!partio) return;
    setState(() => _suena = true);
    _reloj?.cancel();
    _reloj = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _seguir(),
    );
  }

  void _parar() {
    _reloj?.cancel();
    _transcriptor.pausar();
    if (mounted) setState(() => _suena = _espera = false);
  }

  void _seguir() {
    final va = _transcriptor.segundo;
    if (_transcriptor.termino || va >= _dura - 0.15) return _verResultado();
    // Va llegando a donde todavía no hay letra.
    if (!_espera && !_completa && va > _escrito - 0.3) {
      _transcriptor.pausar();
      _espera = true;
    }
    setState(() => _segundo = va);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_vista.hasClients) _vista.jumpTo(_vista.position.maxScrollExtent);
    });
  }

  /// Sigue sonando si estaba detenida esperando la letra.
  void _alcanzar() {
    if (!_espera || (!_completa && _escrito - _segundo < 5)) return;
    _espera = false;
    unawaited(_transcriptor.sonar());
  }

  void _verResultado() {
    _parar();
    setState(() => _momento = _Momento.resultado);
  }

  void _escucharOtraVez() {
    _transcriptor.volverAlInicio();
    setState(() {
      _segundo = 0;
      _momento = _Momento.oyendo;
      // Las correcciones no dicen en qué segundo va cada palabra.
      _analizar([for (final l in _letra.lineas) l.texto]);
    });
    unawaited(_tocar());
  }

  /// Cuántos segundos conviene esperar para oírla entera sin pausas.
  int get _faltan {
    if (_completa || _escrito == 0) return 0;
    final porSegundo = _cronometro.elapsedMilliseconds / 1000 / _escrito;
    return max(
      0,
      ((_dura - _escrito) * porSegundo - (_dura - _segundo)).ceil(),
    );
  }

  // Lo que se ve

  TextStyle _cuerpo(Colores c) =>
      TextStyle(fontSize: 16, height: 1.45, color: c.tinta);

  // Si el teléfono se bloquea, también deja de escribir la letra.
  @override
  Widget build(BuildContext context) => PantallaEncendida(
    activa: _momento == _Momento.oyendo && (_suena || !_completa),
    child: Builder(builder: _pantalla),
  );

  Widget _pantalla(BuildContext context) {
    final c = Colores.de(context);
    final oyendo = _momento == _Momento.oyendo;
    final eleccion = _momento == _Momento.eleccion;
    return PopScope(
      canPop: !oyendo,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _dejar();
      },
      child: Scaffold(
        extendBodyBehindAppBar: eleccion,
        appBar: AppBar(
          backgroundColor: fondoDeBarra(c),
          foregroundColor: c.tinta,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: oyendo ? 'Dejar esta canción' : 'Volver a Aprende',
            icon: Icon(oyendo ? Icons.close : Icons.arrow_back),
          ),
          title: eleccion
              ? null
              : Text(
                  _nombre,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: c.tinta,
                  ),
                ),
        ),
        body: switch (_momento) {
          _Momento.eleccion => Pagina(
            figura: const Objeto('aprende'),
            cabeza: [
              const SizedBox(height: 64),
              Semantics(
                header: true,
                child: Text('Analiza una canción', style: titular(c.tinta, 44)),
              ),
            ],
            hijos: _eleccion(c),
          ),
          _Momento.oyendo => SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _escucha(c),
              ),
            ),
          ),
          _Momento.resultado => Pagina(hijos: _resultado(c)),
        },
      ),
    );
  }

  List<Widget> _eleccion(Colores c) => [
    Text(
      'Elige un rap en español que tengas guardado. Mientras suena, su letra '
      'aparece con las rimas pintadas y va sumando puntos.',
      style: _cuerpo(c),
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _abriendo ? null : _elegir,
      style: botonLleno(c),
      child: Text(_abriendo ? 'Abriendo la canción…' : 'Elegir una canción'),
    ),
    if (_aviso case final aviso?) ...[
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(aviso, style: _cuerpo(c).copyWith(color: c.rima)),
      ),
    ],
    const Subtitulo('Antes de empezar'),
    for (final texto in const [
      'La primera vez se bajan unos 300 MB, mejor con wifi. Después quedan '
          'guardados en tu navegador.',
      'La canción y su letra no salen de tu dispositivo.',
      'Entre el ruido de la música algunas palabras se entienden mal. Al final '
          'puedes corregirlas y se vuelve a contar.',
    ])
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(texto, style: _cuerpo(c)),
      ),
  ];

  String get _estado {
    if (_baja case final baja?) {
      return 'Preparando el oído: ${(baja * 100).floor()} %';
    }
    if (!_oye) return 'Preparando el oído…';
    if (_espera) return 'Un momento, estoy escribiendo lo que sigue';
    if (_escrito == 0) return 'Escuchando los primeros versos…';
    if (_completa) return 'La letra está completa';
    final faltan = _faltan;
    return faltan < 3 || _suena
        ? 'Letra lista hasta ${_minutos(_escrito)} de ${_minutos(_dura)}'
        : 'Si esperas ${_minutos(faltan.toDouble())}, suena sin pausas';
  }

  static String _minutos(double segundos) {
    final s = segundos.round();
    return '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';
  }

  Widget _escucha(Colores c) {
    final lineas = _letra.lineas, a = _analisis;
    final vistas = a == null
        ? 0
        : lineas.takeWhile((l) => l.desde <= _segundo).length;
    final puntos = a == null
        ? 0
        : sumar([
            for (final (i, l) in lineas.take(vistas).indexed)
              if (l.hasta <= _segundo) a.puntajes[i],
          ]);
    final sinEmpezar = vistas == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: _baja ?? (_oye ? _segundo / _dura : null),
          minHeight: 4,
          color: c.acento,
          backgroundColor: c.borde,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Text(
            puntos == 1 ? '1 punto' : '$puntos puntos',
            style: titular(c.tinta, 44),
          ),
        ),
        Expanded(
          child: sinEmpezar
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    a == null
                        ? 'La letra va a aparecer aquí.'
                        : 'Dale play y mira la letra.',
                    style: titular(c.apagada, 26),
                  ),
                )
              : ListView.builder(
                  controller: _vista,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  itemCount: vistas,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _verso(c, lineas[i], a!, i, actual: i == vistas - 1),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(_estado, style: _cuerpo(c)),
              FilledButton.icon(
                onPressed: a == null ? null : _tocar,
                style: botonLleno(c),
                icon: Icon(_suena ? Icons.pause : Icons.play_arrow),
                label: Text(_suena ? 'Pausar' : 'Escuchar'),
              ),
              if (_completa)
                TextButton(
                  onPressed: _verResultado,
                  style: botonTexto(c),
                  child: const Text('Ver el resultado'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// El verso hasta donde va la canción.
  Widget _verso(Colores c, Linea l, Analisis a, int i, {required bool actual}) {
    final dichas = [
      for (final p in l.palabras)
        if (p.desde <= _segundo) p.texto,
    ].join(' ');
    return Verso(
      dichas,
      estilo: titular(c.tinta, actual ? 30 : 24).copyWith(height: 1.25),
      tramos: [
        for (final t in a.rimario.tramos[i])
          if (t.fin <= dichas.length) t,
      ],
    );
  }

  List<Widget> _resultado(Colores c) {
    final a = _analisis!;
    return [
      const SizedBox(height: 8),
      Semantics(
        liveRegion: true,
        child: Text(
          a.total == 1 ? '1 punto' : '${a.total} puntos',
          style: titular(c.tinta, 60),
        ),
      ),
      const SizedBox(height: 16),
      DatosDeAnalisis(a, masLarga: 'La rima más larga'),
      const Subtitulo('La letra'),
      LetraAnalizada(
        a,
        porQueCorregir: 'Arregla lo que entendí mal y vuelvo a contar.',
        maximo: 12000,
        alCorregir: (texto) {
          final versos = lineasDe(texto);
          if (versos.isEmpty) return false;
          setState(() => _analizar(versos));
          return true;
        },
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _escucharOtraVez,
        style: botonLleno(c),
        child: const Text('Escuchar otra vez'),
      ),
      TextButton(
        onPressed: _dejar,
        style: botonTexto(c),
        child: const Text('Elegir otra canción'),
      ),
    ];
  }
}
