/// La voz que viaja entre los dos teléfonos: cómo se corta, se comprime y se
/// vuelve a armar sin que se note la costura.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../voz/rapeo.dart' show hzVoz;

/// Un trozo de la voz. [desde] es su primera muestra, contada desde el golpe en
/// que empieza el turno; puede ser negativa si el verso entra antes.
class Trozo {
  const Trozo(this.desde, this.largo, this.previa, this.indice, this.datos);

  factory Trozo.leer(Map<String, Object?> d) => Trozo(
    (d['d']! as num).toInt(),
    (d['n']! as num).toInt(),
    (d['p']! as num).toInt(),
    (d['i']! as num).toInt(),
    base64Decode(d['m']! as String),
  );

  final int desde;
  final int largo;

  /// El estado del compresor al empezar, para abrir este trozo aunque se haya
  /// perdido el anterior.
  final int previa, indice;
  final Uint8List datos;

  Map<String, Object?> anotar() => {
    'd': desde,
    'n': largo,
    'p': previa,
    'i': indice,
    'm': base64Encode(datos),
  };

  /// Las muestras del trozo y una más, la primera del siguiente.
  Float32List abrir() {
    if (largo < 0 || datos.length < (largo + 2) ~/ 2) {
      throw const FormatException('Trozo de voz incompleto');
    }
    final adpcm = _Adpcm(previa.clamp(-32768, 32767), indice.clamp(0, 88));
    final salida = Float32List(largo + 1);
    for (var i = 0; i <= largo; i++) {
      adpcm.seguir(datos[i >> 1] >> (i.isEven ? 0 : 4) & 15);
      salida[i] = adpcm.previa / 32768;
    }
    return salida;
  }
}

/// IMA ADPCM: cuatro bits por muestra, la misma cuenta en cualquier teléfono.
class _Adpcm {
  _Adpcm([this.previa = 0, this.indice = 0]);

  int previa, indice;

  static const _indices = [-1, -1, -1, -1, 2, 4, 6, 8];
  static const _pasos = [
    7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, //
    45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209,
    230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876,
    963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024,
    3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493,
    10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086,
    29794, 32767,
  ];

  void seguir(int codigo) {
    final paso = _pasos[indice];
    var salto = paso >> 3;
    if (codigo & 4 != 0) salto += paso;
    if (codigo & 2 != 0) salto += paso >> 1;
    if (codigo & 1 != 0) salto += paso >> 2;
    previa = (previa + (codigo & 8 != 0 ? -salto : salto)).clamp(-32768, 32767);
    indice = (indice + _indices[codigo & 7]).clamp(0, 88);
  }

  int codificar(int muestra) {
    final paso = _pasos[indice];
    var resto = muestra - previa;
    var codigo = 0;
    if (resto < 0) {
      codigo = 8;
      resto = -resto;
    }
    codigo |= min(7, resto * 4 ~/ paso);
    seguir(codigo);
    return codigo;
  }
}

/// Cuánto se junta antes de mandar.
const largoDeTrozo = hzVoz ~/ 4;

/// Lo que se manda de más a cada lado del turno, en segundos: la voz entra un
/// poco antes del primer golpe, y la última rima se estira.
const orilla = 0.4;

/// Corta lo que oye el micrófono en trozos contados desde el golpe de entrada.
class Cortador {
  /// [golpe] es el segundo, en el reloj del micrófono, en que se oyó ahí
  /// el golpe de entrada, y [dura] lo que dura el turno.
  Cortador({required this.golpe, required double dura, required this.alCortar})
    : _sigue = -(orilla * hzVoz).round(),
      _fin = ((dura + orilla) * hzVoz).round();

  final double golpe;
  final void Function(Trozo) alCortar;
  final _adpcm = _Adpcm();
  final _listas = <int>[];

  /// La próxima muestra por calcular.
  int _sigue;
  final int _fin;
  late final int _comienzo = _sigue;

  /// Lo más fuerte que se ha oído, de 0 a 1.
  var fuerza = 0.0;
  var _cerrado = false;
  bool get cerrado => _cerrado;

  /// Lo que quedó de la entrega anterior.
  var _cola = Float32List(0);

  /// Recibe [x], que empieza en el segundo [cuando] y trae [hz] muestras por
  /// segundo. Las entregas vienen en orden.
  void oir(double cuando, Float32List x, double hz) {
    if (_cerrado) return;
    final junto = Float32List(_cola.length + x.length)
      ..setAll(0, _cola)
      ..setAll(_cola.length, x);
    final inicio = cuando - _cola.length / hz;
    final razon = hz / hzVoz;
    double lugar(int i) => (golpe + i / hzVoz - inicio) * hz;
    while (_sigue <= _fin) {
      final a = lugar(_sigue), b = a + max(razon, 1.0);
      if (b + 1 > junto.length) break;
      _sumar(a < 0 ? 0 : _promedio(junto, a, b));
    }
    final usado = lugar(_sigue).floor().clamp(0, junto.length);
    _cola = Float32List.sublistView(junto, usado);
    if (_sigue > _fin) {
      _cortar(_listas.length - 1);
      _cerrado = true;
    }
  }

  /// El promedio de la onda entre dos lugares: baja la frecuencia de muestreo sin
  /// que los agudos se conviertan en ruido.
  static double _promedio(Float32List x, double a, double b) {
    var suma = 0.0;
    for (var i = a.floor(); i < b; i++) {
      final parte = min(b, i + 1.0) - max(a, i.toDouble());
      if (parte > 0) suma += x[i] * parte;
    }
    return suma / (b - a);
  }

  void _sumar(double valor) {
    // Entra y sale de a poco, para que no suene un clic.
    final borde = min(_sigue - _comienzo, _fin - _sigue) / (hzVoz ~/ 100);
    fuerza = max(fuerza, valor.abs());
    _listas.add((valor.clamp(-1.0, 1.0) * min(1.0, borde) * 32767).round());
    _sigue++;
    if (_listas.length > largoDeTrozo) _cortar(largoDeTrozo);
  }

  void _cortar(int largo) {
    final datos = Uint8List((largo + 2) ~/ 2);
    final previa = _adpcm.previa, indice = _adpcm.indice;
    for (var i = 0; i < largo; i++) {
      datos[i >> 1] |= _adpcm.codificar(_listas[i]) << (i.isEven ? 0 : 4);
    }
    // Una de más, que el siguiente vuelve a decir igual: con ella se unen.
    final copia = _Adpcm(_adpcm.previa, _adpcm.indice);
    datos[largo >> 1] |=
        copia.codificar(_listas[largo]) << (largo.isEven ? 0 : 4);
    final desde = _sigue - _listas.length;
    _listas.removeRange(0, largo);
    alCortar(Trozo(desde, largo, previa, indice, datos));
  }
}

/// Las muestras de [trozo] para un parlante de [hz], y el número de la primera
/// contado desde el golpe de entrada. Dos trozos seguidos quedan pegados.
(int, Float32List) estirar(Trozo trozo, double hz) {
  final x = trozo.abrir();
  final razon = hz / hzVoz;
  final desde = (trozo.desde * razon).ceil();
  final hasta = ((trozo.desde + trozo.largo) * razon).ceil();
  final salida = Float32List(hasta - desde);
  for (var k = 0; k < salida.length; k++) {
    final p = (desde + k) / razon - trozo.desde;
    final a = p.floor().clamp(0, trozo.largo - 1);
    salida[k] = x[a] + (x[a + 1] - x[a]) * (p - a);
  }
  return (desde, salida);
}

/// Cuánto después de cada golpe se oye en [x] la palma del usuario, en segundos.
/// Suma lo que demora el sonido en salir y el micrófono en entregarlo, con los
/// audífonos que tenga puestos. [golpes] son los segundos de [x] en que
/// sonaron. Null si las palmas no se oyen o no son parejas.
double? medirPalmas(Float32List x, double hz, List<double> golpes) {
  final paso = hz ~/ 500; // 2 ms
  // No siempre cabe un número entero de muestras, y el error se junta.
  final porSegundo = hz / paso;
  final niveles = [
    for (var i = 0; i + paso <= x.length; i += paso)
      sqrt(
        [for (var j = 0; j < paso; j++) x[i + j] * x[i + j]]
                .reduce((a, b) => a + b) /
            paso,
      ),
  ];
  if (niveles.isEmpty) return null;
  final tope = niveles.reduce(max);
  final orden = [...niveles]..sort();
  final fondo = orden[orden.length ~/ 2];
  if (tope < 0.01 || tope < fondo * 6) return null;
  final umbral = max(tope * 0.25, fondo * 4);
  final demoras = <double>[];
  for (final golpe in golpes) {
    final desde = max(0, (golpe - 0.1) * porSegundo).round();
    final hasta = min(niveles.length, ((golpe + 0.45) * porSegundo).round());
    for (var i = desde; i < hasta; i++) {
      if (niveles[i] < umbral) continue;
      demoras.add(i / porSegundo - golpe);
      break;
    }
  }
  if (demoras.length < max(4, golpes.length * 0.6)) return null;
  demoras.sort();
  final medio = demoras[demoras.length ~/ 2];
  final parejas = demoras.where((d) => (d - medio).abs() < 0.05).length;
  return parejas < demoras.length * 0.6 ? null : medio;
}
