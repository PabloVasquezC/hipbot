import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/fonetica.dart';

String partes(String palabra) {
  final s = analizar(palabra);
  return [
    for (var i = 0; i < s.silabas.length; i++)
      (i == s.tonica ? '*' : '') + s.silabas[i].map((f) => f.sonido).join(),
  ].join('-');
}

void main() {
  test('separa sílabas y encuentra el acento', () {
    const casos = {
      'casa': '*ka-sa', 'canción': 'kan-*sion', 'reloj': 'rre-*loj',
      'poeta': 'po-*e-ta', 'día': '*di-a', 'ciudad': 'siu-*dad',
      'instrumento': 'ins-tru-*men-to', 'estoy': 'es-*toi',
      'guitarra': 'gi-*ta-rra', 'murciélago': 'mur-*sie-la-go',
      'ahora': 'a-*o-ra', 'calle': '*ka-ye', 'queso': '*ke-so',
      'pingüino': 'pin-*gui-no', 'fácilmente': 'fa-sil-*men-te',
      'rey': '*rrei', 'leer': 'le-*er', 'viuda': '*biu-da',
      'padre': '*pa-dre', //
    };
    casos.forEach((p, esperado) => expect(partes(p), esperado, reason: p));
  });

  test('distingue rima consonante, asonante y ausencia de rima', () {
    const consonantes = {
      'canción': 'corazón', 'calle': 'valle', 'cabeza': 'belleza',
      'rey': 'ley', 'voz': 'dos', 'cielo': 'vuelo', 'llave': 'nave',
      'flow': 'show', 'mente': 'lentamente', //
    };
    consonantes.forEach(
      (a, b) => expect(tipoDeRima(a, b), TipoRima.consonante, reason: '$a/$b'),
    );
    expect(tipoDeRima('casa', 'cama'), TipoRima.asonante);
    expect(tipoDeRima('pájaro', 'raro'), TipoRima.asonante);
    expect(tipoDeRima('mesa', 'luna'), isNull);
    expect(tipoDeRima('papá', 'papa'), isNull);
  });

  test('limpia el texto y lee números', () {
    expect(palabras('¡Holaaaa, tengo 21!'), ['hola', 'tengo', 'veintiuno']);
    expect(palabras('cancio\u0301n'), ['canción']);
    expect(palabras('99999999999999999999999'), hasLength(23));
    expect(numeroALetras(2026), 'dos mil veintiséis');
    expect(numeroALetras(21000), 'veintiún mil');
  });

  test('mide métrica con sinalefa y rima multisilábica', () {
    expect(metrica('la rima me llama'), 6);
    expect(metrica('volverán las oscuras golondrinas'), 11);
    expect(metrica('yo canto una canción'), 7);
    expect(vocalesEnComun('la casa vacía', 'la fama tardía'), 6);
  });

  test('marca desde qué letra suena la rima', () {
    const casos = {
      'canción': 'ón', 'calle': 'alle', 'fuego': 'ego', 'quiero': 'ero',
      'rey': 'ey', 'ahora': 'ora', 'queso': 'eso', 'fácilmente': 'ente', //
    };
    casos.forEach((p, cola) => expect(p.substring(inicioDeRima(p)), cola));
  });
}
