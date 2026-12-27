import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../cerebro/estrofa.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/pares.dart';
import '../cerebro/puntaje.dart';
import '../cerebro/temas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/rivales.dart';
import '../voz/voz.dart';
import '../widgets/consigna.dart';
import '../widgets/escenario.dart';
import '../widgets/marcha.dart';
import '../widgets/puntos.dart';
import '../widgets/rapero.dart';
import '../widgets/selector_pistas.dart';
import '../widgets/verso.dart';

/// Un turno: lo que tiró el usuario y lo que contestó el bot.
class Turno {
  Turno(this.lineas, this.consigna, {this.previos = const []});

  final List<String> lineas;

  /// Lo último que había dicho el rival.
  final List<String> previos;

  /// De qué había que rapear.
  final Consigna consigna;
  Contestacion? respuesta;

  /// Ya cuenta como pasada. Una crisis no cuenta.
  var jugado = false;

  /// El puntaje del usuario y el del rival. Se calculan al mostrarlos, para no
  /// atrasar la entrada del rival.
  (List<Puntaje>, List<Puntaje>) puntajes(Tildar tildar) {
    final r = respuesta!;
    if (_puntuada != r) {
      _puntuada = r;
      _puntajes = (
        puntuar(lineas, rival: previos, tildar: tildar),
        puntuar(
          [for (final v in r.versos) v.texto],
          rival: lineas,
          tildar: tildar,
        ),
      );
    }
    return _puntajes;
  }

  Contestacion? _puntuada;
  late (List<Puntaje>, List<Puntaje>) _puntajes;
}

const _ejemplos = [
  'Soy el rey de la calle',
  'Mi flow no tiene final',
  'Vengo a ganarte otra vez',
];

/// En qué va la batalla hablada.
enum Fase {
  /// Se juega escribiendo.
  texto,
  entrada,
  escuchando,
  respondiendo,
}

class Batalla extends StatefulWidget {
  const Batalla({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
    required this.activa,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  /// Falso mientras se ve otro módulo: ahí la batalla no suena.
  final bool activa;

  @override
  State<Batalla> createState() => _BatallaState();
}

class _BatallaState extends State<Batalla> with SingleTickerProviderStateMixin {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  final _lista = ScrollController();

  /// Todo lo que dijo el bot, incluidas las rimas que el usuario cambió.
  final _dicho = <Respuesta>[];
  var _turnos = <Turno>[];
  var _formato = Formato.libre;

  /// Cuántas veces tira cada uno. En el formato libre no hay final.
  var _pasadas = 2;

  /// El concepto de la batalla, o los objetos del próximo turno.
  var _consigna = Consigna.ninguna;
  final _azar = Random();
  Timer? _reloj;
  var _hablando = false;

  var _fase = Fase.texto;
  var _pistaSuena = false;

  /// Lo que dura un golpe de la pista, desde que de verdad empezó a sonar.
  Duration? _golpe;

  /// Se está ajustando una pista en otra pantalla, que muestra su propio video.
  var _ajustando = false;

  /// El usuario apagó la pista: la batalla hablada va sin ella.
  var _sinPista = false;

  /// Lo que se le va entendiendo al usuario.
  var _oido = '';

  /// Sigue a [_pulso] cuadro a cuadro.
  late final Ticker _marcha = createTicker((_) => _marcar());

  /// En cero cuando empieza la primera línea de quien rapea.
  Pulso? _pulso;

  /// Los compases que se han oído desde esa primera línea.
  final _compases = ValueNotifier<double?>(null);

  /// Las líneas del turno del usuario, o cero si no tiene límite.
  var _medidas = 0;

  /// Si el turno empieza con la cuenta. Solo pasa al entrar a la batalla.
  var _conCuenta = false;

  /// Cierra el turno si el audio se quedó pegado.
  Timer? _tope;

  /// En qué compás del turno se oyó cada palabra del usuario.
  final _llegadas = <double>[];

  /// La respuesta que se prepara mientras el usuario rapea.
  late Replica _replica;

  /// Las líneas del usuario que ya tienen respuesta.
  var _fijas = <String>[];

  /// La respuesta entera, cuando el usuario ya terminó.
  List<Respuesta>? _finales;

  /// Se completa cuando hay más versos para el rival.
  var _hayMas = Completer<void>();

  /// El rival ya está rapeando, o por entrar.
  var _cantando = false;

  /// Con qué pulso rapea el rival, desde que entra.
  Pulso? _pulsoRival;

  /// En libre, prepara la respuesta cuando el usuario se detiene.
  Timer? _quieto;

  /// Esa respuesta vale solo si el usuario no sigue.
  var _provisoria = false;

  /// Por qué se cortó la batalla hablada.
  String? _aviso;

  /// Cambia con cada interrupción, para que lo que quedó a medias no siga.
  var _ronda = 0;

  late final AppLifecycleListener _ciclo;

  Voz get _voz => widget.voz;
  Rival get _rival => widget.perfil.rival;
  Pista get _pista => widget.perfil.pista;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onHide: _silencio);
    if (widget.activa) _prepararCuenta();
    unawaited(
      _voz.conservarPistas({for (final p in widget.perfil.pistas) p.id}),
    );
  }

  @override
  void didUpdateWidget(Batalla anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.activa && !widget.activa) _silencio();
    if (!anterior.activa && widget.activa) _prepararCuenta();
  }

  /// Pide la cuenta desde antes, para que no se atrase cuando haga falta.
  void _prepararCuenta() => _voz.preparar(_rival, _pista);

  /// Las pasadas completas y la que se está contestando.
  int get _tiradas =>
      _turnos.where((t) => t.jugado || t.respuesta == null).length;

  bool get _terminada =>
      _formato != Formato.libre &&
      _turnos.where((t) => t.jugado).length >= _pasadas;

  /// Los versos del rival a los que contesta el próximo turno.
  List<String> get _previos => [
    for (final v in _turnos.lastOrNull?.respuesta?.versos ?? const [])
      if (!v.crisis) v.texto,
  ];

  bool get _pensando => _turnos.isNotEmpty && _turnos.last.respuesta == null;

  @override
  void dispose() {
    _ronda++;
    _ciclo.dispose();
    _voz
      ..callar()
      ..pararPista();
    _reloj?.cancel();
    _tope?.cancel();
    _quieto?.cancel();
    _marcha.dispose();
    _compases.dispose();
    _campo.dispose();
    _foco.dispose();
    _lista.dispose();
    super.dispose();
  }

  void _enviar(String texto) {
    if (_pensando) return;
    var lineas = lineasDe(texto);
    if (lineas.isEmpty) {
      _foco.requestFocus();
      return;
    }
    final pedidas = _formato.lineas;
    // Quien escribe todo de corrido no puso renglones: se separan solos.
    if (pedidas == null || lineas.length == 1) {
      lineas = partirVersos(texto, lineas: pedidas);
    }
    if (pedidas != null && lineas.length != pedidas) {
      final faltan = pedidas - lineas.length;
      setState(
        () => _aviso =
            'El ${_formato.nombre} es de $pedidas líneas: te '
            '${faltan > 0 ? _contar('falta', faltan) : _contar('sobra', -faltan)}.',
      );
      _foco.requestFocus();
      return;
    }
    _interrumpir();
    _campo.clear();
    _foco.requestFocus();
    setState(() {
      _aviso = null;
      _turnos.add(Turno(lineas, _consigna, previos: _previos));
    });
    _contestar(_turnos.last, nuevo: true);
  }

  /// Sortea otro concepto u otros objetos, los que pida el [modo].
  void _sortear([Modo? modo]) => _consigna = Consigna.al(
    _azar,
    modo ?? _consigna.modo,
    lineas: _formato.lineas,
    anterior: _consigna,
  );

  static String _contar(String verbo, int n) =>
      n == 1 ? '$verbo 1' : '${verbo}n $n';

  void _otraRima() {
    _interrumpir();
    setState(() {
      _turnos.last.respuesta = null;
      if (_fase != Fase.texto) _fase = Fase.respondiendo;
    });
    _contestar(_turnos.last);
  }

  /// Corta lo que el bot esté diciendo u oyendo.
  void _interrumpir() {
    _ronda++;
    _voz.callar();
    _reloj?.cancel();
    _pararMarcha();
    _hablando = false;
  }

  /// Apaga todo el sonido y vuelve al texto. Un verso ya enviado se contesta.
  void _silencio([String? aviso]) {
    _ronda++;
    _voz
      ..callar()
      ..pararPista();
    if (!mounted) return;
    _pararMarcha();
    setState(() {
      _fase = Fase.texto;
      _pistaSuena = _hablando = false;
      _golpe = null;
      _aviso = aviso;
    });
  }

  Future<void> _ponerPista() {
    final pista = _pista;
    final suena = _voz.sonarPista(pista).then((sono) {
      if (!mounted || !_pistaSuena || pista != _pista) return;
      if (!sono) {
        return _silencio(
          pista.youtube == null
              ? 'No pude poner ${pista.nombre}. Elige otra pista.'
              : 'El video no partió. Toca su play y prueba de nuevo.',
        );
      }
      setState(() => _golpe = _unGolpe);
    });
    setState(() {
      _pistaSuena = true;
      _golpe = null;
    });
    return suena;
  }

  Duration get _unGolpe => Duration(microseconds: 60000000 ~/ _pista.bpm);

  void _alternarPista() {
    _sinPista = _pistaSuena;
    if (!_pistaSuena) {
      unawaited(_ponerPista());
      return;
    }
    _voz.pararPista();
    setState(() {
      _pistaSuena = false;
      _golpe = null;
    });
  }

  /// Elige la pista y la deja sonando, para oír cómo es.
  void _elegirPista(Pista pista) {
    _interrumpir();
    setState(() {
      _aviso = null;
      widget.perfil.pista = pista;
    });
    _prepararCuenta();
    _sinPista = false;
    unawaited(_ponerPista());
  }

  /// Elige al rival, que se presenta con su voz.
  void _elegirRival(Rival rival) {
    _interrumpir();
    setState(() => widget.perfil.rival = rival);
    _prepararCuenta();
    unawaited(_decir([rival.saludo]));
  }

  Future<void> _rapear() async {
    _foco.unfocus();
    _interrumpir();
    setState(() => _aviso = null);
    // La pista y el micrófono se piden juntos: el navegador solo los acepta
    // dentro del toque.
    final pista = _sinPista || _pistaSuena ? null : _ponerPista();
    final ronda = _ronda;
    // El micrófono se abre antes de la cuenta: en muchos teléfonos encenderlo
    // corta el sonido un momento, y eso no puede pasar justo al entrar.
    final abierto = Completer<void>();
    _abrirTurno(
      conCuenta: true,
      alAbrir: () {
        if (!abierto.isCompleted) abierto.complete();
      },
    );
    // Puede tener que esperar a que el usuario dé permiso.
    await abierto.future;
    await pista;
    if (ronda != _ronda) return;
    final cuenta = await _voz.contar(_rival, _pista);
    if (ronda != _ronda) return;
    final compas = _pista.compas;
    _seguirPulso(() => cuenta() - compas);
  }

  /// Le da el turno al usuario. [recien] es lo último que dijo el rival.
  void _abrirTurno({
    bool conCuenta = false,
    String recien = '',
    void Function()? alAbrir,
  }) {
    _pararMarcha();
    _medidas = _formato.lineas ?? 0;
    _conCuenta = conCuenta;
    _cantando = false;
    _pulsoRival = null;
    _finales = null;
    _empezarReplica();
    setState(() => _fase = Fase.entrada);
    unawaited(_escuchar(recien: recien, alAbrir: alAbrir));
  }

  void _empezarReplica() {
    _replica = Replica(widget.cerebro, _dicho, _consigna);
    _fijas = [];
    _provisoria = false;
  }

  void _seguirPulso(Pulso pulso) {
    _pulso = pulso;
    if (!_marcha.isActive) unawaited(_marcha.start());
    final faltan = _medidas * _pista.compas - pulso() + 5;
    _tope?.cancel();
    _tope = Timer(Duration(microseconds: (faltan * 1e6).round()), () {
      _tuTurno();
      if (_medidas > 0) _voz.cerrarVerso();
    });
  }

  void _marcar() {
    final pulso = _pulso;
    if (pulso == null) return;
    final van = pulso() / _pista.compas;
    _compases.value = van;
    if (_fase == Fase.respondiendo) return;
    if (van >= 0) _tuTurno();
    if (_medidas == 0 || _fase != Fase.escuchando) return;
    // Las palabras llegan un poco después de dichas.
    _adelantar((van - 0.5).floor(), van);
    if (van >= _medidas - 0.5 && !_cantando && _replica.versos.isNotEmpty) {
      unawaited(_cantar(faltan: _medidas * _pista.compas - pulso()));
    }
    // Se cierra un poco después, por si la rima se estira.
    if (van >= _medidas + 1 / 16) {
      _voz.cerrarVerso();
      _pararMarcha();
      setState(() => _fase = Fase.respondiendo);
      _verAlRival();
    }
  }

  void _pararMarcha() {
    _marcha.stop();
    _tope?.cancel();
    _quieto?.cancel();
    _pulso = _compases.value = null;
  }

  /// Muestra por dónde va el rival.
  void _verAlRival() {
    final pulso = _pulsoRival;
    if (pulso == null) return;
    _pulso = pulso;
    if (!_marcha.isActive) unawaited(_marcha.start());
  }

  void _tuTurno() {
    if (_fase != Fase.entrada) return;
    setState(() => _fase = Fase.escuchando);
    _voz.tuTurno();
    if (_medidas > 0) return;
    // Sin límite no hay nada que mostrar, pero el pulso sigue.
    _marcha.stop();
    _tope?.cancel();
    _compases.value = null;
  }

  /// Contesta lo que se pueda con las primeras [conocidas] líneas, mientras el
  /// usuario va en el compás [van]. Para copiar su esquema, cada verso espera a
  /// que se conozca también la línea que sigue.
  void _adelantar(int conocidas, double van) {
    if (conocidas < _replica.versos.length + 2) return;
    if (_oido.isEmpty || widget.cerebro.hayCrisis(_oido)) return;
    final lineas = partirATiempo(
      _oido,
      _llegadas,
      conocidas,
      fijas: _fijas,
      ahora: van,
    );
    if (lineas.length < conocidas) return;
    if (lineas.any((l) => palabras(l).isEmpty)) return;
    _sumarVerso(lineas, _medidas > 0 ? _medidas : 1 << 20);
    _fijas = lineas.take(_replica.fijas).toList();
  }

  void _sumarVerso(List<String> lineas, int largo) {
    _replica.seguir(lineas, largo);
    _voz.adelantar([for (final v in _replica.versos) v.texto], _rival);
    _avisarQueHayMas();
  }

  void _avisarQueHayMas() {
    final aviso = _hayMas;
    _hayMas = Completer();
    aviso.complete();
  }

  /// El verso [i] del rival, cuando esté, o null si ya no quedan.
  Future<String?> _pedir(int i) async {
    while (true) {
      final completa = _finales;
      final versos = completa ?? _replica.versos;
      if (i < versos.length) return versos[i].texto;
      if (completa != null) return null;
      await _hayMas.future;
    }
  }

  Future<void> _escuchar({
    required String recien,
    void Function()? alAbrir,
  }) async {
    final ronda = _ronda;
    _oido = '';
    _llegadas.clear();
    final hablado = Stopwatch();
    var hasta = Duration.zero;
    // En libre el primer compás empieza con la primera palabra.
    var salida = 0.0;
    List<String> enLibre(String texto) {
      final cuantas = contarVersos(
        texto,
        _pistaSuena ? hasta.inMicroseconds / 1e6 / _pista.compas : null,
      );
      return _pistaSuena
          ? partirATiempo(
              texto,
              _llegadas,
              max(cuantas, _fijas.length),
              fijas: _fijas,
            )
          : partirDictado(texto, cuantas);
    }

    String? verso;
    try {
      verso = await _voz.escuchar(
        (parcial) {
          if (ronda != _ronda) return;
          hablado.start();
          // La versión final repite las palabras, pero llega después.
          if (palabras(parcial).length != palabras(_oido).length) {
            hasta = hablado.elapsed;
          }
          final cuantas = parcial.trim().split(RegExp(r'\s+')).length;
          final pulso = _pulso;
          var van = pulso == null || _fase == Fase.respondiendo
              ? _medidas.toDouble()
              : pulso() / _pista.compas;
          if (_medidas == 0) {
            if (_llegadas.isEmpty) salida = van - 0.23;
            van -= salida;
          }
          final siguio = cuantas > _llegadas.length;
          while (_llegadas.length < cuantas) {
            _llegadas.add(van);
          }
          _llegadas.length = cuantas;
          setState(() => _oido = parcial);
          if (_medidas > 0 || !siguio) return;
          if (_provisoria) _empezarReplica();
          if (_pistaSuena) _adelantar((van - 0.5).floor(), van);
          _quieto?.cancel();
          _quieto = Timer(const Duration(milliseconds: 700), () {
            final lineas = enLibre(_oido);
            if (lineas.isEmpty || widget.cerebro.hayCrisis(_oido)) return;
            _provisoria = _replica.versos.isEmpty;
            while (_replica.versos.length < min(2, lineas.length)) {
              _sumarVerso(lineas, lineas.length);
            }
          });
        },
        conReloj: _medidas > 0,
        recien: recien,
        alAbrir: alAbrir,
      );
    } on FallaDeVoz catch (e) {
      if (ronda == _ronda) _silencio(e.falla.mensaje);
      return;
    }
    if (ronda != _ronda) return;
    final texto = verso ?? '';
    final lineas = _medidas > 0
        ? partirATiempo(texto, _llegadas, _medidas, fijas: _fijas)
        : enLibre(texto);
    if (lineas.isEmpty) {
      return _silencio('No te escuché. Toca el micrófono para seguir.');
    }
    if (_medidas == 0 && !_replica.sirve(lineas)) _empezarReplica();
    final respuesta = _replica.terminar(
      lineas,
      _medidas > 0 ? _medidas : lineas.length,
    );
    final turno = Turno(lineas, _consigna, previos: _previos);
    setState(() {
      _turnos.add(turno);
      _anotar(turno, respuesta, nuevo: true);
    });
    _alFinal();
    if (respuesta.crisis) return _atender(respuesta);
    if (_fase != Fase.respondiendo) {
      _pararMarcha();
      setState(() => _fase = Fase.respondiendo);
      _verAlRival();
    }
    _finales = respuesta.versos;
    _avisarQueHayMas();
    if (!_cantando) await _cantar();
  }

  /// Ante una crisis se acaba la batalla.
  void _atender(Contestacion respuesta) {
    _silencio();
    unawaited(_voz.decir(respuesta.versos.first.texto));
  }

  /// El rival rapea su respuesta a medida que se arma, y le devuelve el turno al
  /// usuario en el compás siguiente. Entra en [faltan] segundos.
  Future<void> _cantar({double faltan = 0}) async {
    _cantando = true;
    final ronda = _ronda;
    final pulso = await _voz.rapear(
      _pedir,
      _rival,
      _pista,
      faltan: faltan,
      alEmpezar: (pulso) {
        if (ronda != _ronda) return;
        _pulsoRival = pulso;
        setState(() => _hablando = true);
        if (_fase == Fase.respondiendo) _verAlRival();
      },
    );
    if (ronda != _ronda) return;
    setState(() => _hablando = false);
    if (_terminada) {
      // Que alcance a sonar el final de la última rima.
      final queda = max(0, 0.4 - pulso());
      _reloj?.cancel();
      _reloj = Timer(Duration(microseconds: (queda * 1e6).round()), _silencio);
      return;
    }
    _abrirTurno(recien: _finales!.last.texto);
    _seguirPulso(pulso);
  }

  /// El rival dice [versos] fuera de la batalla.
  Future<void> _decir(List<String> versos) async {
    final ronda = _ronda;
    await _voz.rapear(
      (i) async => i < versos.length ? versos[i] : null,
      _rival,
      _pista,
      alEmpezar: (_) {
        if (ronda == _ronda) setState(() => _hablando = true);
      },
    );
    if (ronda == _ronda) setState(() => _hablando = false);
  }

  /// Guarda la [respuesta] del [turno]. Pedir otra rima no cuenta como otro
  /// verso, y una crisis no se anota.
  void _anotar(Turno turno, Contestacion respuesta, {required bool nuevo}) {
    turno.respuesta = respuesta;
    _dicho.addAll(respuesta.versos);
    if (!nuevo || respuesta.crisis) return;
    turno.jugado = true;
    for (final (i, linea) in turno.lineas.indexed) {
      widget.perfil.anotarVerso(
        primero: i == 0 && _turnos.length == 1,
        cierre: widget.cerebro.leer(linea)?.palabraFinal,
      );
    }
    // Los objetos cambian en cada turno; el concepto dura toda la batalla.
    if (_consigna.modo == Modo.objetos) _sortear();
  }

  void _contestar(Turno turno, {bool nuevo = false}) {
    _alFinal();
    _reloj?.cancel();
    // Una pausa corta para que se sienta como un turno de batalla.
    _reloj = Timer(const Duration(milliseconds: 500), () {
      final respuesta = widget.cerebro.contestar(
        turno.lineas,
        _dicho,
        _formato.lineas,
        turno.consigna,
      );
      setState(() {
        _anotar(turno, respuesta, nuevo: nuevo);
        _hablando = _fase == Fase.texto && !respuesta.crisis;
      });
      _alFinal();
      if (_fase != Fase.texto) {
        if (respuesta.crisis) return _atender(respuesta);
        _finales = respuesta.versos;
        unawaited(_cantar());
        return;
      }
      _reloj = Timer(
        const Duration(milliseconds: 2600),
        () => setState(() => _hablando = false),
      );
    });
  }

  void _alFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_lista.hasClients) return;
      _lista.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _nuevaBatalla() {
    _silencio();
    _reloj?.cancel();
    final anteriores = _turnos.where((t) => t.respuesta != null).toList();
    final (formato, pasadas, consigna) = (_formato, _pasadas, _consigna);
    setState(() {
      _turnos = [];
      _sortear();
      _hablando = false;
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Batalla nueva'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () {
              _reloj?.cancel();
              setState(() {
                _turnos = anteriores;
                _formato = formato;
                _pasadas = pasadas;
                _consigna = consigna;
              });
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, caja) => Column(
          children: [
            Escenario(
              golpe: _golpe,
              builder: (_, pulso) => SafeArea(
                bottom: false,
                child: _centrado(
                  Column(
                    children: [_cabecera(c), _rapero(caja.maxHeight, pulso)],
                  ),
                ),
              ),
            ),
            // YouTube pide que el video se vea mientras suena.
            if (!_ajustando)
              if (_voz.video(_pista) case final video?)
                SizedBox(height: 202, child: video),
            Expanded(
              child: SafeArea(
                top: false,
                child: _centrado(
                  Column(
                    children: [
                      if (_consigna.modo != Modo.ninguno &&
                          !_terminada &&
                          (_turnos.isNotEmpty || _fase != Fase.texto))
                        ListenableBuilder(
                          listenable: _campo,
                          builder: (_, _) => TiraDeConsigna(
                            _consigna,
                            dicho: switch (_fase) {
                              Fase.texto => _campo.text,
                              Fase.escuchando => _oido,
                              _ => '',
                            },
                          ),
                        ),
                      Expanded(
                        child: _turnos.isEmpty ? _inicio(c) : _versos(c),
                      ),
                      if (_aviso case final aviso?)
                        Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              aviso,
                              style: TextStyle(fontSize: 16, color: c.tinta),
                            ),
                          ),
                        ),
                      if (_fase != Fase.texto)
                        _turnoHablado(c)
                      else if (_terminada)
                        _final(c)
                      else
                        _entrada(c),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _centrado(Widget hijo) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: hijo,
    ),
  );

  /// El rival, que cabecea con la pista. Con el teclado abierto se le ve solo
  /// la cara y deja leer.
  Widget _rapero(double alto, Animation<double> pulso) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    height:
        alto < 480 ||
            _pista.youtube != null ||
            _turnos.any((t) => t.lineas.length > 1)
        ? 96
        : min(270, alto * 0.32),
    child: Rapero(rival: _rival, hablando: _hablando, pulso: pulso),
  );

  Widget _cabecera(Colores c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hipbot',
                style: TextStyle(
                  fontFamily: 'Bowlby One',
                  fontSize: 28,
                  height: 1.1,
                  color: c.sobreAcento,
                ),
              ),
              if (_turnos.isNotEmpty)
                Text(
                  _marcador(),
                  style: TextStyle(fontSize: 16, color: c.sobreAcento),
                ),
            ],
          ),
        ),
        if (_turnos.isNotEmpty)
          TextButton(
            onPressed: _nuevaBatalla,
            style: TextButton.styleFrom(
              foregroundColor: c.sobreAcento,
              minimumSize: const Size(48, 48),
            ),
            child: const Text('Nueva batalla'),
          ),
        IconButton(
          onPressed: _alternarPista,
          isSelected: _pistaSuena,
          color: c.sobreAcento,
          tooltip: _pistaSuena ? 'Apagar la pista' : 'Poner la pista',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(_pistaSuena ? Icons.music_note : Icons.music_off),
        ),
      ],
    ),
  );

  /// Por ejemplo: «Contra Hipbot, pasada 1 de 2».
  String _marcador() {
    final contra = 'Contra ${_rival.nombre}';
    if (_formato == Formato.libre) return contra;
    final leToca = !_pensando && _fase != Fase.respondiendo;
    final pasada = min(_pasadas, _tiradas + (leToca ? 1 : 0));
    return '$contra, pasada $pasada de $_pasadas';
  }

  /// La invitación a rapear, según el formato elegido.
  String _invitacion() {
    final pedido = switch (_formato.lineas) {
      null => 'rapea y te devuelvo las mismas líneas',
      final n => 'rapea $n líneas y te devuelvo $n',
    };
    final nombre = widget.perfil.nombre;
    return nombre.isEmpty ? pedido.replaceFirst('r', 'R') : '$nombre, $pedido';
  }

  Widget _titulo(Colores c, String texto) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(texto, style: TextStyle(fontSize: 16, color: c.tinta)),
  );

  /// El rival elegido va pintado de su color.
  Color _tintaDe(Colores c, Rival r) =>
      r == _rival ? Colores.tintaSobre(Color(r.escenario)) : c.tinta;

  Widget _rivales(Colores c) => RadioGroup<Rival>(
    groupValue: _rival,
    onChanged: (r) => _elegirRival(r!),
    child: Material(
      color: c.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.borde),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final r in Rival.values)
            RadioListTile<Rival>(
              value: r,
              selected: r == _rival,
              selectedTileColor: Color(r.escenario),
              activeColor: _tintaDe(c, r),
              contentPadding: const EdgeInsets.only(left: 8, right: 16),
              title: Text(
                r.nombre,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: _tintaDe(c, r),
                ),
              ),
              subtitle: Text(
                r.estilo,
                style: TextStyle(fontSize: 15, color: _tintaDe(c, r)),
              ),
              secondary: Retrato(r, borde: _tintaDe(c, r)),
            ),
        ],
      ),
    ),
  );

  /// Botones para elegir una de pocas opciones.
  Widget _opciones<T>(
    Colores c, {
    required String titulo,
    required Map<T, String> opciones,
    required T elegida,
    required ValueChanged<T> alElegir,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(c, titulo),
        SegmentedButton<T>(
          segments: [
            for (final MapEntry(:key, :value) in opciones.entries)
              ButtonSegment(value: key, label: Text(value)),
          ],
          selected: {elegida},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() {
            _aviso = null;
            alElegir(s.single);
          }),
          style: SegmentedButton.styleFrom(
            foregroundColor: c.tinta,
            selectedForegroundColor: c.sobreAcento,
            selectedBackgroundColor: c.acento,
            side: BorderSide(color: c.borde, width: 2),
            minimumSize: const Size(72, 48),
            textStyle: const TextStyle(
              fontFamily: 'Rubik',
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _inicio(Colores c) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListenableBuilder(
          listenable: widget.perfil,
          builder: (_, _) => Text(
            _invitacion(),
            style: TextStyle(
              fontFamily: 'Bowlby One',
              fontSize: 26,
              height: 1.15,
              color: c.tinta,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _titulo(c, 'Contra quién'),
        _rivales(c),
        const SizedBox(height: 16),
        _opciones(
          c,
          titulo: 'Formato',
          opciones: {for (final f in Formato.values) f: f.nombre},
          elegida: _formato,
          alElegir: (f) {
            _formato = f;
            // La cantidad de objetos depende de las líneas.
            if (_consigna.modo == Modo.objetos) _sortear();
          },
        ),
        if (_formato != Formato.libre)
          _opciones(
            c,
            titulo: 'Pasadas: cuántas veces tira cada uno',
            opciones: {
              for (final n in {1, 2, 3, 4, _pasadas}) n: '$n',
            },
            elegida: _pasadas,
            alElegir: (n) => _pasadas = n,
          ),
        _opciones(
          c,
          titulo: 'Modo',
          opciones: {for (final m in Modo.values) m: m.nombre},
          elegida: _consigna.modo,
          alElegir: _sortear,
        ),
        if (_consigna.modo != Modo.ninguno)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: TarjetaDeConsigna(
              _consigna,
              alCambiar: () => setState(_sortear),
            ),
          ),
        _titulo(c, 'Pista'),
        SelectorDePistas(
          perfil: widget.perfil,
          voz: _voz,
          alElegir: _elegirPista,
          alAjustar: (ajustando) {
            if (ajustando) _silencio();
            setState(() => _ajustando = ajustando);
          },
        ),
        const SizedBox(height: 20),
        if (_voz.puedeEscuchar) ...[
          FilledButton.icon(
            onPressed: _rapear,
            style: _relleno(c),
            icon: const Icon(Icons.mic),
            label: const Text('Batallar con la voz'),
          ),
          const SizedBox(height: 8),
          Text(
            'Usa audífonos: así el micrófono oye tu voz y no la pista.',
            style: TextStyle(fontSize: 16, color: c.tinta),
          ),
        ] else
          Text(
            'Este navegador no entiende la voz. Escribe tu verso, o abre '
            'Hipbot en Chrome o Safari para hablar.',
            style: TextStyle(fontSize: 16, color: c.tinta),
          ),
        if (_formato == Formato.libre && _consigna.modo == Modo.ninguno) ...[
          const SizedBox(height: 20),
          Text(
            'O empieza con una de estas:',
            style: TextStyle(fontSize: 16, color: c.tinta),
          ),
          const SizedBox(height: 8),
          for (final ejemplo in _ejemplos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () => _enviar(ejemplo),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.tinta,
                  side: BorderSide(color: c.tinta, width: 2),
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(ejemplo, style: const TextStyle(fontSize: 16)),
              ),
            ),
        ],
      ],
    ),
  );

  Widget _versos(Colores c) => ListView.builder(
    controller: _lista,
    reverse: true,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
    itemCount: _turnos.length,
    itemBuilder: (_, i) {
      final turno = _turnos[_turnos.length - 1 - i];
      final vista = _TurnoVista(
        turno,
        perfil: widget.perfil,
        tildar: widget.cerebro.tildar,
        onOtraRima: i == 0 ? _otraRima : null,
        onEscuchar: i == 0 && _fase == Fase.texto && turno.respuesta != null
            ? () {
                _interrumpir();
                unawaited(
                  _decir([for (final v in turno.respuesta!.versos) v.texto]),
                );
              }
            : null,
      );
      return i == 0 ? Entra(key: ObjectKey(turno), child: vista) : vista;
    },
  );

  ButtonStyle _relleno(Colores c) => FilledButton.styleFrom(
    backgroundColor: c.acento,
    foregroundColor: c.sobreAcento,
    minimumSize: const Size(80, 56),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(
      fontFamily: 'Rubik',
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
  );

  /// Ocupa el lugar del campo de texto mientras se batalla hablando.
  Widget _turnoHablado(Colores c) {
    final escuchando = _fase == Fase.escuchando;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Marcha(
            _compases,
            compas: _pista.compas,
            lineas: _fase == Fase.respondiendo
                ? _finales?.length ?? _medidas
                : _medidas,
            cuenta: _conCuenta,
            rival: _fase == Fase.respondiendo ? _rival.nombre : null,
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: c.tarjeta,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  escuchando ? Icons.mic : Icons.mic_off,
                  color: escuchando ? c.rima : c.tinta,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 110),
                    // Al revés, para que siempre se vea lo último que se oyó.
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Text(switch (_fase) {
                        Fase.escuchando when _oido.isNotEmpty => _oido,
                        Fase.escuchando => switch (_formato.lineas) {
                          null => 'Te escucho, tira tu verso',
                          final n => 'Te escucho, tira tus $n líneas',
                        },
                        Fase.entrada => 'Prepárate…',
                        _ => 'Le toca a ${_rival.nombre}',
                      }, style: TextStyle(fontSize: 17, color: c.tinta)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _silencio,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.tinta,
                    side: BorderSide(color: c.tinta, width: 2),
                    minimumSize: const Size(80, 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Terminar', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: escuchando && _oido.isNotEmpty
                      ? _voz.cerrarVerso
                      : null,
                  style: _relleno(c),
                  child: const Text('Responde'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Lo que se ve al completar las pasadas.
  Widget _final(Colores c) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Se acabó el ${_formato.nombre}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: c.tinta,
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: () => setState(() => _pasadas++),
          style: _relleno(c),
          child: const Text('Otra pasada'),
        ),
      ],
    ),
  );

  /// Cuántas líneas van escritas de las que pide el formato.
  Widget _cuenta(Colores c, int pedidas) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: ListenableBuilder(
        listenable: _campo,
        builder: (_, _) => Text(
          '${lineasDe(_campo.text).length} de $pedidas líneas',
          style: TextStyle(fontSize: 16, color: c.tinta),
        ),
      ),
    ),
  );

  Widget _entrada(Colores c) => Column(
    children: [
      if (_formato.lineas case final n?) _cuenta(c, n),
      _campoDeVersos(c),
    ],
  );

  Widget _campoDeVersos(Colores c) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _campo,
            focusNode: _foco,
            // Al corregir, el aviso ya no dice la verdad.
            onChanged: (_) {
              if (_aviso != null) setState(() => _aviso = null);
            },
            maxLength: 120 * (_formato.lineas ?? 8),
            minLines: 1,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.newline,
            style: TextStyle(fontSize: 17, color: c.tinta),
            cursorColor: c.rima,
            decoration: InputDecoration(
              hintText: _formato == Formato.libre
                  ? 'Tira tu verso'
                  : 'Tira tus versos',
              hintStyle: TextStyle(color: c.tinta.withValues(alpha: 0.65)),
              counterText: '',
              filled: true,
              fillColor: c.tarjeta,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: c.tinta, width: 2),
              ),
            ),
          ),
        ),
        if (_voz.puedeEscuchar)
          IconButton(
            onPressed: _pensando ? null : _rapear,
            color: c.tinta,
            tooltip: 'Batallar con la voz',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 56),
            icon: const Icon(Icons.mic, size: 28),
          )
        else
          const SizedBox(width: 8),
        FilledButton(
          onPressed: _pensando ? null : () => _enviar(_campo.text),
          style: _relleno(c),
          child: const Text('Rimar'),
        ),
      ],
    ),
  );
}

class _TurnoVista extends StatelessWidget {
  const _TurnoVista(
    this.turno, {
    required this.perfil,
    required this.tildar,
    this.onOtraRima,
    this.onEscuchar,
  });

  final Turno turno;
  final Perfil perfil;
  final Tildar tildar;

  /// Solo el último turno permite pedir otra rima.
  final VoidCallback? onOtraRima;

  /// Hace que el bot diga su respuesta en voz alta.
  final VoidCallback? onEscuchar;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final r = turno.respuesta;
    final rima = r != null && r.versos.any((v) => v.rima != null);
    final puntajes = r == null || r.crisis ? null : turno.puntajes(tildar);
    List<Tramo> colores(int i) => r?.colores.elementAtOrNull(i) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r != null && !r.crisis)
                _Guardar(
                  RimaGuardada(turno.lineas.join('\n'), delBot: false),
                  perfil,
                )
              else
                const SizedBox(width: 48),
              Flexible(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.verso,
                    borderRadius: _globo(deUsuario: true),
                  ),
                  child: _Estrofa([
                    for (final (i, linea) in turno.lineas.indexed)
                      Verso(
                        linea,
                        estilo: TextStyle(
                          fontSize: 17,
                          height: 1.3,
                          color: c.versoTexto,
                        ),
                        tramos: colores(i),
                      ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        if (puntajes case (final mios, _))
          Align(
            alignment: Alignment.centerRight,
            child: Puntos(
              mios,
              lineas: turno.lineas,
              colores: [
                for (var i = 0; i < turno.lineas.length; i++) colores(i),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: c.tarjeta,
                    borderRadius: _globo(deUsuario: false),
                    border: Border.all(color: c.acento, width: 2),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (r == null)
                          Text(
                            'Buscando la rima…',
                            style: TextStyle(fontSize: 16, color: c.tinta),
                          )
                        else if (r.crisis)
                          Text(
                            r.versos.first.texto,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.45,
                              color: c.tinta,
                            ),
                          )
                        else
                          Entra(
                            key: ObjectKey(r),
                            child: _Estrofa([
                              for (final (i, verso) in r.versos.indexed)
                                Verso(
                                  verso.texto,
                                  estilo: TextStyle(
                                    fontFamily: 'Bowlby One',
                                    fontSize: r.versos.length > 2 ? 17 : 20,
                                    height: 1.25,
                                    color: c.tinta,
                                  ),
                                  tramos: colores(turno.lineas.length + i),
                                ),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (rima)
                _Guardar(
                  RimaGuardada(
                    [for (final v in r.versos) v.texto].join('\n'),
                    delBot: true,
                  ),
                  perfil,
                )
              else
                const SizedBox(width: 48),
            ],
          ),
        ),
        if (puntajes case (_, final suyos))
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Puntos(
                  suyos,
                  lineas: [for (final v in r!.versos) v.texto],
                  colores: r.colores.skip(turno.lineas.length).toList(),
                ),
                for (final (accion, nombre) in [
                  (onOtraRima, 'Otra rima'),
                  (onEscuchar, 'Escuchar'),
                ])
                  if (accion != null)
                    TextButton(
                      onPressed: accion,
                      style: TextButton.styleFrom(
                        foregroundColor: c.tinta,
                        minimumSize: const Size(48, 48),
                        textStyle: const TextStyle(
                          fontFamily: 'Rubik',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      child: Text(nombre),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Un globo con la esquina en punta hacia quien habla.
BorderRadius _globo({required bool deUsuario}) => BorderRadius.only(
  topLeft: const Radius.circular(18),
  topRight: const Radius.circular(18),
  bottomLeft: Radius.circular(deUsuario ? 18 : 3),
  bottomRight: Radius.circular(deUsuario ? 3 : 18),
);

/// Los versos de un turno, uno debajo del otro. El espacio entre ellos los
/// distingue de un verso largo que ocupa dos renglones.
class _Estrofa extends StatelessWidget {
  const _Estrofa(this.versos);

  final List<Widget> versos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: versos,
  );
}

/// Marcador para guardar un verso en el perfil, o quitarlo.
class _Guardar extends StatelessWidget {
  const _Guardar(this.rima, this.perfil);

  final RimaGuardada rima;
  final Perfil perfil;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final guardada = perfil.tiene(rima);
      return IconButton(
        onPressed: () =>
            guardada ? perfil.quitarRima(rima) : perfil.guardarRima(rima),
        isSelected: guardada,
        color: Colores.de(context).tinta,
        tooltip: switch ((guardada, rima.delBot)) {
          (true, _) => 'Quitar de guardadas',
          (false, true) => 'Guardar la rima de Hipbot',
          (false, false) => 'Guardar mi verso',
        },
        icon: Icon(guardada ? Icons.bookmark : Icons.bookmark_border),
      );
    },
  );
}
