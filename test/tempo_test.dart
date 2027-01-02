import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/tempo.dart';

const hz = 11025;

/// Una batería de rap: bombo, caja en el dos y el cuatro, y platillos.
Float32List bateria({
  required double bpm,
  required double empieza,
  int compases = 16,
  int sinBateria = 0,
  double temblor = 0,
}) {
  final azar = Random(7);
  final x = Float32List(((empieza + compases * 240 / bpm + 0.5) * hz).round());
  void golpe(double segundo, double dura, double Function(double) onda) {
    final desde = ((segundo + temblor * (azar.nextDouble() - 0.5) * 2) * hz)
        .round();
    for (var i = 0; i < dura * hz; i++) {
      final donde = desde + i;
      if (donde < 0 || donde >= x.length) continue;
      x[donde] += onda(i / hz);
    }
  }

  double ruido() => azar.nextDouble() * 2 - 1;
  for (var c = 0; c < compases; c++) {
    double lugar(num s) => empieza + (c * 16 + s) * 15 / bpm;
    // Una nota larga por compás, que también suena en la entrada.
    final tono = [220.0, 174.6, 261.6, 196.0][c % 4];
    golpe(
      lugar(0),
      220 / bpm,
      (t) => 0.15 * sin(2 * pi * tono * t) * min(1, t * 40),
    );
    if (c < sinBateria) continue;
    for (final s in c.isEven ? [0, 7, 10] : [0, 3, 10]) {
      golpe(lugar(s), 0.3, (t) => 0.9 * sin(2 * pi * 55 * t) * exp(-t * 11));
    }
    for (final s in [4, 12]) {
      golpe(lugar(s), 0.2, (t) => 0.6 * ruido() * exp(-t * 18));
    }
    for (var s = 0; s < 16; s += 2) {
      golpe(lugar(s), 0.05, (t) => 0.2 * ruido() * exp(-t * 60));
    }
  }
  return x;
}

/// Lo que se aleja [t] del comienzo de un compás, en segundos.
double error(Tempo t, double empieza) {
  final compas = 240 / t.bpm;
  final resto = (t.primerGolpe - empieza) % compas;
  return min(resto, compas - resto);
}

void main() {
  test('encuentra el tempo y el uno de una grabación', () async {
    for (final (bpm, empieza, intro, temblor) in [
      (90.0, 0.0, 0, 0.0),
      (83.4, 0.71, 0, 0.0),
      (71.0, 2.3, 0, 0.0),
      (97.5, 0.4, 4, 0.0),
      (88.0, 1.1, 0, 0.01),
    ]) {
      final x = bateria(
        bpm: bpm,
        empieza: empieza,
        sinBateria: intro,
        temblor: temblor,
      );
      final huella = await Huella.de(x, hz);
      final t = (await detectarTempo(huella))!;
      final caso = '$bpm desde $empieza: ${t.bpm} ${t.primerGolpe}';
      expect(t.bpm, closeTo(bpm, 0.02), reason: caso);
      expect(error(t, empieza), lessThan(0.012), reason: caso);
      expect(t.seguro, isTrue, reason: caso);
      expect(huella.empieza, closeTo(empieza, 0.03));
    }
  });

  test('avisa cuando no hay ritmo o la grabación es muy corta', () async {
    final azar = Random(1);
    final ruido = Float32List.fromList([
      for (var i = 0; i < 40 * hz; i++) azar.nextDouble() - 0.5,
    ]);
    expect((await detectarTempo(await Huella.de(ruido, hz)))?.seguro, isFalse);
    final corta = bateria(bpm: 90, empieza: 0, compases: 2);
    expect(await detectarTempo(await Huella.de(corta, hz)), isNull);
  });

  test('entiende un bucle de cuatro compases', () async {
    for (final bpm in [71.0, 90.0, 102.0]) {
      final x = bateria(bpm: bpm, empieza: 0, compases: 4);
      final t = (await detectarTempo(await Huella.de(x, hz)))!;
      expect(t.bpm, closeTo(bpm, 0.05));
      expect(error(t, 0), lessThan(0.012), reason: '$bpm');
    }
  });

  test(
    'los toques mandan sobre dónde está el uno, y se afinan solos',
    () async {
      final huella = await Huella.de(bateria(bpm: 90, empieza: 0.5), hz);
      final azar = Random(3);
      // Toca desde el segundo golpe, con hasta 30 milésimas de error.
      final toques = [
        for (var i = 0; i < 12; i++)
          0.5 + (9 + i) * 60 / 90 + (azar.nextDouble() - 0.5) * 0.06,
      ];
      final marcado = tempoDeToques(toques)!;
      expect(marcado.bpm, closeTo(90, 1.5));
      final t = (await detectarTempo(huella, cerca: marcado))!;
      expect(t.bpm, closeTo(90, 0.02));
      expect(error(t, 0.5 + 60 / 90), lessThan(0.012));
    },
  );

  test('los toques se leen al doble, con saltos, o no se leen', () {
    // A 140 se rapea a 70, y el uno cae cada ocho toques.
    final rapidos = [for (var i = 0; i < 32; i++) 3 + i * 60 / 140];
    final t = tempoDeToques(rapidos)!;
    expect(t.bpm, 70);
    expect(error(t, 3), lessThan(0.001));
    // Con un golpe saltado da lo mismo.
    expect(tempoDeToques([...rapidos]..removeAt(9))!.bpm, 70);
    expect(tempoDeToques(rapidos.sublist(0, 5)), isNull);
    expect(tempoDeToques([0, 1, 5.6, 6, 6.1, 9, 9.2, 14, 20]), isNull);
  });

  test('tres tandas repartidas dejan el pulso firme a los dos minutos', () {
    final azar = Random(4);
    double temblor() =>
        0.025 *
        sqrt(-2 * log(1 - azar.nextDouble())) *
        cos(2 * pi * azar.nextDouble());
    for (final bpm in [70.0, 83.4, 88.0, 92.31, 97.5, 106.0]) {
      final golpe = 60 / bpm;
      final errores = <double>[];
      var perdidas = 0;
      for (var vez = 0; vez < 200; vez++) {
        List<double> tanda(int desde, int cuantos) => [
          for (var i = 0; i < cuantos; i++) 5 + (desde + i) * golpe + temblor(),
        ];
        // La segunda, unos 20 segundos después; la tercera, otros 50 después.
        final t = tempoDeToques(tanda(0, 16), [
          tanda(16 + 20 ~/ golpe, 8),
          tanda(24 + 70 ~/ golpe, 8),
        ]);
        if (t == null) {
          perdidas++;
          continue;
        }
        // Un compás de dos minutos más adelante, contado desde el primer uno.
        final n = (120 / (4 * golpe)).round();
        final cae = t.primerGolpe + n * 240 / t.bpm;
        final vueltas = ((t.primerGolpe - 5) / (4 * golpe)).round();
        errores.add((cae - 5 - (n + vueltas) * 4 * golpe).abs());
      }
      errores.sort();
      final n = errores.length;
      expect(perdidas, lessThan(3), reason: '$bpm');
      expect(errores[n ~/ 2], lessThan(0.025), reason: '$bpm');
      expect(errores[n * 9 ~/ 10], lessThan(0.06), reason: '$bpm');
    }
  });

  test('la segunda tanda puede ir al doble, pero no a otro tempo', () {
    List<double> tanda(double desde, double salto, int n) => [
      for (var i = 0; i < n; i++) desde + i * salto,
    ];
    final primera = tanda(2, 0.75, 16);
    final t = tempoDeToques(primera, [tanda(2 + 50.5 * 0.75, 0.375, 10)])!;
    expect(t.bpm, 80);
    expect(error(t, 2), lessThan(0.001));
    expect(tempoDeToques(primera, [tanda(40, 0.6, 10)]), isNull);
    expect(tempoDeToques(primera, [tanda(2 + 50.45 * 0.75, 0.75, 8)]), isNull);
  });

  test('el bucle da vueltas de compases enteros', () {
    const p = Pista.propia(id: 'a', nombre: 'a', bpm: 120, primerGolpe: 0.5);
    expect(p.bucle(10), (0.5, 8.5));
    // Si el archivo no alcanza para un compás, se repite entero.
    expect(p.bucle(1.5), (0, 1.5));
    expect(p.con(fin: 7).bucle(10), (0.5, 6.5));
  });

  test('reconoce los links de YouTube', () {
    for (final link in [
      'https://www.youtube.com/watch?v=M7lc1UVf-VE&t=10s',
      'youtu.be/M7lc1UVf-VE?si=abc',
      'https://m.youtube.com/shorts/M7lc1UVf-VE',
      'https://music.youtube.com/watch?v=M7lc1UVf-VE',
    ]) {
      expect(videoDe(link), 'M7lc1UVf-VE', reason: link);
    }
    for (final link in ['', 'hola', 'https://vimeo.com/1', 'youtube.com/']) {
      expect(videoDe(link), isNull, reason: link);
    }
  });

  test('cada pista tiene su archivo, y las de productores su crédito', () {
    for (final p in Pista.values) {
      expect(File('assets/${p.archivo}').existsSync(), isTrue, reason: p.id);
    }
    final fichas = [
      for (final f in jsonDecode(
        File('herramientas/pistas_reales.json').readAsStringSync(),
      ))
        f as Map<String, dynamic>,
    ];
    expect(
      {for (final p in Pista.reales) p.id},
      {for (final f in fichas) f['archivo']},
    );
    for (final p in Pista.reales) {
      final f = fichas.firstWhere((f) => f['archivo'] == p.id);
      expect((p.bpm, p.credito!.autor), (f['bpm'], f['autor']), reason: p.id);
      // Solo atribución: nada de «no comercial» ni «sin cambios».
      expect(p.credito!.licencia, contains('/licenses/by/'), reason: p.id);
      expect(p.aVelocidad(1.1).archivo, p.archivo);
    }
  });

  test('las pistas propias se guardan y se borran', () {
    String? datos;
    final perfil = Perfil(guardar: (d) async => datos = d);
    const mia = Pista.propia(
      id: 'propia-1',
      nombre: 'Mía',
      bpm: 92.5,
      primerGolpe: 0.25,
      fin: 60,
      nivel: 0.8,
    );
    perfil.guardarPista(mia);
    final otro = Perfil(datos: datos, guardar: (d) async => datos = d);
    expect(otro.pista, mia);
    expect(otro.pistas, [mia]);
    otro.guardarPista(mia.con(bpm: 93));
    expect(otro.pistas.single.bpm, 93);
    otro.quitarPista(mia.id);
    expect(Perfil(datos: datos).pista, Pista.inicial);
    expect(Perfil(datos: datos).pistas, isEmpty);
  });

  test('a otra velocidad cambia el compás, no la grabación', () {
    const mia = Pista.propia(id: 'a', nombre: 'A', bpm: 100, primerGolpe: 0.5);
    final rapida = mia.aVelocidad(1.25);
    expect(rapida.tempo, 125);
    expect(rapida.compas, closeTo(mia.compas / 1.25, 1e-9));
    expect(rapida.bucle(60), mia.bucle(60));
    expect(rapida, isNot(mia));
    expect(rapida.aVelocidad(1), mia);
    expect(Pista.leer(rapida.anotar()), mia);
    expect(Pista.viejaEscuela.aVelocidad(1.1).archivo, contains('vieja_'));
  });

  test('un video no queda puesto al volver, pero sí guardado', () {
    String? datos;
    const video = Pista.propia(
      id: 'propia-2',
      nombre: 'Base',
      bpm: 90,
      youtube: 'M7lc1UVf-VE',
    );
    final perfil = Perfil(guardar: (d) async => datos = d)..guardarPista(video);
    expect(perfil.pista, video);
    final otro = Perfil(datos: datos);
    expect(otro.pista, Pista.inicial);
    expect(otro.pistas, [video]);

    final deshacer = perfil.quitarPista(video.id);
    expect(perfil.pista, Pista.inicial);
    expect(perfil.pistas, isEmpty);
    deshacer();
    expect(perfil.pista, video);
    expect(perfil.pistas, [video]);
  });
}
