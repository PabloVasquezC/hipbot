import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/duelo/enlace_servidor.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lo justo del servidor de Supabase: abre canales y reparte lo que llega a los
/// demás.
Future<HttpServer> _servir() async {
  final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final todos = <WebSocket>[];
  servidor.listen((pedido) async {
    final cable = await WebSocketTransformer.upgrade(pedido);
    todos.add(cable);
    cable.listen((texto) {
      final m = jsonDecode(texto as String);
      // La versión 2 manda una lista, y la 1, un mapa.
      final lista = m is List;
      final (unido, ref, tema, evento, datos) = lista
          ? (m[0], m[1], m[2], m[3], m[4])
          : (m['join_ref'], m['ref'], m['topic'], m['event'], m['payload']);
      String sobre(Object? u, Object? r, String e, Object? d) => jsonEncode(
        lista
            ? [u, r, tema, e, d]
            : {
                'join_ref': u,
                'ref': r,
                'topic': tema,
                'event': e,
                'payload': d,
              },
      );
      if (evento == 'broadcast') {
        for (final otro in todos.where((c) => c != cable)) {
          otro.add(sobre(null, null, 'broadcast', datos));
        }
        return;
      }
      cable.add(
        sobre(unido, ref, 'phx_reply', {
          'status': 'ok',
          'response': {'postgres_changes': <Object>[]},
        }),
      );
    }, onDone: () => todos.remove(cable));
  });
  return servidor;
}

void main() {
  test('lo que manda uno le llega al otro, y no a sí mismo', () async {
    final servidor = await _servir();
    SupabaseClient cliente() => SupabaseClient(
      'http://localhost:${servidor.port}',
      'clave',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final uno = cliente(), dos = cliente();
    final a = await EnlaceEnLinea.abrir(uno, 'ABC234');
    final b = await EnlaceEnLinea.abrir(dos, 'ABC234');
    final enA = <Object?>[], enB = <Object?>[];
    a.mensajes.listen(enA.add);
    b.mensajes.listen(enB.add);
    final voz = 'x' * 4000;
    a.enviar({'t': 'voz', 'd': -9600, 'm': voz});
    b.enviar({'t': 'sigo'});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(enB, [
      {'t': 'voz', 'd': -9600, 'm': voz},
    ]);
    expect(enA, [
      {'t': 'sigo'},
    ]);
    await a.cerrar();
    await b.cerrar();
    await uno.dispose();
    await dos.dispose();
    await servidor.close(force: true);
  });
}
