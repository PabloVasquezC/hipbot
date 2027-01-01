import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

import 'enlace.dart';

AbrirEnlace? get abrirEnlaceLocal =>
    (codigo) async => _EntrePestanas('duelo-$codigo');

/// La demora simulada, en milisegundos: una base y lo que puede variar.
const _base = int.fromEnvironment('DUELO_DEMORA', defaultValue: 150);
const _varia = int.fromEnvironment('DUELO_VARIA', defaultValue: 100);

class _EntrePestanas implements Enlace {
  _EntrePestanas(String nombre) : _canal = web.BroadcastChannel(nombre) {
    _canal.onmessage = ((web.MessageEvent e) {
      final texto = (e.data! as JSString).toDart;
      // Un servidor entrega en orden: el que se atrasa, atrasa a los demás.
      final demora = Duration(milliseconds: _base + _azar.nextInt(_varia + 1));
      final llega = DateTime.now().add(demora);
      if (llega.isAfter(_ultima)) _ultima = llega;
      Timer(_ultima.difference(DateTime.now()), () {
        if (_llegan.isClosed) return;
        _llegan.add((jsonDecode(texto) as Map).cast());
      });
    }).toJS;
  }

  final web.BroadcastChannel _canal;
  final _azar = Random();
  final _llegan = StreamController<Map<String, Object?>>.broadcast();
  var _ultima = DateTime.now();

  @override
  Stream<Map<String, Object?>> get mensajes => _llegan.stream;

  @override
  void enviar(Map<String, Object?> mensaje) =>
      _canal.postMessage(jsonEncode(mensaje).toJS);

  @override
  Future<void> cerrar() async {
    _canal.close();
    await _llegan.close();
  }
}
