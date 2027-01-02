/// Los recursos que se arman con varias palabras, aunque estén en versos
/// distintos: paronomasia, doble sentido, retruécano, comparación y derivación.
///
/// Todo sale de reglas que se pueden comprobar en el texto. Ante la duda no se
/// marca nada: es peor celebrar un truco que no existe que callar uno.
library;

import 'dart:math';

import 'fonetica.dart';
import 'pares.dart';
import 'rimario.dart' show atonas;

/// Un trozo de la letra: en qué verso y entre qué letras.
typedef Lugar = ({int linea, int inicio, int fin});

/// Una palabra tal como se dijo.
class Dicha {
  const Dicha(this.texto, this.lugar);

  /// En minúsculas y con su tilde.
  final String texto;
  final Lugar lugar;
}

/// Las palabras de un verso que se pronuncian, con su lugar.
List<Dicha> dichasDe(String texto, int linea, Tildar tildar) => [
  for (final m in trozoDeTexto.allMatches(texto))
    for (final p in palabras(m[0]!).map(tildar))
      // Lo que no tiene vocales no se pronuncia.
      if (analizar(p).vocales.isNotEmpty)
        Dicha(p, (linea: linea, inicio: m.start, fin: m.end)),
];

/// Un truco que se completa en el verso [linea].
typedef Truco = ({
  String nombre,

  /// Las palabras que lo arman, ya redactadas.
  String detalle,
  int linea,
  List<Lugar> donde,

  /// Cuántas palabras distintas tiene.
  int cuantas,
});

/// Qué es cada recurso y qué lección lo enseña.
const queEs = <String, ({String texto, String? leccion})>{
  'Paronomasia': (
    texto: 'Palabras que suenan casi igual y significan otra cosa.',
    leccion: 'paronomasia',
  ),
  'Doble sentido': (
    texto:
        'Usas la misma palabra con dos significados. Se llama también '
        'dilogía o antanaclasis.',
    leccion: 'doble-sentido',
  ),
  'Retruécano': (
    texto: 'Repites las mismas palabras en el orden contrario.',
    leccion: 'retruecano',
  ),
  'Antítesis': (
    texto: 'Pones cerca dos ideas opuestas para que choquen.',
    leccion: 'antitesis',
  ),
  'Comparación': (
    texto: 'Dices que algo se parece a otra cosa, con «como» o «igual que».',
    leccion: 'metafora',
  ),
  'Derivación': (
    texto: 'Juntas palabras que nacen de la misma raíz.',
    leccion: null,
  ),
  'Juego de palabras': (
    texto:
        'Suena igual y dice otra cosa, porque las palabras se cortan en '
        'otro lugar.',
    leccion: 'calambur',
  ),
  'Anagrama': (
    texto: 'Las mismas letras en otro orden forman otra palabra.',
    leccion: 'anagrama',
  ),
  'Aliteración': (
    texto: 'Varias palabras seguidas empiezan con el mismo sonido.',
    leccion: 'aliteracion',
  ),
  'Anáfora': (
    texto: 'Empiezas igual que en el verso anterior.',
    leccion: 'anafora',
  ),
};

/// Hasta cuántos versos de distancia se nota que dos palabras juegan.
const _alcance = 2;

/// Palabras tan corrientes que repetirlas o parecerse a ellas no es un truco.
const _corrientes = {
  'algo', 'alguien', 'así', 'aquí', 'ahí', 'allá', 'bien', 'cada', 'cosa',
  'cosas', 'cual', 'era', 'eras', 'eres', 'esa', 'ese', 'eso', 'esos', 'esas',
  'esta', 'este', 'esto', 'estos', 'estas', 'está', 'están', 'estás', 'estoy',
  'fue', 'fui', 'hace', 'hacer', 'hago', 'hay', 'hoy', 'más', 'misma', 'mismo',
  'mucho', 'mucha', 'muy', 'nada', 'nadie', 'nunca', 'otra', 'otro', 'poco',
  'puede', 'puedes', 'puedo', 'qué', 'quien', 'quién', 'ser', 'siempre',
  'siquiera', 'sólo', 'solo', 'soy', 'también', 'tan', 'tanto', 'tener',
  'tengo', 'tiene', 'tienes', 'toda', 'todas', 'todo', 'todos', 'tú', 'unas',
  'unos', 'va', 'vamos', 'vas', 'voy', 'ya', 'yo', 'él', 'ella', 'ellos',
  'dónde', 'cómo', 'cuándo', 'nuestro', 'nuestra', 'vez', 'veces', 'sé', //
};

bool _propia(Dicha d) =>
    !atonas.contains(d.texto) && !_corrientes.contains(d.texto);

/// Busca los trucos de [versos], que son las palabras de cada uno.
List<Truco> buscarTrucos(List<List<Dicha>> versos) {
  final todas = versos.expand((v) => v).toList();
  return [
    ..._paronomasias(todas.where(_propia).toList()),
    ..._doblesSentidos(todas),
    ..._retruecanos(todas),
    ..._comparaciones(versos),
    ..._derivaciones(todas.where(_propia).toList()),
  ];
}

/// «a», «a» y «a».
String citar(Iterable<String> ps) {
  final citas = [for (final p in ps) '«$p»'];
  return citas.length < 2
      ? citas.join()
      : '${citas.take(citas.length - 1).join(', ')} y ${citas.last}';
}

// Paronomasia.

String _consonantes(List<Fonema> fs) => [
  for (final f in fs)
    if (!f.vocal) f.sonido,
].join(' ');

/// Formas de un mismo verbo que solo cambian la primera vocal.
const _mismoVerbo = {'hacen', 'hace', 'haces', 'hice', 'pongo', 'pones'};

/// Si [a] y [b] son casi iguales: cambia un solo sonido de la primera sílaba,
/// después de la consonante inicial. Si cambia la inicial es una rima común
/// (gato, pato), y si cambia el final suele ser la misma palabra (niño, niña).
bool sonParecidas(String a, String b) {
  if (sinTildes(a) == sinTildes(b)) return false;
  if (_mismoVerbo.contains(a) && _mismoVerbo.contains(b)) return false;
  final x = analizar(a), y = analizar(b);
  final n = x.silabas.length;
  if (n < 2 || n != y.silabas.length || x.tonica != y.tonica) return false;
  String unir(Iterable<List<Fonema>> ss) =>
      ss.map((s) => s.map((f) => f.sonido).join()).join('-');
  if (unir(x.silabas.skip(1)) != unir(y.silabas.skip(1))) return false;

  (String, String, String) partes(List<Fonema> s) {
    final i = s.indexWhere((f) => f.vocal),
        j = s.lastIndexWhere((f) => f.vocal);
    return (
      _consonantes(s.sublist(0, i)),
      nucleoDe(s),
      _consonantes(s.sublist(j + 1)),
    );
  }

  final (ataqueA, nucleoA, codaA) = partes(x.silabas.first);
  final (ataqueB, nucleoB, codaB) = partes(y.silabas.first);
  if (ataqueA != ataqueB) return false;
  // «Uso» y «eso» se parecen a demasiadas cosas.
  if (n == 2 && ataqueA.isEmpty && codaA.isEmpty) return false;
  if (nucleoA == nucleoB) return codaA != codaB && codaA != '' && codaB != '';
  // «Pude» y «puede» son el mismo verbo, y «cielo» y «solo» ya no se parecen: un
  // diptongo solo juega con su misma vocal, como en «pausa» y «pasa».
  return codaA == codaB &&
      (nucleoA.length == 1 && nucleoB.length == 1 ||
          x.vocales.first == y.vocales.first);
}

/// Si una palabra larga trae a la otra entera al final: talento, lento.
bool _adentro(String larga, String corta) {
  final l = sinTildes(larga), c = sinTildes(corta);
  if (c.length < 4 || l.length - c.length < 2 || !l.endsWith(c)) return false;
  final antes = l.substring(0, l.length - c.length);
  // Con un prefijo es la misma palabra: paso, repaso.
  if (_prefijos.contains(antes)) return false;
  final x = analizar(larga), y = analizar(corta);
  final k = x.silabas.length - y.silabas.length;
  return k > 0 &&
      !y.silabas.first.first.vocal &&
      x.tonica == y.tonica + k &&
      _consonantes(x.silabas[k]) == _consonantes(y.silabas.first);
}

const _prefijos = {
  'des', 're', 'in', 'im', 'en', 'em', 'con', 'com', 'pre', 'pro', 'sobre',
  'super', 'sub', 'contra', 'ante', 'anti', 'auto', 'mal', 'bien', 'tras',
  'trans', 'dis', 'ex', 'inter', 'per', 'su', 'de', 'ab', 'ad', 'ob', //
};

Iterable<Truco> _paronomasias(List<Dicha> ps) sync* {
  // Cada palabra con las que juega, de la primera a la última.
  final grupo = List.generate(ps.length, (i) => i);
  int raiz(int i) => grupo[i] == i ? i : grupo[i] = raiz(grupo[i]);
  final juegan = <int>{};
  bool cerca(int i, int j) => ps[j].lugar.linea - ps[i].lugar.linea <= _alcance;
  void unir(int i, int j) {
    grupo[raiz(j)] = raiz(i);
    juegan.addAll([i, j]);
  }

  for (var j = 0; j < ps.length; j++) {
    for (var i = j - 1; i >= 0 && cerca(i, j); i--) {
      final a = ps[i].texto, b = ps[j].texto;
      if (sonParecidas(a, b) || _adentro(a, b) || _adentro(b, a)) unir(i, j);
    }
  }
  // Alrededor de un par entran las que tienen las mismas consonantes, aunque
  // cambie la última vocal: a «piso» y «paso» se suma «pese».
  String esqueleto(String p) {
    final s = analizar(p);
    return '${s.silabas.map(_consonantes).join('-')}/${s.tonica}';
  }

  final esqueletos = [for (final p in ps) esqueleto(p.texto)];
  for (var antes = -1; antes != juegan.length;) {
    antes = juegan.length;
    for (var j = 0; j < ps.length; j++) {
      if (juegan.contains(j)) continue;
      for (final i in juegan) {
        if (esqueletos[i] == esqueletos[j] &&
            cerca(min(i, j), max(i, j)) &&
            esqueletos[i].length > 4) {
          unir(i, j);
          break;
        }
      }
    }
  }
  final grupos = <int, List<Dicha>>{};
  for (final i in juegan.toList()..sort()) {
    (grupos[raiz(i)] ??= []).add(ps[i]);
  }
  for (final g in grupos.values) {
    final distintas = <String>{};
    var linea = 0;
    for (final d in g) {
      if (distintas.add(d.texto)) linea = d.lugar.linea;
    }
    yield (
      nombre: 'Paronomasia',
      detalle: citar(distintas),
      linea: linea,
      donde: [for (final d in g) d.lugar],
      cuantas: distintas.length,
    );
  }
}

// Doble sentido.

/// Palabras con dos significados. De cada uno van cómo se explica y las palabras
/// que lo delatan si están cerca; con «+», solo si van justo antes.
const _sentidos = '''
principio | comienzo: fin final inicio un+ al+ desde+ termina acaba | valores: mis+ tus+ sus+ pierdo pierdes perder moral traiciono vendo
fin | final: principio inicio comienzo | meta: llegar lograr logro justifica medios alcanzar alcanzo
banco | banco de dinero: dinero plata cuenta robo cajero billetes deuda | asiento: sentado sento sentar parque plaza madera
carta | carta escrita: escribo escribí correo leo leer sobre letra | naipe: juego jugar baraja as mesa póker mano
copa | trago: vino tomo brindo brindar bebo bebida bar | trofeo: gano gané ganar mundial campeón final levanto
vela | cera: llama cera prendo apago apagas soplo oscuridad | barco: barco viento mar navego
llama | fuego: fuego quema arde enciende encendida vela prende | llamado: me+ te+ se+ le+ teléfono celular
corte | pelo: pelo barbero peluquero navaja | tribunal: juez ley justicia abogado
base | pista: beat pista rap suena ritmo rapeo | maquillaje: maquillaje cara rostro
barra | verso: rima rimas verso escupo tiro rapeo | bar: bar trago cerveza copa
pista | música: beat suena base rima ritmo | rastro: detective caso sigo crimen busco
cura | sacerdote: iglesia misa reza padre | remedio: herida enfermo enfermedad medicina dolor
capital | ciudad: país ciudad santiago región | dinero: dinero plata invierto negocio
hoja | papel: papel escribo cuaderno lápiz tinta | planta: árbol otoño rama viento
planta | vegetal: flor raíz maceta tierra semilla riego | pie: pie pies zapato
nota | música: musical piano canto melodía tono | calificación: profe colegio examen profesor prueba
corriente | agua: río agua mar nado | electricidad: luz enchufe eléctrica cable
estrella | cielo: cielo noche luna brilla | famoso: fama famoso cine escenario
red | pesca: pesca pez peces mar | internet: internet celular conecto wifi
cola | animal: perro gato animal | fila: fila espero esperar banco
vino | bebida: tinto copa tomo uva botella el+ | llegó: él+ ella+ quien+ nadie+ se+
muñeca | juguete: juega juguete barbie niña | brazo: brazo reloj mano pulso
mina | yacimiento: oro carbón cobre minero | explosivo: explota bomba piso pisas
pena | tristeza: triste llorar lloro dolor alma | condena: cárcel condena juez preso
sentido | conciencia: perdí pierdo desmayo | dirección: calle contrario dirección vía
tiempo | reloj: reloj hora horas minuto minutos segundo | clima: lluvia clima sol nubes
partida | juego: juego gano ganar ajedrez jugada | despedida: adiós despedida viaje
duelo | pelea: batalla espada rival pelea | luto: luto muerte lloro murió
calle | vía: esquina barrio camino vereda la+ | silencio: se+ te+ boca silencio cállate
traje | ropa: corbata camisa visto elegante un+ | trajo: te+ yo+ me+ les+
gato | animal: maúlla ratón perro animal | herramienta: auto rueda
mango | fruta: fruta dulce como jugo | asa: cuchillo espada sartén
''';

typedef _Sentido = ({String nombre, Set<String> cerca, Set<String> antes});

String _singular(String p) {
  final s = sinTildes(p);
  return s.length > 3 && s.endsWith('s') ? s.substring(0, s.length - 1) : s;
}

final Map<String, List<_Sentido>> _acepciones = {
  for (final renglon in _sentidos.trim().split('\n'))
    if (renglon.split(' | ') case [final palabra, ...final sentidos])
      palabra: [
        for (final s in sentidos)
          if (s.split(': ') case [final nombre, final pistas])
            (
              nombre: nombre,
              cerca: {
                for (final p in pistas.split(' '))
                  if (!p.endsWith('+')) sinTildes(p),
              },
              antes: {
                for (final p in pistas.split(' '))
                  if (p.endsWith('+')) p.substring(0, p.length - 1),
              },
            ),
      ],
};

/// A cuántas palabras de distancia una delata el sentido de otra.
const _contexto = 4;

Iterable<Truco> _doblesSentidos(List<Dicha> ps) sync* {
  final vistas = <String, (Dicha, String)>{};
  for (final (i, p) in ps.indexed) {
    final clave = _singular(p.texto);
    final sentidos = _acepciones[clave];
    if (sentidos == null) continue;
    // Lo que se dijo en el mismo verso pesa más que lo del vecino.
    final cercanas = <String, int>{};
    for (
      var j = max(0, i - _contexto);
      j <= min(ps.length - 1, i + _contexto);
      j++
    ) {
      if (j == i) continue;
      final peso = ps[j].lugar.linea == p.lugar.linea ? 2 : 1;
      cercanas.update(
        sinTildes(ps[j].texto),
        (n) => max(n, peso),
        ifAbsent: () => peso,
      );
    }
    final votos = [
      for (final s in sentidos)
        s.cerca.fold(0, (n, pista) => n + (cercanas[pista] ?? 0)) +
            (i > 0 && s.antes.contains(ps[i - 1].texto) ? 2 : 0),
    ];
    final mejor = votos.reduce(max);
    // Sin pistas, o con un empate, no se sabe cuál es.
    if (mejor == 0 || votos.where((v) => v == mejor).length > 1) continue;
    final sentido = sentidos[votos.indexOf(mejor)].nombre;
    if (vistas[clave] case (final otra, final suyo)
        when suyo != sentido &&
            p.lugar.linea - otra.lugar.linea <= _alcance * 2) {
      yield (
        nombre: 'Doble sentido',
        detalle: '«${otra.texto}» ($suyo) y «${p.texto}» ($sentido)',
        linea: p.lugar.linea,
        donde: [otra.lugar, p.lugar],
        cuantas: 2,
      );
    }
    vistas[clave] = (p, sentido);
  }
}

// Retruécano.

Iterable<Truco> _retruecanos(List<Dicha> ps) sync* {
  final claves = [for (final p in ps) _propia(p) ? _singular(p.texto) : null];
  final hechos = <String>{};
  // A…B, B…A: las dos mitades cortas y una cerca de la otra.
  for (var fin = 3; fin < ps.length; fin++) {
    final a = claves[fin];
    if (a == null) continue;
    Truco? hallar() {
      for (var j = fin - 1; j >= max(2, fin - 6); j--) {
        final b = claves[j];
        if (b == null || b == a) continue;
        for (var k = j - 1; k >= max(1, j - 8); k--) {
          if (claves[k] != b) continue;
          for (var i = k - 1; i >= max(0, k - 6); i--) {
            if (claves[i] != a) continue;
            if (!hechos.add(([a, b]..sort()).join(' '))) return null;
            final usadas = [ps[i], ps[k], ps[j], ps[fin]];
            return (
              nombre: 'Retruécano',
              detalle:
                  '«${ps[i].texto}… ${ps[k].texto}» y después '
                  '«${ps[j].texto}… ${ps[fin].texto}»',
              linea: ps[fin].lugar.linea,
              donde: [for (final d in usadas) d.lugar],
              cuantas: 2,
            );
          }
        }
      }
      return null;
    }

    if (hallar() case final t?) yield t;
  }
}

// Comparación.

Iterable<Truco> _comparaciones(List<List<Dicha>> versos) sync* {
  for (final ps in versos) {
    for (var i = 0; i + 2 < ps.length; i++) {
      final a = ps[i].texto, b = ps[i + 1].texto;
      final igual = a == 'igual' && b == 'que';
      // «Yo como un pan» no compara.
      final como =
          a == 'como' &&
          const {'un', 'una', 'unos', 'unas'}.contains(b) &&
          !(i > 0 && const {'yo', 'me'}.contains(ps[i - 1].texto));
      if (!igual && !como) continue;
      // Hasta el primer nombre: «como un rayo», «igual que mi sombra».
      var j = i + 2;
      while (j < ps.length &&
          (atonas.contains(ps[j].texto) ||
              const {'buen', 'gran'}.contains(ps[j].texto))) {
        j++;
      }
      if (j >= ps.length) continue;
      final trozo = ps.sublist(i, j + 1);
      yield (
        nombre: 'Comparación',
        detalle: '«${trozo.map((d) => d.texto).join(' ')}»',
        linea: ps[i].lugar.linea,
        donde: [
          (
            linea: ps[i].lugar.linea,
            inicio: ps[i].lugar.inicio,
            fin: ps[j].lugar.fin,
          ),
        ],
        cuantas: 1,
      );
      break;
    }
  }
}

// Derivación.

/// Terminaciones que forman una palabra nueva a partir de otra.
final _sufijo = RegExp(
  r'(mente|cion|sion|miento|dad|ista|ismo|oso|osa|dor|dora|eria|eza|'
  r'ico|ica)s?$',
);

Iterable<Truco> _derivaciones(List<Dicha> ps) sync* {
  final hechas = <String>{};
  for (final (j, b) in ps.indexed) {
    for (var i = j - 1; i >= 0; i--) {
      final a = ps[i];
      if (b.lugar.linea - a.lugar.linea > 1) break;
      final x = _singular(a.texto), y = _singular(b.texto);
      if (x == y) continue;
      var n = 0;
      while (n < min(x.length, y.length) && x[n] == y[n]) {
        n++;
      }
      final finX = _sufijo.firstMatch(x)?[1], finY = _sufijo.firstMatch(y)?[1];
      if (n < 5 || finX == finY) continue;
      // Lo común es casi toda la más corta: oficio, oficialmente.
      if (min(x.length, y.length) - n > 2) continue;
      if (!hechas.add(([x, y]..sort()).join(' '))) continue;
      yield (
        nombre: 'Derivación',
        detalle: citar([a.texto, b.texto]),
        linea: b.lugar.linea,
        donde: [a.lugar, b.lugar],
        cuantas: 2,
      );
      break;
    }
  }
}
