import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/pares.dart';
import 'package:hipbot/cerebro/rimario.dart';
import 'package:hipbot/pantallas/colorear.dart';

void main() {
  /// Cada verso con lo pintado entre corchetes: «la [a:ca][e:lle]».
  List<String> pintar(List<String> versos, {String? esquema}) {
    final r = buscarRimas(versos, esquema: esquema);
    return [
      for (final (i, v) in versos.indexed)
        () {
          var salida = '', hasta = 0;
          for (final t in r.tramos[i]) {
            salida +=
                '${v.substring(hasta, t.inicio)}[${t.timbre.nombre}:'
                '${v.substring(t.inicio, t.fin)}]';
            hasta = t.fin;
          }
          return salida + v.substring(hasta);
        }(),
    ];
  }

  test('pinta cada sílaba según su vocal y deja en blanco lo que no rima', () {
    expect(pintar(['duermo en la calle', 'busco un detalle']), [
      'duermo en la [a:ca][e:lle]',
      'busco un de[a:ta][e:lle]',
    ]);
    expect(pintar(['duermo en la calle', 'busco un camino']), [
      'duermo en la calle',
      'busco un camino',
    ]);
  });

  test('el acento tiene que caer en el mismo lugar', () {
    expect(buscarRimas(['un canto', 'mi cantó']).vacio, isTrue);
    expect(buscarRimas(['mi hábito', 'tu grito']).vacio, isTrue);
  });

  test('repetir la palabra no es rimar, ni lo son las palabras sin acento', () {
    expect(buscarRimas(['veo la calle', 'piso tu calle']).vacio, isTrue);
    expect(buscarRimas(['de la luz', 'que las mil']).vacio, isTrue);
  });

  test('las rimas de adentro cuentan solo de cerca', () {
    const lejos = ['mi camino gris', 'tú sol', 'su destino azul'];
    expect(buscarRimas(lejos).consonantes, isEmpty);
    expect(buscarRimas([lejos[0], lejos[2]]).consonantes, [
      ['camino', 'destino'],
    ]);
  });

  test('los diptongos llevan su color solo si riman con otro igual', () {
    expect(pintar(['la cuerda', 'se acuerda']).first, contains('[ue:cuer]'));
    expect(pintar(['la cuerda', 'tan lerda']).first, contains('[e:cuer]'));
    // Lo que rima de lleno se ve de un solo color.
    final iones = pintar(['mi canción', 'tu pasión', 'su corazón']);
    expect(iones.join(), isNot(contains('ie:')));
    expect(iones.last, contains('[o:zón]'));
  });

  test('marca los juegos de palabras cortados en otro lugar', () {
    final r = buscarRimas(['hablo con sentido', 'niño consentido']);
    expect(r.juegos.single.una, 'con sentido');
    expect(r.juegos.single.otra, 'consentido');
    expect(r.tramos.first.where((t) => t.juego), hasLength(4));
    // Mismos cortes: suena igual, pero no es un juego.
    expect(buscarRimas(['una casa', 'la casa']).juegos, isEmpty);
  });

  test('con esquema solo pinta los finales de la misma letra', () {
    expect(
      pintar(['camino y destino', 'casa', 'mezquino', 'masa'], esquema: 'a-a-'),
      ['camino y des[i:ti][o:no]', 'casa', 'mez[i:qui][o:no]', 'masa'],
    );
  });

  test('el ejemplo muestra todos los tipos de rima', () {
    final r = buscarRimas(letraDeEjemplo.split('\n'));
    expect(r.juegos, isNotEmpty);
    expect(r.multisilabicas, isNotEmpty);
    expect(r.consonantes, isNotEmpty);
    expect(r.asonantes, isNotEmpty);
    expect({
      for (final t in r.tramos.expand((t) => t)) t.timbre,
    }, contains(Timbre.ue));
  });

  test('aguanta números, préstamos, tildes sueltas y vacíos', () {
    expect(buscarRimas([]).vacio, isTrue);
    expect(buscarRimas(['', 'xd', '...']).vacio, isTrue);
    expect(pintar(['tengo flow', 'doy un show']), [
      'tengo [o:flow]',
      'doy un [o:show]',
    ]);
    expect(buscarRimas(['cancio\u0301n 20', 'mucha gente']).vacio, isFalse);
  });
}
