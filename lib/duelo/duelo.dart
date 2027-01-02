/// Un duelo entre dos personas: la sala, las reglas, los turnos y la voz.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../cerebro/cerebro.dart';
import '../cerebro/estrofa.dart';
import '../voz/pistas.dart';
import '../voz/rapeo.dart';
import '../voz/rivales.dart';
import '../voz/voz.dart';
import 'cabina.dart';
import 'compases.dart';
import 'enlace.dart';
import 'sonido.dart';

/// Quién batalla y con qué personaje. En el modo con bots, el personaje rapea.
class Mc {
  const Mc(this.nombre, this.personaje);

  factory Mc.leer(Map<String, Object?> d) {
    final nombre = '${d['nombre'] ?? ''}'.trim();
    return Mc(
      nombre.isEmpty
          ? 'Tu rival'
          : String.fromCharCodes(nombre.runes.take(largoDeNombre)),
      Rival.values.asNameMap()[d['personaje']] ?? Rival.hipbot,
    );
  }

  static const largoDeNombre = 24;

  final String nombre;
  final Rival personaje;

  Map<String, Object?> anotar() => {
    'nombre': nombre,
    'personaje': personaje.name,
  };
}

@immutable
class Reglas {
  const Reglas({
    this.formato = Formato.cuatro,
    this.pasadas = 2,
    this.conBots = false,
    this.pista = Pista.boombap,
  });

  /// Lanza [FormatException] si vienen de una versión que no se entiende.
  factory Reglas.leer(Map<String, Object?> d) {
    final formato = Formato.values.asNameMap()[d['formato']];
    final pista = Pista.values.where((p) => p.id == d['pista']).firstOrNull;
    final pasadas = d['pasadas'];
    if (formato?.lineas == null ||
        pista == null ||
        pasadas is! num ||
        pasadas < 1 ||
        pasadas > 8) {
      throw const FormatException('Reglas desconocidas');
    }
    return Reglas(
      formato: formato!,
      pasadas: pasadas.toInt(),
      conBots: d['conBots'] == true,
      pista: pista,
    );
  }

  final Formato formato;
  final int pasadas;
  final bool conBots;
  final Pista pista;

  Reglas con({Formato? formato, int? pasadas, bool? conBots, Pista? pista}) =>
      Reglas(
        formato: formato ?? this.formato,
        pasadas: pasadas ?? this.pasadas,
        conBots: conBots ?? this.conBots,
        pista: pista ?? this.pista,
      );

  Map<String, Object?> anotar() => {
    'formato': formato.name,
    'pasadas': pasadas,
    'conBots': conBots,
    'pista': pista.id,
  };

  Reparto get reparto => Reparto(
    lineas: formato.lineas!,
    pasadas: pasadas,
    conBots: conBots,
    compas: pista.compas,
  );
}

enum Paso {
  /// Falta que llegue el otro.
  esperando,

  /// Están los dos, y se eligen las reglas.
  sala,
  batalla,
  fin,

  /// Se cortó y no se puede seguir: hay que volver a entrar.
  cerrado,
}

/// Una sala nueva. Sin letras que se confunden al dictarlas.
String nuevoCodigo([Random? azar]) {
  const letras = 'ABCDEFGHJKLMNPQRTUVWXYZ2346789';
  final r = azar ?? Random.secure();
  return [for (var i = 0; i < 6; i++) letras[r.nextInt(letras.length)]].join();
}

/// Graba el verso de un bot, listo para sonar.
typedef Grabar = Future<Float32List> Function(String verso, Rival, Pista);

class Duelo extends ChangeNotifier {
  Duelo({
    required this.yo,
    required this.soyAnfitrion,
    required this.codigo,
    required this.cerebro,
    required this.cabina,
    required Enlace enlace,
    required this.grabar,
    this._reglas = const Reglas(),
    Random? azar,
    this._hora = DateTime.now,
  }) : _enlace = enlace,
       _azar = azar ?? Random() {
    _empiezoYo = _azar.nextBool();
    _oye = enlace.mensajes.listen(_recibir, onDone: () => _seCorto(_sinRed));
    _reloj = Timer.periodic(const Duration(milliseconds: 50), (_) => latir());
    if (!soyAnfitrion) _saludar();
  }

  final Mc yo;
  final bool soyAnfitrion;
  final String codigo;
  final Cerebro cerebro;
  final Cabina cabina;
  final Grabar grabar;
  final Random _azar;
  final Enlace _enlace;
  late final StreamSubscription<void> _oye;
  late final Timer _reloj;

  /// Distingue a este teléfono de los demás de la sala.
  late final String _id = [
    for (var i = 0; i < 3; i++) _azar.nextInt(1 << 30).toRadixString(36),
  ].join();
  String? _suId;

  static const _sinRed = 'Se cortó la conexión.';

  var paso = Paso.esperando;
  Mc? otro;

  /// Algo que el usuario tiene que saber.
  String? aviso;

  Reglas _reglas;
  Reglas get reglas => _reglas;

  /// Si empieza el equipo del usuario.
  late bool _empiezoYo;
  bool get empiezoYo => _empiezoYo;

  var _yoListo = false, _otroListo = false, _partiendo = false;
  bool get yoListo => _yoListo;
  bool get otroListo => _otroListo;
  bool get partiendo => _partiendo;

  /// Lo que demora la voz en ir y volver a este equipo, si se midió con palmas.
  double? vueltaMedida;

  /// Los versos de los bots, en el orden de sus tramos.
  var _guion = <List<String>>[];
  final _voces = <String, Float32List>{};

  /// Cambia con cada preparación, para soltar la que quedó vieja.
  var _preparacion = 0;
  Future<void> _preparada = Future.value();

  // La batalla.
  var _tramos = <Tramo>[];

  /// El segundo, en el reloj de la cabina, en que cae el primer compás.
  double _inicio = 0;
  Cortador? _cortador;
  final _programados = <int>{};
  final _dichos = <int>{};

  /// Los compases que se han oído desde el primero. Negativo en la cuenta, y null
  /// si no se está batallando.
  final compases = ValueNotifier<double?>(null);

  List<Tramo> get tramos => _tramos;

  /// El tramo que se está oyendo, o null en la cuenta y en el compás de paso.
  Tramo? get tramo {
    final van = compases.value;
    if (van == null) return null;
    return _tramos.where((t) => van >= t.desde && van < t.hasta).firstOrNull;
  }

  /// El que viene.
  Tramo? get siguiente {
    final van = compases.value ?? -1;
    return _tramos.where((t) => t.desde > van).firstOrNull;
  }

  bool esMio(Tramo t) => t.delPrimero == _empiezoYo;

  /// Quién rapea en [t]: el nombre del MC o el de su bot.
  String quien(Tramo t) {
    final mc = esMio(t) ? yo : otro!;
    if (!t.bot) return mc.nombre;
    return yo.personaje == otro!.personaje
        ? '${mc.personaje.nombre} de ${mc.nombre}'
        : mc.personaje.nombre;
  }

  /// Los versos de [t], si es de un bot.
  List<String> versosDe(Tramo t) => t.bot
      ? _guion.elementAtOrNull(
              _tramos.where((o) => o.bot).toList().indexOf(t),
            ) ??
            const []
      : const [];

  /// Los trozos de voz que llegaron a tiempo y los que no.
  var aTiempo = 0, tarde = 0;

  /// Lo que le sobró al trozo de voz más apurado, en segundos.
  double? margen;

  // Los mensajes

  final DateTime Function() _hora;

  /// Cuándo se supo del otro y cuándo se le avisó algo por última vez.
  late var _supe = _hora(), _avise = _hora();
  Timer? _saludo;

  void _enviar(String tipo, [Map<String, Object?> datos = const {}]) {
    if (paso == Paso.cerrado) return;
    _avise = _hora();
    _enlace.enviar({...datos, 't': tipo, 'de': _id, 'a': ?_suId});
  }

  /// Golpea la puerta hasta que el anfitrión conteste.
  void _saludar() {
    var veces = 0;
    void tocar() {
      if (++veces > 8) {
        _seCorto(
          'No encontré la sala $codigo. Revisa el código y que la otra persona '
          'siga ahí.',
        );
        return;
      }
      _enviar('hola', yo.anotar());
    }

    _saludo = Timer.periodic(const Duration(seconds: 1), (_) => tocar());
    tocar();
  }

  void _recibir(Map<String, Object?> m) {
    final de = m['de'], tipo = m['t'];
    if (paso == Paso.cerrado || de is! String || de == _id) return;
    if (m['a'] case final a? when a != _id) return;
    try {
      if (_suId == null) {
        if (soyAnfitrion && tipo == 'hola' || !soyAnfitrion && tipo == 'sala') {
          _saludo?.cancel();
          _suId = de;
          otro = Mc.leer(m);
          paso = Paso.sala;
        } else if (!soyAnfitrion && tipo == 'llena') {
          return _seCorto('En la sala $codigo ya hay dos personas.');
        } else {
          return;
        }
      } else if (de != _suId) {
        if (soyAnfitrion && tipo == 'hola') {
          _enlace.enviar({'t': 'llena', 'de': _id, 'a': de});
        }
        return;
      }
      _supe = _hora();
      _atender(tipo, m);
    } on Object catch (e) {
      // Lo que manda el otro teléfono puede venir malo o de otra versión.
      debugPrint('Mensaje que no se entiende: $e');
      if (tipo == 'sala') {
        _seCorto('Los dos tienen que usar la misma versión de Hipbot.');
      }
    }
  }

  void _atender(Object? tipo, Map<String, Object?> m) {
    switch (tipo) {
      case 'hola':
        if (paso == Paso.sala) _ponerReglas();
      case 'sala':
        final reglas = Reglas.leer((m['reglas']! as Map).cast());
        final guion = [
          for (final b in m['guion']! as List) (b as List).cast<String>(),
        ];
        // El duelo anterior terminó: el anfitrión quiere otro.
        if (paso == Paso.fin) paso = Paso.sala;
        if (paso != Paso.sala) return;
        _reglas = reglas;
        _guion = guion;
        _version = (m['version']! as num).toInt();
        _empiezoYo = m['empiezaAnfitrion'] != true;
        _yoListo = _otroListo = false;
        _preparar();
        notifyListeners();
      case 'listo':
        // Puede venir de antes de cambiar las reglas.
        if (m['version'] != _version) return;
        _otroListo = true;
        notifyListeners();
      case 'reloj':
        _enviar('hora', {'mando': m['mando'], 'marca': cabina.ahora});
      case 'hora':
        final ida = (m['mando']! as num).toDouble();
        final vuelta = cabina.ahora - ida;
        _relojes.add((
          vuelta,
          (m['marca']! as num).toDouble() - ida - vuelta / 2,
        ));
      case 'partir':
        if (paso != Paso.sala || !_yoListo) return;
        _partir((m['en']! as num).toDouble());
      case 'voz':
        if (paso == Paso.batalla) _oirAlOtro(m);
      case 'corte':
        if (paso == Paso.batalla) {
          _volverALaSala('${otro!.nombre} cortó la batalla.');
        }
      case 'chao':
        _seCorto('${otro!.nombre} se fue de la sala.');
    }
  }

  // La sala

  /// Distingue unas reglas de las siguientes.
  var _version = 0;

  void cambiarReglas(Reglas nuevas) {
    if (!soyAnfitrion || paso != Paso.sala && paso != Paso.esperando) return;
    _reglas = nuevas;
    aviso = null;
    if (_suId != null) _ponerReglas();
    notifyListeners();
  }

  /// Escribe lo que dirán los bots y se lo cuenta todo al otro.
  void _ponerReglas() {
    _version++;
    _yoListo = _otroListo = false;
    _guion = _reglas.conBots ? _escribir() : [];
    _enviar('sala', {
      ...yo.anotar(),
      'reglas': _reglas.anotar(),
      'guion': _guion,
      'empiezaAnfitrion': _empiezoYo,
      'version': _version,
    });
    _preparar();
    notifyListeners();
  }

  /// Los bots se contestan entre ellos. Así todo se sabe antes de empezar, y los dos
  /// teléfonos tienen las voces listas: no se atrasan con la conexión.
  List<List<String>> _escribir() {
    final lineas = _reglas.formato.lineas!;
    final segundo = _empiezoYo ? otro! : yo;
    final dicho = <Respuesta>[];
    var previos = [segundo.personaje.saludo];
    return [
      for (var i = 0; i < 2 * _reglas.pasadas; i++)
        () {
          final versos = cerebro.contestar(previos, dicho, lineas).versos;
          dicho.addAll(versos);
          return previos = [for (final v in versos) v.texto];
        }(),
    ];
  }

  void _preparar() {
    final ronda = ++_preparacion;
    final reglas = _reglas, guion = _guion;
    final primero = _empiezoYo ? yo : otro!, segundo = _empiezoYo ? otro! : yo;
    _voces.clear();
    final primeras = Completer<void>();
    _preparada = () async {
      await cabina.cargar(reglas.pista);
      if (reglas.conBots) await primeras.future;
    }();
    unawaited(_preparada.then((_) {}, onError: (_) {}));
    if (!reglas.conBots) return;
    unawaited(() async {
      for (final (i, bloque) in guion.indexed) {
        final bot = (i.isEven ? primero : segundo).personaje;
        for (final verso in bloque) {
          if (ronda != _preparacion) return;
          try {
            final onda = await grabar(verso, bot, reglas.pista);
            if (ronda != _preparacion) return;
            _voces['${bot.name} $verso'] = onda;
          } catch (e) {
            debugPrint('Un verso del bot irá sin voz: $e');
          }
        }
        // Con el primer bloque listo alcanza: el resto llega mientras se rapea.
        if (i == 0) primeras.complete();
      }
    }());
  }

  /// El usuario está listo. Enciende el micrófono, así que va dentro del toque.
  Future<void> estoyListo() async {
    if (paso != Paso.sala || _partiendo) return;
    final version = _version, ronda = _preparacion;
    _partiendo = true;
    aviso = null;
    notifyListeners();
    try {
      await cabina.abrir();
      await _preparada.timeout(const Duration(seconds: 45));
    } on FallaDeVoz catch (e) {
      aviso = e.falla.mensaje;
    } catch (e) {
      debugPrint('No se pudo preparar: $e');
      aviso = 'No pude cargar la pista o las voces. Prueba de nuevo.';
    }
    if (paso != Paso.sala) return;
    if (aviso != null || ronda != _preparacion) {
      _partiendo = false;
      notifyListeners();
      return;
    }
    _yoListo = true;
    if (soyAnfitrion) {
      await _acordarPartida(version);
    } else {
      _enviar('listo', {'version': _version});
    }
    _partiendo = false;
    notifyListeners();
  }

  /// La demora y la diferencia entre los relojes en cada consulta.
  final _relojes = <(double, double)>[];

  Future<void> _acordarPartida(int version) async {
    _relojes.clear();
    for (var i = 0; i < 6; i++) {
      _enviar('reloj', {'mando': cabina.ahora});
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    for (var i = 0; i < 20 && _relojes.length < 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (paso != Paso.sala || version != _version || !_otroListo) return;
    if (_relojes.length < 4) {
      _yoListo = false;
      aviso = 'La conexión está muy lenta. Prueba de nuevo.';
      return;
    }
    // La consulta más rápida es la que mejor dice la hora del otro.
    _relojes.sort((a, b) => a.$1.compareTo(b.$1));
    final (_, diferencia) = _relojes.first;
    final reparto = _reglas.reparto;
    final primero = cabina.ahora + 1.5 + reparto.compas;
    final segundo = primero + reparto.desfase;
    _enviar('partir', {'en': (_empiezoYo ? segundo : primero) + diferencia});
    _partir(_empiezoYo ? primero : segundo);
  }

  // La batalla

  void _partir(double inicio) {
    _inicio = inicio;
    _tramos = _reglas.reparto.tramos(primero: _empiezoYo);
    _programados.clear();
    _dichos.clear();
    _cortador = null;
    aTiempo = tarde = 0;
    margen = null;
    final pista = _reglas.pista;
    cabina
      ..alOir = _oirme
      ..poner(pista, inicio - pista.compas);
    cabina.sonar(_aLaMedida(baquetas(pista)), inicio - pista.compas - adelanto);
    compases.value = -2;
    paso = Paso.batalla;
    notifyListeners();
  }

  /// Pasa una onda de la app a las muestras que pide la cabina.
  Float32List _aLaMedida(Float32List x) {
    final razon = cabina.hz / hzVoz;
    final y = Float32List(((x.length - 1) * razon).floor());
    for (var i = 0; i < y.length; i++) {
      final p = i / razon, a = p.floor();
      y[i] = x[a] + (x[a + 1] - x[a]) * (p - a);
    }
    return y;
  }

  double _golpe(int compas) => _inicio + compas * _reglas.pista.compas;

  /// Lleva la cuenta de los compases y prepara lo que viene.
  @visibleForTesting
  void latir() {
    if (_suId != null && paso != Paso.cerrado) {
      final ahora = _hora();
      if (ahora.difference(_avise) > const Duration(seconds: 2)) {
        _enviar('sigo');
      }
      // En la sala puede estar en otra app, mandando el código.
      final plazo = Duration(seconds: paso == Paso.batalla ? 9 : 90);
      if (ahora.difference(_supe) > plazo) {
        return _seCorto('Se perdió la conexión con ${otro!.nombre}.');
      }
    }
    if (paso != Paso.batalla) return;
    final antes = tramo;
    final compas = _reglas.pista.compas;
    compases.value = (cabina.ahora - cabina.salida - _inicio) / compas;
    final van = compases.value!;
    for (final (i, t) in _tramos.indexed) {
      if (t.bot) {
        _programarBot(t);
      } else if (esMio(t) && van > t.desde - 0.9 && _programados.add(i)) {
        _abrirMicrofono(t, i);
      }
    }
    if (van > _tramos.last.hasta + 0.5 / compas) return _terminar();
    if (tramo != antes) notifyListeners();
  }

  void _programarBot(Tramo t) {
    final versos = versosDe(t);
    final bot = (esMio(t) ? yo : otro!).personaje;
    for (final (i, verso) in versos.indexed) {
      final golpe = _golpe(t.desde + i);
      final falta = golpe - adelanto - cabina.ahora;
      final clave = t.desde + i;
      if (falta > 3 || falta < -0.05 || _dichos.contains(clave)) continue;
      final onda = _voces['${bot.name} $verso'];
      if (onda == null) continue;
      _dichos.add(clave);
      cabina.sonar(_aLaMedida(onda), golpe - adelanto);
    }
  }

  void _abrirMicrofono(Tramo t, int cual) {
    final anterior = _cortador;
    if (anterior != null && anterior.fuerza < 0.004) {
      aviso = 'Casi no oigo tu micrófono. Acércalo o revisa los audífonos.';
    }
    _cortador = Cortador(
      golpe: _golpe(t.desde) + (vueltaMedida ?? cabina.vuelta),
      dura: t.lineas * _reglas.pista.compas,
      alCortar: (trozo) => _enviar('voz', {...trozo.anotar(), 'k': cual}),
    );
  }

  void _oirme(double cuando, Float32List x, double hz) =>
      _cortador?.oir(cuando, x, hz);

  /// Deja la voz del otro en su compás. El número del tramo es el mismo en los dos
  /// teléfonos, aunque caiga en otro compás.
  void _oirAlOtro(Map<String, Object?> m) {
    final t = _tramos[(m['k']! as num).toInt()];
    if (t.bot || esMio(t)) return;
    final trozo = Trozo.leer(m);
    final (desde, x) = estirar(trozo, cabina.hz);
    // Cae siempre en una muestra exacta, para que los trozos queden pegados.
    final golpe = (_golpe(t.desde) * cabina.hz).roundToDouble();
    final cuando = (golpe + desde) / cabina.hz;
    final sobra = cuando - cabina.ahora;
    sobra > 0.01 ? aTiempo++ : tarde++;
    margen = min(margen ?? sobra, sobra);
    cabina.sonar(x, cuando);
  }

  void _terminar() {
    _pararSonido();
    paso = Paso.fin;
    notifyListeners();
  }

  void _pararSonido() {
    _cortador = null;
    cabina
      ..alOir = null
      ..parar();
    compases.value = null;
  }

  /// Corta la batalla, pero los dos siguen en la sala.
  void cortar() {
    if (paso != Paso.batalla) return;
    _enviar('corte');
    _volverALaSala(null);
  }

  void _volverALaSala(String? motivo) {
    _pararSonido();
    paso = Paso.sala;
    if (soyAnfitrion) _ponerReglas();
    aviso = motivo;
    notifyListeners();
  }

  /// Otra batalla, y esta vez empieza el otro.
  void revancha() {
    if (!soyAnfitrion || paso != Paso.fin) return;
    _empiezoYo = !_empiezoYo;
    paso = Paso.sala;
    _ponerReglas();
  }

  /// Mide con palmas lo que demora el sonido en este equipo, con una cuenta de
  /// dos compases. Falso si no las oyó parejas.
  Future<bool> medirVuelta() async {
    await cabina.abrir();
    const pista = Pista.viejaEscuela;
    final golpe = pista.compas / 4;
    final x = _aLaMedida(baquetas(pista));
    final inicio = cabina.ahora + 0.4 + adelanto;
    final grabado = <Float32List>[];
    double? comienzo;
    cabina.alOir = (cuando, trozo, _) {
      comienzo ??= cuando;
      grabado.add(Float32List.fromList(trozo));
    };
    for (var i = 0; i < 2; i++) {
      cabina.sonar(x, inicio - adelanto + i * pista.compas);
    }
    await Future<void>.delayed(
      Duration(milliseconds: ((1.3 + 2 * pista.compas) * 1000).round()),
    );
    if (paso != Paso.batalla) cabina.alOir = null;
    final desde = comienzo;
    if (desde == null || paso == Paso.cerrado) return false;
    final todo = Float32List(grabado.fold(0, (n, t) => n + t.length));
    var n = 0;
    for (final trozo in grabado) {
      todo.setAll(n, trozo);
      n += trozo.length;
    }
    // Los dos primeros golpes son para agarrar el ritmo.
    final medida = medirPalmas(todo, cabina.hz, [
      for (var i = 2; i < 8; i++) inicio + i * golpe - desde,
    ]);
    if (medida == null) return false;
    vueltaMedida = medida;
    notifyListeners();
    return true;
  }

  void _seCorto(String motivo) {
    if (paso == Paso.cerrado) return;
    _saludo?.cancel();
    _reloj.cancel();
    if (paso == Paso.batalla) _pararSonido();
    paso = Paso.cerrado;
    aviso = motivo;
    notifyListeners();
  }

  @override
  void dispose() {
    _enviar('chao');
    paso = Paso.cerrado;
    _preparacion++;
    _saludo?.cancel();
    _reloj.cancel();
    unawaited(_oye.cancel());
    unawaited(_enlace.cerrar());
    unawaited(cabina.cerrar());
    compases.dispose();
    super.dispose();
  }
}
