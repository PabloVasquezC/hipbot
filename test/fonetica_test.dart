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

  test('clasifica por acento y compara todas las vocales', () {
    const casos = {
      'canción': Acentuacion.aguda,
      'historia': Acentuacion.llana,
      'árbol': Acentuacion.llana,
      'rápido': Acentuacion.esdrujula,
      'línea': Acentuacion.esdrujula,
      'cántamelo': Acentuacion.sobresdrujula,
    };
    casos.forEach((p, a) => expect(analizar(p).acentuacion, a, reason: p));
    for (final p in ['cúrcuma', 'púrpura', 'lúcuma']) {
      expect(analizar(p).vocalesFinales, 'u-u-a');
    }
    for (final p in ['rápido', 'acuático']) {
      expect(analizar(p).vocalesFinales, 'a-i-o');
    }
  });

  test('repone la tilde que pide la terminación', () {
    const casos = {
      'acuatico': 'acuático', 'rapidisima': 'rapidísima',
      'cantabamos': 'cantábamos', 'tendriamos': 'tendríamos',
      'mirandote': 'mirándote', 'repitemelo': 'repítemelo',
      'cuentamelo': 'cuéntamelo', 'meditacion': 'meditación',
      // Estas no llevan tilde.
      'caramelo': 'caramelo', 'gemelo': 'gemelo', 'critico': 'critico',
      'cambiamos': 'cambiamos', 'mando': 'mando', 'cuando': 'cuando',
      'bonita': 'bonita', 'gato': 'gato', //
    };
    casos.forEach((p, esperada) => expect(ponerTilde(p), esperada));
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
    expect(metrica('yo rimo rápido'), 5);
    expect(vocalesEnComun('la casa vacía', 'la fama tardía'), 6);
  });

  test('marca desde qué letra suena la rima', () {
    const casos = {
      'canción': 'ón', 'calle': 'alle', 'fuego': 'ego', 'quiero': 'ero',
      'rey': 'ey', 'ahora': 'ora', 'queso': 'eso', 'fácilmente': 'ente', //
    };
    casos.forEach((p, cola) => expect(p.substring(inicioDeRima(p)), cola));
  });

  test('la y final y «hue» no hacen sinalefa', () {
    expect(metrica('soy el rey de la calle'), 7);
    expect(metrica('dejo la huella'), 5);
    expect(metrica('sal y arena'), 4);
  });

  test('oye las últimas vocales del verso', () {
    String cierre(String verso) => Cierre.de(verso).vocales.join('-');
    // Diptongo: manda la vocal fuerte. Hiato: dos sílabas.
    expect(cierre('se va el tiempo'), 'e-e-o');
    expect(cierre('cruzo el río'), 'e-i-o');
    expect(cierre('ella dio'), 'e-a-o');
    // Sinalefa: una sílaba, salvo delante del último acento.
    expect(cierre('eso no es nada'), 'e-a-a');
    expect(cierre('casa enorme'), 'e-o-e');
    expect(cierre('yo te amé'), 'o-a-e');
    expect(cierre('te doy mi alma'), 'i-a-a');
    expect(cierre('sol'), 'o');
    expect(cierre('xd'), '');
  });

  test('un cierre se respeta con el mismo acento y las mismas vocales', () {
    bool respeta(String a, String b) => Cierre.de(a).respetadoPor(Cierre.de(b));
    expect(respeta('soy de la calle', 'cruzo la base'), isTrue);
    expect(respeta('soy de la calle', 'quiero que calle'), isFalse);
    expect(respeta('mi canto', 'mi cantó'), isFalse);
    expect(respeta('rápido', 'árido'), isTrue);
    expect(respeta('rápido', 'cántaro'), isFalse);
  });
}
