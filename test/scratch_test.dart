import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/voz/scratch_nativo.dart';

void main() {
  final canal =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const nombre = MethodChannel('hipbot/scratch');

  test('solo se puede agarrar la última pista, cuando ya se leyó', () async {
    final leidas = <String, Completer<bool>>{};
    canal.setMockMethodCallHandler(nombre, (llamada) {
      return (leidas[llamada.arguments as String] = Completer()).future;
    });
    addTearDown(() => canal.setMockMethodCallHandler(nombre, null));
    final scratch = ScratchNativo();
    final una = scratch.cargar('una');
    final otra = scratch.cargar('otra');
    await pumpEventQueue();
    leidas['una']!.complete(true);
    await una;
    expect(scratch.listo, isFalse);
    leidas['otra']!.complete(true);
    await otra;
    expect(scratch.listo, isTrue);
  });

  test('una pista que no se pudo leer no se agarra, y se reintenta', () async {
    var veces = 0;
    canal.setMockMethodCallHandler(nombre, (_) async => ++veces > 1);
    addTearDown(() => canal.setMockMethodCallHandler(nombre, null));
    final scratch = ScratchNativo();
    await scratch.cargar('una');
    expect(scratch.listo, isFalse);
    await scratch.cargar('una');
    expect(scratch.listo, isTrue);
  });
}
