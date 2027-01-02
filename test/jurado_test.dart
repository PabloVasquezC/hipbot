import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/estrofa.dart';
import 'package:hipbot/cerebro/jurado.dart';
import 'package:hipbot/cerebro/puntaje.dart';
import 'package:hipbot/evento/evento.dart';

Tirada tirar(List<String> lineas, {bool abre = false}) =>
    Tirada(lineas, puntuar(lineas), abre: abre);

void main() {
  const rimada = [
    'la letra completa y concreta',
    'mi meta es la rima que aprieta',
  ];
  const suelta = ['hola cómo estás', 'me gusta mucho la música de este lugar'];

  Map<Juez, Voto> votos(Resultado r) => {
    for (final f in r.fallos) f.juez: f.voto,
  };

  test('gana quien rima más, usa recursos y mide parejo', () {
    final r = juzgar([tirar(rimada)], [tirar(suelta)], rival: 'Dora');
    expect(votos(r).values, everyElement(Voto.usuario));
    expect(r.ganador, Voto.usuario);
    expect(
      anunciar(r, mc: '', rival: 'Dora'),
      'Por decisión unánime, ¡ganas tú!',
    );
    expect(r.fallos[1].motivo, contains('rima interna'));
    expect(r.fallos[1].motivo, contains('Dora 0.'));
  });

  test('es justo: al cambiar los lados, cambia el ganador', () {
    final r = juzgar([tirar(suelta)], [tirar(rimada)], rival: 'Dora');
    expect(r.ganador, Voto.rival);
    expect(
      anunciar(r, mc: 'Pablo', rival: 'Dora'),
      'Por decisión unánime, ¡gana Dora!',
    );
  });

  test('lo mismo de los dos lados es réplica', () {
    final r = juzgar([tirar(rimada)], [tirar(rimada)], rival: 'Dora');
    expect(votos(r).values, everyElement(Voto.replica));
    expect(r.ganador, Voto.replica);
  });

  test('tirar más líneas no da ventaja', () {
    final r = juzgar(
      [tirar(rimada), tirar(rimada)],
      [tirar(rimada)],
      rival: 'Dora',
    );
    expect(r.ganador, Voto.replica);
  });

  test('el verso que abre no se castiga, y uno solo no se mide', () {
    final r = juzgar(
      [
        tirar(['soy el rey de la calle'], abre: true),
      ],
      [
        tirar(['te doy cada detalle']),
      ],
      rival: 'Dora',
    );
    expect(votos(r)[Juez.rima], Voto.replica);
    expect(votos(r)[Juez.medida], Voto.replica);
  });

  test('dos votos contra uno, o uno y dos réplicas, ya deciden', () {
    Resultado con(List<Voto> votos) => Resultado([
      for (final (i, v) in votos.indexed)
        (juez: Juez.values[i], voto: v, motivo: ''),
    ]);
    String dice(List<Voto> v) => anunciar(con(v), mc: 'Pablo', rival: 'Dora');
    expect(
      dice([Voto.usuario, Voto.rival, Voto.usuario]),
      'Por dos votos contra uno, ¡gana Pablo!',
    );
    expect(
      dice([Voto.replica, Voto.rival, Voto.replica]),
      'Por un voto contra ninguno, ¡gana Dora!',
    );
    expect(con([Voto.replica, Voto.rival, Voto.usuario]).ganador, Voto.replica);
  });

  test('la host presenta a los dos, el lugar y el formato', () {
    final dicho = presentar(
      mc: 'Pablo',
      rival: 'Dora',
      lugar: Lugar.azotea,
      formato: Formato.cuatro,
      pasadas: 2,
    );
    expect(dicho, contains('en la azotea'));
    expect(dicho, contains('De un lado, Pablo; del otro, Dora'));
    expect(dicho, contains('4x4 a dos pasadas'));
  });
}
