/// Lo que la app recuerda del usuario. Se guarda solo en su dispositivo.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cerebro/fonetica.dart';
import '../etapas/etapas.dart';
import '../evento/evento.dart';
import '../voz/pistas.dart';
import '../voz/rivales.dart';

/// Una rima que el usuario quiso conservar, suya o del bot.
@immutable
class RimaGuardada {
  const RimaGuardada(this.texto, {required this.delBot});

  final String texto;
  final bool delBot;

  /// En qué lugares de [lineas] están las de esta rima, en orden, o null si
  /// falta alguna.
  List<int>? lugaresEn(List<String> lineas) {
    final lugares = <int>[];
    var desde = 0;
    for (final linea in texto.split('\n')) {
      final lugar = lineas.indexOf(linea, desde);
      if (lugar < 0) return null;
      lugares.add(lugar);
      desde = lugar + 1;
    }
    return lugares;
  }

  @override
  bool operator ==(Object other) =>
      other is RimaGuardada && other.texto == texto && other.delBot == delBot;

  @override
  int get hashCode => Object.hash(texto, delBot);
}

class Perfil extends ChangeNotifier {
  /// [datos] es lo que recibió [guardar] la última vez.
  Perfil({String? datos, this.guardar}) {
    if (datos == null) return;
    try {
      _leer(jsonDecode(datos) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('El perfil guardado no se pudo leer: $e');
      _vaciar();
    }
  }

  static const _clave = 'perfil';

  /// Abre el perfil del dispositivo. Si el navegador no deja guardar, la app
  /// funciona igual y el perfil dura hasta que se cierra.
  static Future<Perfil> abrir() async {
    try {
      final caja = await SharedPreferences.getInstance();
      return Perfil(
        datos: caja.getString(_clave),
        guardar: (datos) => caja.setString(_clave, datos),
      );
    } catch (e) {
      debugPrint('No se puede guardar en este dispositivo: $e');
      return Perfil();
    }
  }

  final Future<void> Function(String datos)? guardar;

  String _nombre = '';
  int _batallas = 0;
  int _versos = 0;
  final _acentos = <Acentuacion, int>{};
  final _lecciones = <String>{};
  final _etapas = <String, int>{};
  final _marcas = <String, int>{};
  final _rimas = <RimaGuardada>[];
  Rival _rival = Rival.hipbot;
  Pista _pista = Pista.boombap;
  final _pistas = <Pista>[];
  Lugar _lugar = Lugar.club;

  /// Nombre de MC, o vacío si todavía no eligió uno.
  String get nombre => _nombre;
  int get batallas => _batallas;

  /// Contra quién y sobre qué pista batalló la última vez.
  Rival get rival => _rival;
  Pista get pista => _pista;

  /// Dónde se batalla.
  Lugar get lugar => _lugar;

  /// Las pistas que trajo el usuario. El sonido de los archivos lo guarda la voz.
  List<Pista> get pistas => List.unmodifiable(_pistas);
  int get versos => _versos;

  /// Cuántos versos cerró con cada tipo de palabra.
  int acentos(Acentuacion a) => _acentos[a] ?? 0;

  bool aprendio(String leccion) => _lecciones.contains(leccion);

  /// Las estrellas de una etapa, o 0 si no la ha superado.
  int estrellas(String etapa) => _etapas[etapa] ?? 0;

  /// El récord de puntos de un entrenamiento, o 0 si no lo ha hecho.
  int marca(String entrenamiento) => _marcas[entrenamiento] ?? 0;

  /// La primera etapa está abierta; las demás, al superar la anterior.
  bool abierta(int lugar) => lugar == 0 || estrellas(etapas[lugar - 1].id) > 0;

  /// Las rimas guardadas, de la más nueva a la más antigua.
  List<RimaGuardada> get rimas => List.unmodifiable(_rimas.reversed);
  bool tiene(RimaGuardada rima) => _rimas.contains(rima);

  /// Lo guardado de un turno: todas sus [lineas] o algunas. Si hay más de una
  /// rima que calza, la más larga.
  RimaGuardada? guardadaDe(List<String> lineas, {required bool delBot}) {
    RimaGuardada? mejor;
    var largo = 0;
    for (final r in _rimas) {
      if (r.delBot != delBot) continue;
      final n = r.lugaresEn(lineas)?.length ?? 0;
      if (n > largo) (mejor, largo) = (r, n);
    }
    return mejor;
  }

  bool get vacio =>
      _nombre.isEmpty &&
      _versos == 0 &&
      _lecciones.isEmpty &&
      _etapas.isEmpty &&
      _marcas.isEmpty &&
      _rimas.isEmpty &&
      _pistas.isEmpty;

  set nombre(String valor) {
    _nombre = valor.trim();
    _cambio();
  }

  set rival(Rival valor) {
    _rival = valor;
    _cambio();
  }

  set lugar(Lugar valor) {
    _lugar = valor;
    _cambio();
  }

  set pista(Pista valor) {
    _pista = valor;
    _cambio();
  }

  /// Suma una pista del usuario, o cambia la que tenga su mismo id, y la elige.
  void guardarPista(Pista pista) {
    final lugar = _pistas.indexWhere((p) => p.id == pista.id);
    lugar < 0 ? _pistas.add(pista) : _pistas[lugar] = pista;
    this.pista = pista;
  }

  /// Quita una pista del usuario y devuelve cómo deshacerlo.
  VoidCallback quitarPista(String id) {
    final lugar = _pistas.indexWhere((p) => p.id == id);
    if (lugar < 0) return () {};
    final quitada = _pistas.removeAt(lugar);
    final estaba = _pista.id == id;
    if (estaba) _pista = Pista.boombap;
    _cambio();
    return () {
      if (_pistas.any((p) => p.id == id)) return;
      _pistas.insert(lugar.clamp(0, _pistas.length), quitada);
      if (estaba && _pista == Pista.boombap) _pista = quitada;
      _cambio();
    };
  }

  /// Anota un verso. [cierre] es su última palabra, si se pudo rimar.
  void anotarVerso({required bool primero, String? cierre}) {
    if (primero) _batallas++;
    _versos++;
    if (cierre != null) {
      final acento = analizar(cierre).acentuacion;
      _acentos[acento] = acentos(acento) + 1;
    }
    _cambio();
  }

  void completarLeccion(String id) {
    if (_lecciones.add(id)) _cambio();
  }

  /// Guarda las estrellas de una etapa si mejoran las que tenía.
  void superarEtapa(String id, int ganadas) {
    if (ganadas <= estrellas(id)) return;
    _etapas[id] = ganadas;
    _cambio();
  }

  /// Guarda los [puntos] de un entrenamiento si son récord, y dice si lo son.
  bool anotarMarca(String entrenamiento, int puntos) {
    if (puntos <= marca(entrenamiento)) return false;
    _marcas[entrenamiento] = puntos;
    _cambio();
    return true;
  }

  /// Guarda una rima. Si va [enVezDe] otra, ocupa su lugar.
  void guardarRima(RimaGuardada rima, {RimaGuardada? enVezDe}) {
    if (rima == enVezDe) return;
    final lugar = enVezDe == null ? -1 : _rimas.indexOf(enVezDe);
    if (tiene(rima)) {
      if (lugar < 0) return;
      _rimas.removeAt(lugar);
    } else {
      lugar < 0 ? _rimas.add(rima) : _rimas[lugar] = rima;
    }
    _cambio();
  }

  /// Quita una rima y devuelve cómo deshacerlo.
  VoidCallback quitarRima(RimaGuardada rima) {
    final lugar = _rimas.indexOf(rima);
    if (lugar < 0) return () {};
    _rimas.removeAt(lugar);
    _cambio();
    return () {
      if (tiene(rima)) return;
      _rimas.insert(lugar.clamp(0, _rimas.length), rima);
      _cambio();
    };
  }

  void borrarTodo() {
    _vaciar();
    _cambio();
  }

  void _vaciar() {
    _nombre = '';
    _batallas = _versos = 0;
    _acentos.clear();
    _lecciones.clear();
    _etapas.clear();
    _marcas.clear();
    _rimas.clear();
    _pistas.clear();
    _rival = Rival.hipbot;
    _pista = Pista.boombap;
    _lugar = Lugar.club;
  }

  void _leer(Map<String, dynamic> d) {
    _nombre = d['nombre'] as String;
    _batallas = d['batallas'] as int;
    _versos = d['versos'] as int;
    (d['acentos'] as Map<String, dynamic>).forEach(
      (k, v) => _acentos[Acentuacion.values.byName(k)] = v as int,
    );
    _lecciones.addAll((d['lecciones'] as List).cast<String>());
    // Los perfiles anteriores a la versión 1.4.0 no traen etapas.
    _etapas.addAll((d['etapas'] as Map? ?? const {}).cast<String, int>());
    // Los anteriores a la 1.16.0 no traen entrenamientos.
    _marcas.addAll((d['marcas'] as Map? ?? const {}).cast<String, int>());
    _rival = Rival.values.asNameMap()[d['rival']] ?? _rival;
    _lugar = Lugar.values.asNameMap()[d['lugar']] ?? _lugar;
    // Los anteriores a la 1.13.0 no traen pistas propias.
    for (final p in d['pistas'] as List? ?? const []) {
      _pistas.add(Pista.leer(p as Map<String, dynamic>));
    }
    // Un video no queda puesto de una vez para otra: se elige de las guardadas.
    for (final p in [...Pista.values, ..._pistas]) {
      if (p.id == d['pista'] && p.youtube == null) _pista = p;
    }
    for (final r in d['rimas'] as List) {
      _rimas.add(
        RimaGuardada(r['texto'] as String, delBot: r['delBot'] as bool),
      );
    }
  }

  void _cambio() {
    notifyListeners();
    guardar
        ?.call(
          jsonEncode({
            'nombre': _nombre,
            'batallas': _batallas,
            'versos': _versos,
            'acentos': {
              for (final MapEntry(:key, :value) in _acentos.entries)
                key.name: value,
            },
            'lecciones': _lecciones.toList(),
            'etapas': _etapas,
            'marcas': _marcas,
            'rival': _rival.name,
            'pista': _pista.id,
            'lugar': _lugar.name,
            'pistas': [for (final p in _pistas) p.anotar()],
            'rimas': [
              for (final r in _rimas) {'texto': r.texto, 'delBot': r.delBot},
            ],
          }),
        )
        .catchError((Object e) => debugPrint('No se guardó el perfil: $e'));
  }
}
