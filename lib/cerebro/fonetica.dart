/// Convierte palabras en sonidos: sílabas, acento y claves de rima.
///
/// Usa pronunciación latinoamericana: z y c suenan como s, ll como y, v como b.
library;

import 'dart:math';

/// Repone la tilde de una palabra escrita sin ella.
typedef Tildar = String Function(String palabra);

const _tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u'};

/// Palabras del rap que no se leen como se escriben en español.
const _prestamos = {
  'flow': 'flou', 'freestyle': 'fristáil', 'style': 'stáil', 'beat': 'bit',
  'beats': 'bits', 'crew': 'cru', 'show': 'chou', 'like': 'láik',
  'likes': 'láiks', 'rapper': 'ráper', 'online': 'onláin', 'hop': 'jop',
  'hiphop': 'jipjóp', 'hipbot': 'jipbót', 'freak': 'frik', 'game': 'guéim',
  'baby': 'béibi', 'party': 'párti', 'cool': 'cul', 'money': 'máni',
  'punchline': 'panchláin', 'underground': 'ándergraun', 'hater': 'jéiter',
  'haters': 'jéiters', //
};

const _unidades = [
  'cero', 'uno', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho',
  'nueve', 'diez', 'once', 'doce', 'trece', 'catorce', 'quince', 'dieciséis',
  'diecisiete', 'dieciocho', 'diecinueve', 'veinte', 'veintiuno', 'veintidós',
  'veintitrés', 'veinticuatro', 'veinticinco', 'veintiséis', 'veintisiete',
  'veintiocho', 'veintinueve', //
];
const _decenas = [
  '', '', '', 'treinta', 'cuarenta', 'cincuenta', 'sesenta', 'setenta',
  'ochenta', 'noventa', //
];
const _centenas = [
  '', 'ciento', 'doscientos', 'trescientos', 'cuatrocientos', 'quinientos',
  'seiscientos', 'setecientos', 'ochocientos', 'novecientos', //
];

String numeroALetras(int n) {
  if (n < 30) return _unidades[n];
  if (n < 100) {
    return _decenas[n ~/ 10] + (n % 10 > 0 ? ' y ${_unidades[n % 10]}' : '');
  }
  if (n == 100) return 'cien';
  if (n < 1000) {
    return _centenas[n ~/ 100] +
        (n % 100 > 0 ? ' ${numeroALetras(n % 100)}' : '');
  }
  if (n < 1000000) {
    final miles = n ~/ 1000, resto = n % 1000;
    final cuantos = miles == 1
        ? ''
        : '${numeroALetras(miles).replaceFirst(RegExp(r'veintiuno$'), 'veintiún').replaceFirst(RegExp(r'uno$'), 'un')} ';
    return '${cuantos}mil${resto > 0 ? ' ${numeroALetras(resto)}' : ''}';
  }
  return _porDigitos('$n');
}

String _porDigitos(String cifras) =>
    cifras.split('').map((d) => _unidades[int.parse(d)]).join(' ');

/// Algunos teclados envían la tilde como un carácter aparte.
String _componer(String s) => s
    .replaceAllMapped(
      RegExp('([aeiou])\u0301'),
      (m) => _tildes.entries.firstWhere((t) => t.value == m[1]).key,
    )
    .replaceAll('n\u0303', 'ñ')
    .replaceAll('u\u0308', 'ü');

String sinMarcas(String s) => s.replaceAllMapped(RegExp('[áéíóúüñ]'), (m) {
  return _tildes[m[0]] ?? (m[0] == 'ñ' ? 'n' : 'u');
});

/// Como [sinMarcas], pero la ñ sigue siendo otra letra.
String sinTildes(String s) =>
    s.replaceAllMapped(RegExp('[áéíóúü]'), (m) => _tildes[m[0]] ?? 'u');

/// Separa un texto en palabras: minúsculas, números en letras y sin "holaaaa".
List<String> palabras(String texto) {
  final limpio = _componer(texto.toLowerCase())
      .replaceAllMapped(RegExp(r'\d+'), (m) {
        final cifras = m[0]!;
        return ' ${cifras.length > 6 ? _porDigitos(cifras) : numeroALetras(int.parse(cifras))} ';
      })
      .replaceAllMapped(RegExp(r'([a-záéíóúüñ])\1{2,}'), (m) => m[1]!);
  return [for (final m in RegExp('[a-záéíóúüñ]+').allMatches(limpio)) m[0]!];
}

class Fonema {
  const Fonema(
    this.sonido, {
    this.vocal = false,
    this.tilde = false,
    this.letra = 0,
  });

  final String sonido;
  final bool vocal;
  final bool tilde;

  /// En qué letra de la palabra empieza.
  final int letra;

  bool get abierta => 'aeo'.contains(sonido);
  bool get fuerte => abierta || tilde;
}

List<Fonema> _fonemas(String palabra) {
  final w = _prestamos[palabra] ?? palabra;
  final salida = <Fonema>[];
  var letra = 0;
  void consonante(String s) => salida.add(Fonema(s, letra: letra));
  void vocal(String s, [bool tilde = false]) =>
      salida.add(Fonema(s, vocal: true, tilde: tilde, letra: letra));

  for (var i = 0; i < w.length; i++) {
    letra = i;
    final c = w[i];
    final sig = i + 1 < w.length ? w[i + 1] : '';
    final tercera = i + 2 < w.length ? w[i + 2] : '';
    final suave = sig.isNotEmpty && 'eiéí'.contains(sig);
    final par = c + sig;
    if ('aeiou'.contains(c)) {
      vocal(c);
    } else if (_tildes.containsKey(c)) {
      vocal(_tildes[c]!, true);
    } else if (c == 'ü' || c == 'w') {
      vocal('u');
    } else if (par == 'ch' || par == 'sh') {
      consonante('ch');
      i++;
    } else if (par == 'll') {
      consonante('y');
      i++;
    } else if (par == 'rr') {
      consonante('rr');
      i++;
    } else if (par == 'qu') {
      consonante('k');
      i++;
    } else if (par == 'gu' && tercera.isNotEmpty && 'eiéí'.contains(tercera)) {
      consonante('g');
      i++;
    } else if (c == 'y') {
      sig.isNotEmpty && 'aeiouáéíóú'.contains(sig)
          ? consonante('y')
          : vocal('i');
    } else if (c == 'c') {
      consonante(suave ? 's' : 'k');
    } else if (c == 'g') {
      consonante(suave ? 'j' : 'g');
    } else if (c == 'z') {
      consonante('s');
    } else if (c == 'v') {
      consonante('b');
    } else if (c == 'q') {
      consonante('k');
    } else if (c == 'x') {
      consonante('k');
      consonante('s');
    } else if (c == 'r' && i == 0) {
      consonante('rr');
    } else if (c != 'h') {
      consonante(c);
    }
  }
  return salida;
}

/// Clase de palabra según dónde lleva el acento, contando desde el final.
///
/// En una rima importa tanto como las letras: «rápido» pide «acuático», no
/// «vestido», porque el golpe de voz cae en el mismo lugar.
enum Acentuacion {
  /// Última sílaba: canción.
  aguda('aguda'),

  /// Penúltima: calle.
  llana('llana'),

  /// Antepenúltima: rápido.
  esdrujula('esdrújula'),

  /// Antes de la antepenúltima: cántamelo.
  sobresdrujula('sobresdrújula');

  const Acentuacion(this.nombre);

  final String nombre;
}

/// Una palabra analizada por cómo suena.
class Sonido {
  const Sonido({
    required this.silabas,
    required this.tonica,
    required this.vocales,
    required this.consonante,
    required this.asonante,
  });

  final List<List<Fonema>> silabas;

  /// Índice de la sílaba acentuada.
  final int tonica;

  /// La vocal central de cada sílaba.
  final List<String> vocales;

  /// Todos los sonidos desde la vocal acentuada.
  final String consonante;

  /// Las vocales desde la acentuada, según la regla de la rima asonante: en las
  /// esdrújulas no cuentan las sílabas del medio.
  final String asonante;

  Acentuacion get acentuacion =>
      Acentuacion.values[(silabas.length - 1 - tonica).clamp(0, 3)];

  /// Todas las vocales desde la acentuada, incluidas las del medio: á-i-o.
  /// Dos esdrújulas que coinciden aquí suenan mucho más parecidas.
  String get vocalesFinales => vocales.skip(tonica).join('-');
}

final _grupo = RegExp(r'^([pbkgf][lr]|[td]r)$');

String _unir(Iterable<Fonema> fs) => fs.map((f) => f.sonido).join();

/// La vocal que manda en un diptongo: con tilde, luego abierta, luego la última.
Fonema _centro(List<Fonema> silaba) {
  final vs = silaba.where((f) => f.vocal).toList();
  return vs.firstWhere(
    (f) => f.tilde,
    orElse: () => vs.firstWhere((f) => f.abierta, orElse: () => vs.last),
  );
}

Sonido analizar(String palabra) {
  final fs = _fonemas(palabra);

  // Grupos de vocales seguidas que forman una sola sílaba: [inicio, fin].
  final nucleos = <List<int>>[];
  for (var i = 0; i < fs.length; i++) {
    if (!fs[i].vocal) continue;
    if (nucleos.isNotEmpty && nucleos.last[1] == i - 1) {
      final previa = fs[i - 1];
      final hiato =
          (previa.fuerte && fs[i].fuerte) || previa.sonido == fs[i].sonido;
      if (!hiato) {
        nucleos.last[1] = i;
        continue;
      }
    }
    nucleos.add([i, i]);
  }
  if (nucleos.isEmpty) {
    final clave = _unir(fs);
    return Sonido(
      silabas: [fs],
      tonica: 0,
      vocales: const [],
      consonante: clave,
      asonante: clave,
    );
  }

  final cortes = [0];
  for (var k = 1; k < nucleos.length; k++) {
    final hasta = nucleos[k][0];
    final cuantas = hasta - nucleos[k - 1][1] - 1;
    if (cuantas == 0) {
      cortes.add(hasta);
    } else {
      final inseparable =
          cuantas >= 2 &&
          _grupo.hasMatch(fs[hasta - 2].sonido + fs[hasta - 1].sonido);
      cortes.add(inseparable ? hasta - 2 : hasta - 1);
    }
  }
  cortes.add(fs.length);
  final silabas = [
    for (var i = 0; i + 1 < cortes.length; i++)
      fs.sublist(cortes[i], cortes[i + 1]),
  ];

  var tonica = silabas.indexWhere((s) => s.any((f) => f.tilde));
  if (RegExp(r'.{3}mente$').hasMatch(palabra)) {
    tonica = silabas.length - 2;
  } else if (tonica < 0) {
    final llana = RegExp(r'[aeiouns]$')
        .hasMatch(_prestamos[palabra] ?? palabra);
    tonica = silabas.length - (llana && silabas.length > 1 ? 2 : 1);
  }

  final cola = silabas.skip(tonica).expand((s) => s).toList();
  final vocales = [for (final s in silabas) _centro(s).sonido];
  var ultimas = vocales.sublist(tonica);
  // En las esdrújulas la sílaba del medio no cuenta para la asonante.
  if (ultimas.length > 2) ultimas = [ultimas.first, ultimas.last];
  if (ultimas.length == 2) {
    ultimas = [ultimas[0], vocalCercana[ultimas[1]] ?? ultimas[1]];
  }

  return Sonido(
    silabas: silabas,
    tonica: tonica,
    vocales: vocales,
    consonante: _unir(cola.skip(cola.indexOf(_centro(silabas[tonica])))),
    asonante: ultimas.join(),
  );
}

/// En qué letra empieza cada sílaba, o null si la palabra no se escribe como
/// suena.
List<int>? cortesDeSilaba(String palabra) {
  if (_prestamos.containsKey(palabra)) return null;
  return [
    for (final (i, silaba) in analizar(palabra).silabas.indexed)
      if (i == 0)
        0
      else if (palabra[silaba.first.letra - 1] == 'h')
        silaba.first.letra -
            1 // La h muda va con su vocal: a-ho-ra.
      else if (silaba.first.sonido != 'ch' &&
          palabra.startsWith('h', silaba.first.letra + 1))
        silaba.first.letra +
            1 // Y no deja pasar la consonante: al-ha-ja.
      else
        silaba.first.letra,
  ];
}

enum TipoRima { consonante, asonante }

/// Cómo riman dos palabras, o null si no riman.
TipoRima? tipoDeRima(String a, String b) {
  final x = analizar(a), y = analizar(b);
  if (x.consonante == y.consonante) return TipoRima.consonante;
  return x.asonante == y.asonante ? TipoRima.asonante : null;
}

/// Cuántas sílabas seguidas, desde el final, comparten vocal.
/// Es la medida de la rima multisilábica.
int vocalesEnComun(String lineaA, String lineaB) {
  List<String> vocales(String linea) =>
      vocalesDeVerso(palabras(linea)).reversed.toList();
  final a = vocales(lineaA), b = vocales(lineaB);
  var n = 0;
  while (n < a.length && n < b.length && a[n] == b[n]) {
    n++;
  }
  return n;
}

/// Si dos palabras seguidas se dicen de corrido: «casa entera», ca-saen-te-ra.
bool seUnen(String previa, String esta) {
  // «Soy el» se dice «so-yel» y «la huella», «la-güella»: esa vocal hace de
  // consonante y no se une a la otra palabra.
  if ((previa.length > 1 && previa.endsWith('y')) ||
      RegExp('^h[iu][eé]').hasMatch(esta)) {
    return false;
  }
  final a = analizar(previa).silabas.last, b = analizar(esta).silabas.first;
  return a.isNotEmpty && a.last.vocal && b.isNotEmpty && b.first.vocal;
}

/// La vocal de cada sílaba del verso tal como se dice. Una sinalefa cuenta como
/// una sílaba y vale su última vocal: en «no es nada» se oye e-a-a, se una o no.
/// Antes del último acento no se une: «mi alma» suena i-a-a.
///
/// Con [cierra] en false, [ps] es solo el comienzo de un verso.
List<String> vocalesDeVerso(List<String> ps, {bool cierra = true}) => [
  for (final s in silabasDeVerso(ps, cierra: cierra)) s.vocal,
];

/// Lo mismo que [vocalesDeVerso], con la palabra a la que pertenece cada una.
List<({String vocal, String palabra})> silabasDeVerso(
  List<String> ps, {
  bool cierra = true,
}) {
  final salida = <({String vocal, String palabra})>[];
  for (final (i, p) in ps.indexed) {
    final sonido = analizar(p);
    if (sonido.vocales.isEmpty) continue;
    final esFinal = cierra && i == ps.length - 1 && sonido.tonica == 0;
    if (i > 0 && salida.isNotEmpty && !esFinal && seUnen(ps[i - 1], p)) {
      salida.removeLast();
    }
    salida.addAll([for (final v in sonido.vocales) (vocal: v, palabra: p)]);
  }
  return salida;
}

/// Al final y sin acento, la i suena como e y la u como o.
const vocalCercana = {'i': 'e', 'u': 'o'};

/// Lo que hay que respetar al contestar un verso: dónde lleva el último acento
/// y sus últimas vocales, tres o todas las que haya desde ese acento.
class Cierre {
  const Cierre(this.acentuacion, this.vocales);

  factory Cierre.de(String verso, {Tildar tildar = ponerTilde}) {
    final ps = [
      for (final p in palabras(verso))
        // «Te gané xd»: lo que no tiene vocales no se pronuncia.
        if (analizar(tildar(p)).vocales.isNotEmpty) tildar(p),
    ];
    if (ps.isEmpty) return const Cierre(Acentuacion.llana, []);
    return Cierre.con(analizar(ps.last), vocalesDeVerso(ps));
  }

  /// [vocales] son las del verso, que termina en la palabra [ultima].
  factory Cierre.con(Sonido ultima, List<String> vocales) {
    final desdeAcento = ultima.silabas.length - ultima.tonica;
    final largo = min(vocales.length, max(3, desdeAcento));
    return Cierre(ultima.acentuacion, vocales.sublist(vocales.length - largo));
  }

  final Acentuacion acentuacion;
  final List<String> vocales;

  /// Cuántas vocales de este cierre repite [otro], desde el final y sin saltos.
  int calzan(Cierre otro) {
    var n = 0;
    while (n < vocales.length &&
        n < otro.vocales.length &&
        vocales[vocales.length - 1 - n] ==
            otro.vocales[otro.vocales.length - 1 - n]) {
      n++;
    }
    return n;
  }

  /// Si [otro] cierra con el mismo acento y todas estas vocales.
  bool respetadoPor(Cierre otro) =>
      acentuacion == otro.acentuacion && calzan(otro) == vocales.length;

  @override
  String toString() => '${vocales.join('-')} (${acentuacion.nombre})';
}

/// Sílabas métricas: une vocales entre palabras y ajusta por el acento final.
int metrica(String linea) => rangoMetrico(linea).$1;

/// Lo que mide una línea si se hacen todas las sinalefas, y si no se hace
/// ninguna. Quien recita puede separar las vocales para que el verso calce.
(int, int) rangoMetrico(String linea) {
  final ps = palabras(linea);
  final sonidos = ps.map(analizar).toList();
  if (sonidos.isEmpty) return (0, 0);
  var total = 0, sinalefas = 0;
  for (var i = 0; i < sonidos.length; i++) {
    total += sonidos[i].silabas.length;
    if (i == 0) continue;
    if (seUnen(ps[i - 1], ps[i])) sinalefas++;
  }
  total = switch (sonidos.last.acentuacion) {
    Acentuacion.aguda => total + 1,
    Acentuacion.llana => total,
    Acentuacion.esdrujula => total - 1,
    Acentuacion.sobresdrujula => total - 2,
  };
  return (total - sinalefas, total);
}

/// Desde qué letra suena la rima, para destacarla en pantalla.
int inicioDeRima(String palabra) {
  if (_prestamos.containsKey(palabra)) return 0;
  final clave = analizar(palabra).consonante;
  for (var i = palabra.length - 1; i >= 0; i--) {
    if ('aeiouáéíóúü'.contains(palabra[i]) &&
        _unir(_fonemas(palabra.substring(i))) == clave) {
      return i;
    }
  }
  return 0;
}

/// Terminaciones que en español siempre llevan tilde, con la vocal acentuada
/// marcada. Sirven para palabras que no están en el diccionario.
final _reglasDeTilde = [
  // rapidísimo, cantábamos, tendríamos, tuviéramos, viviésemos
  (RegExp(r'^(.+)i(sim[oa]s?)$'), 'í'),
  (RegExp(r'^(.+)a(bamos)$'), 'á'),
  (RegExp(r'^(.+[aeid]r)i(amos)$'), 'í'),
  (RegExp(r'^(.+i)e([rs][ae]mos)$'), 'é'),
  // acuático, estético, robótico, artístico, biólogo, geográfico, kilómetro
  (RegExp(r'^(.{2,})a(tic[oa]s?)$'), 'á'),
  (RegExp(r'^(.{2,})e(tic[oa]s?)$'), 'é'),
  (RegExp(r'^(.{2,})o(tic[oa]s?)$'), 'ó'),
  (RegExp(r'^(.{2,})i(stic[oa]s?)$'), 'í'),
  (RegExp(r'^(.{2,})o(log[oa]s?|logic[oa]s?|nic[oa]s?|metros?)$'), 'ó'),
  (RegExp(r'^(.+gr)a(fic[oa]s?)$'), 'á'),
  // mirándolo, diciéndomelo
  (RegExp(r'^(.+)a(ndo(?:(?:me|te|se|nos)(?:l[oae]s?)?|l[oae]s?))$'), 'á'),
  (RegExp(r'^(.+[iy])e(ndo(?:(?:me|te|se|nos)(?:l[oae]s?)?|l[oae]s?))$'), 'é'),
  // canción, decisión, conexión
  (RegExp(r'^(.+[csx]i)o(n)$'), 'ó'),
];

/// Verbos que terminan igual que una esdrújula y son llanos: «yo critico».
final _llanasPorVerbo = RegExp(
  r'(practic|platic|critic|autentic|domestic|diagnostic|pronostic|pellizc)',
);

final _dosPronombres = RegExp(r'^(.+[aeiou])(?:me|te|se|nos)l[oa]s?$');

/// Repone la tilde que exige la terminación de la palabra, si le falta.
String ponerTilde(String palabra) {
  if (RegExp('[áéíóú]').hasMatch(palabra) ||
      _llanasPorVerbo.hasMatch(palabra)) {
    return palabra;
  }
  for (final (terminacion, vocal) in _reglasDeTilde) {
    final m = terminacion.firstMatch(palabra);
    if (m != null) return '${m[1]}$vocal${m[2]}';
  }
  // Un verbo con dos pronombres conserva su acento: repite, repítemelo.
  final m = _dosPronombres.firstMatch(palabra);
  if (m != null && !palabra.startsWith('caramel')) {
    final verbo = m[1]!, donde = inicioDeRima(verbo);
    final vocal = _tildes.entries.where((t) => t.value == verbo[donde]);
    if (analizar(verbo).silabas.length > 1 && vocal.isNotEmpty) {
      return palabra.replaceRange(donde, donde + 1, vocal.first.key);
    }
  }
  return palabra;
}
