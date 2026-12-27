/// Las grabaciones del usuario, guardadas en su navegador con IndexedDB.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _cajon = 'pistas';

class Deposito {
  /// Si el navegador no deja guardar, duran hasta cerrar la página.
  final _aMano = <String, Uint8List>{};
  Future<web.IDBDatabase>? _base;

  static Future<T> _esperar<T extends JSAny?>(web.IDBRequest pedido) {
    final listo = Completer<T>();
    pedido
      ..onsuccess = ((web.Event _) => listo.complete(pedido.result as T)).toJS
      ..onerror = ((web.Event _) {
        listo.completeError(StateError('${pedido.error?.message}'));
      }).toJS;
    return listo.future;
  }

  Future<web.IDBObjectStore> _abrir(String modo) async {
    final base = await (_base ??= () {
      final pedido = web.window.indexedDB.open('hipbot', 1);
      pedido.onupgradeneeded = ((web.Event _) {
        (pedido.result as web.IDBDatabase).createObjectStore(_cajon);
      }).toJS;
      return _esperar<web.IDBDatabase>(pedido);
    }());
    return base.transaction(_cajon.toJS, modo).objectStore(_cajon);
  }

  Future<void> guardar(String id, Uint8List bytes) async {
    _aMano[id] = bytes;
    final cajon = await _abrir('readwrite');
    await _esperar<JSAny?>(cajon.put(bytes.toJS, id.toJS));
    _aMano.remove(id);
  }

  Future<Uint8List?> leer(String id) async {
    if (_aMano[id] case final bytes?) return bytes;
    final cajon = await _abrir('readonly');
    return (await _esperar<JSUint8Array?>(cajon.get(id.toJS)))?.toDart;
  }

  Future<void> conservar(Set<String> ids) async {
    _aMano.removeWhere((id, _) => !ids.contains(id));
    final cajon = await _abrir('readwrite');
    final todas = await _esperar<JSArray<JSString>>(cajon.getAllKeys());
    for (final id in todas.toDart) {
      if (!ids.contains(id.toDart)) cajon.delete(id);
    }
  }
}
