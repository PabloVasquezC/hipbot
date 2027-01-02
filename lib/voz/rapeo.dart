/// Convierte cualquier verso en sonido: pide que lo digan y lo estira o encoge
/// para que cada sílaba caiga en su lugar del compás.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../cerebro/fonetica.dart';
import 'flujo.dart';
import 'fonetico.dart';
import 'pistas.dart';
import 'rivales.dart';

/// Muestras por segundo de la voz.
const hzVoz = 24000;

/// Lo que un verso puede adelantarse a su compás, en segundos: la consonante
/// que va antes de la primera vocal.
const adelanto = 0.3;

/// La cuenta antes de empezar: un compás en que el primer golpe va solo con
/// baquetas y los otros tres llevan una palabra. Después del «uno» viene el
/// primer tiempo, que es donde se entra.
const textoCuenta = 'tres dos uno';
const lugaresCuenta = [4.0, 8.0, 12.0, 14.0];

/// Lo que falta para el compás siguiente cuando el rival pasa el turno. Alcanza
/// para que el micrófono abra antes de que le toque al usuario.
const relevo = 0.6;

/// Lo más que se espera a la voz de la cuenta. Si no llega, van solo las
/// baquetas.
const esperaCuenta = Duration(milliseconds: 2500);

final _antesDeVocal = RegExp(r'^[^aeiouAIOWY]*');

/// Lo que la vocal de [silaba] va después de su golpe, en segundos.
///
/// Una sílaba se siente a tiempo un poco antes de su vocal, y más antes mientras
/// más larga es su consonante (Marcus, 1981). El servicio dice dónde empieza a
/// sonar la voz, que en «tiempo» es desde la i, así que esa i no cuenta. Con un
/// quinto de la consonante, la voz queda pegada al golpe de la caja. Los largos
/// son los de api/voz.py.
double ataque(String silaba) {
  final consonantes = _antesDeVocal
      .stringMatch(silaba)!
      .replaceAll(RegExp('[ˈjw]'), '');
  var largo = 0.0;
  for (final sonido in consonantes.split('')) {
    largo += switch (sonido) {
      'ɾ' => 0.025,
      's' || 'ʧ' || 'f' || 'x' || 'r' => 0.075,
      _ => 0.05,
    };
  }
  return 0.2 * largo;
}

/// Un golpe de baquetas en cada tiempo del compás, que empieza en [adelanto].
/// El ataque es seco: marca el tiempo mejor que una voz.
Float32List baquetas(Pista pista) {
  final salida = Float32List(((adelanto + pista.compas + 0.7) * hzVoz).ceil());
  for (var golpe = 0; golpe < 4; golpe++) {
    final desde = ((adelanto + golpe * 4 * pista.semicorchea) * hzVoz).round();
    for (var i = 0; i < hzVoz ~/ 12; i++) {
      final t = i / hzVoz;
      salida[desde + i] =
          0.35 *
          exp(-t * 90) *
          (sin(2 * pi * 2400 * t) + 0.6 * sin(2 * pi * 3700 * t));
    }
  }
  return salida;
}

extension on Float32List {
  void sumar(Float32List otra) {
    for (var i = 0; i < min(length, otra.length); i++) {
      this[i] += otra[i];
    }
  }
}

/// Un verso dicho y el segundo en que empieza la vocal de cada sílaba.
class Toma {
  const Toma(this.muestras, this.vocales);

  final Float32List muestras;
  final List<double> vocales;
}

/// Pide los versos a api/voz.py, que los dice con la voz de cada rival.
class Estudio {
  Estudio([http.Client? red]) : _red = red ?? http.Client();

  final http.Client _red;
  final _tomas = <String, Future<Toma>>{};

  /// Las voces se piden de a una: el servicio demora 1,6 s por verso, pero casi
  /// el triple con dos a la vez.
  Future<void> _fila = Future.value();
  var _enCurso = 0;
  DateTime? _despierto;

  /// En la web, el servicio vive junto a la app.
  static final _servicio = kIsWeb
      ? Uri.base.resolve('/api/voz')
      : Uri.parse('https://hipbot.vercel.app/api/voz');

  /// Avisa al servicio que pronto habrá que rapear: la primera vez demora.
  void despertar() {
    final ahora = DateTime.now();
    final antes = _despierto;
    if (antes != null && ahora.difference(antes).inMinutes < 4) return;
    _despierto = ahora;
    unawaited(_red.get(_servicio).then((_) {}, onError: (_) {}));
  }

  /// Los versos que se van a pedir cuando el servicio esté libre.
  var _porPedir = <(String, String)>[];

  /// Va pidiendo los [versos] que se rapearán después, en orden. Reemplaza a los
  /// que se habían adelantado y todavía no se piden.
  void adelantar(List<String> versos, Rival rival) {
    _porPedir = [for (final v in versos) (v, rival.voz)];
    _seguir();
  }

  void _seguir() {
    if (_enCurso > 0 || _porPedir.isEmpty) return;
    final (verso, voz) = _porPedir.removeAt(0);
    if (_tomas.containsKey('$voz $verso')) return _seguir();
    _toma(verso, voz).then((_) {}, onError: (_) {});
  }

  /// El verso listo para sonar, con su compás empezando en [adelanto].
  Future<Float32List> grabar(
    String verso,
    Rival rival,
    Pista pista, [
    List<double>? donde,
  ]) async {
    final toma = await _toma(verso, rival.voz, donde);
    final salida = Float32List(
      ((adelanto + pista.compas + 0.7) * hzVoz).ceil(),
    );
    final silabas = cantar(palabras(verso));
    final sonidos = fonetico(silabas);
    ajustar(_afinar(toma, rival.tono), [
      for (final (i, l) in (donde ?? lugares(silabas)).indexed)
        adelanto + pista.momento(l) + ataque(sonidos[i]),
    ], salida);
    if (rival.metal) _metalizar(salida);
    return salida;
  }

  final _cuentas = <(Rival, Pista), Future<Float32List>>{};

  /// «Tres, dos, uno» en los tiempos 2, 3 y 4, con baquetas en los cuatro. Empieza en
  /// [adelanto], como un verso. Si la voz no llega pronto, van solo las
  /// baquetas.
  Future<Float32List> cuenta(Rival rival, Pista pista) async {
    final clave = (rival, pista);
    final cuenta = _cuentas[clave] ??= grabar(
      textoCuenta,
      rival,
      pista,
      lugaresCuenta,
    ).then((onda) => onda..sumar(baquetas(pista)));
    cuenta.then(
      (_) {},
      onError: (_) {
        _cuentas.remove(clave);
      },
    );
    try {
      return await cuenta.timeout(esperaCuenta);
    } catch (e) {
      debugPrint('La cuenta va sin voz: $e');
      return baquetas(pista);
    }
  }

  Future<Toma> _toma(String verso, String voz, [List<double>? donde]) {
    final clave = '$voz $verso';
    final sabida = _tomas[clave];
    if (sabida != null) return sabida;
    if (_tomas.length > 40) _tomas.remove(_tomas.keys.first);
    final toma = _tomas[clave] = _fila.then((_) => _pedir(verso, voz, donde));
    _enCurso++;
    _fila = toma.then((_) {}, onError: (_) {}).then((_) {
      _enCurso--;
      _seguir();
    });
    // Puede haber sido la conexión: la próxima vez se intenta de nuevo.
    toma.then(
      (_) {},
      onError: (_) {
        _tomas.remove(clave);
      },
    );
    return toma;
  }

  Future<Toma> _pedir(String verso, String voz, List<double>? donde) async {
    final silabas = cantar(palabras(verso));
    final respuesta = await _red
        .get(
          _servicio.replace(
            queryParameters: {
              'voz': voz,
              'toma': jsonEncode({
                'silabas': fonetico(silabas),
                'palabra': [for (final s in silabas) s.palabra],
                'lugares': donde ?? lugares(silabas),
                'golpe': silabas.last.acento,
              }),
            },
          ),
        )
        .timeout(const Duration(seconds: 25));
    if (respuesta.statusCode != 200) {
      throw http.ClientException('El servicio dio ${respuesta.statusCode}');
    }
    final bytes = respuesta.bodyBytes;
    final datos = ByteData.sublistView(bytes);
    final inicio = 4 + datos.getUint32(0, Endian.little);
    final vocales = jsonDecode(utf8.decode(bytes.sublist(4, inicio))) as List;
    final muestras = Float32List((bytes.length - inicio) ~/ 2);
    for (var i = 0; i < muestras.length; i++) {
      muestras[i] = datos.getInt16(inicio + 2 * i, Endian.little) / 32768;
    }
    return Toma(muestras, [for (final v in vocales) (v as int) / 1000]);
  }
}

/// Sube o baja el tono, como un disco a otra velocidad.
Toma _afinar(Toma toma, double tono) {
  if (tono == 1) return toma;
  final x = toma.muestras;
  final y = Float32List((x.length / tono).floor());
  for (var i = 0; i < y.length; i++) {
    final p = i * tono, a = p.floor();
    final b = min(a + 1, x.length - 1);
    y[i] = x[a] + (x[b] - x[a]) * (p - a);
  }
  return Toma(y, [for (final v in toma.vocales) v / tono]);
}

const _ventana = 720; // 30 ms
const _paso = _ventana ~/ 2;
const _margen = 180;

/// Suma [toma] a [salida] con cada vocal en el segundo que dice [metas].
///
/// Avanza por la grabación más rápido o más lento sin cambiar el tono: copia
/// trozos cortos y elige cada uno para que siga la onda del anterior (WSOLA).
void ajustar(Toma toma, List<double> metas, Float32List salida) {
  final x = toma.muestras, v = toma.vocales;
  final largo = x.length / hzVoz;
  final ultima = v.length - 1;
  final ritmo = ultima > 0
      ? ((metas.last - metas.first) / (v.last - v.first)).clamp(0.6, 1.5)
      : 1.0;

  // Puntos (segundo de salida, segundo de la grabación).
  final puntos = <(double, double)>[(metas.first - v.first, 0)];
  // Tramos de salida en que la voz calla, porque la sílaba ya terminó.
  final pausas = <(double, double)>[];
  for (var i = 0; i < v.length; i++) {
    if (i > 0) {
      // La consonante no se estira, para que ataque firme: se estira la vocal.
      final pausa = pausas.isNotEmpty && pausas.last.$2 > metas[i - 1];
      final corta = min(
        0.08,
        0.4 * min(v[i] - v[i - 1], metas[i] - metas[i - 1]),
      );
      if (!pausa) puntos.add((metas[i] - corta, v[i] - corta));
    }
    puntos.add((metas[i], v[i]));
    if (i == ultima) break;
    final suyo = v[i + 1] - v[i], pedido = metas[i + 1] - metas[i];
    if (pedido <= suyo * 1.9) continue;
    // Demasiado hueco: la vocal se alarga hasta el doble y luego respira.
    final vocal = suyo * 0.6, resto = suyo - vocal;
    final calla = metas[i] + vocal * 2.2, vuelve = metas[i + 1] - resto;
    puntos
      ..add((calla, v[i] + vocal))
      ..add((vuelve, v[i] + vocal));
    pausas.add((calla, vuelve));
  }
  final fin = metas.last + (largo - v.last) * ritmo;
  puntos.add((fin, largo));

  double origen(double t) {
    for (var i = 1; i < puntos.length; i++) {
      final (t1, s1) = puntos[i];
      if (t > t1 && i < puntos.length - 1) continue;
      final (t0, s0) = puntos[i - 1];
      return t1 - t0 < 1e-6 ? s1 : s0 + (s1 - s0) * (t - t0) / (t1 - t0);
    }
    return largo;
  }

  double fuerza(double t) {
    var g = 1.0;
    for (final (a, b) in pausas) {
      if (t > a && t < b) {
        g = min(g, max(max(0, 1 - (t - a) / 0.05), max(0, 1 - (b - t) / 0.02)));
      }
    }
    return g;
  }

  double en(int i) => i < 0 || i >= x.length ? 0 : x[i];

  final primero = (puntos.first.$1 * hzVoz).round();
  final total = ((fin - puntos.first.$1) * hzVoz).round();
  int? previo;
  for (var k = -1; k * _paso < total; k++) {
    final t = primero + k * _paso;
    final centro = (t + _paso) / hzVoz;
    var s = (origen(centro) * hzVoz).round() - _paso;
    if (previo != null) {
      final sigue = previo + _paso;
      var mejor = 0, record = double.negativeInfinity;
      // Si calza con seguir de largo, no hay nada que buscar.
      if ((sigue - s).abs() <= 2) {
        mejor = sigue - s;
      } else {
        for (var d = -_margen; d <= _margen; d += 3) {
          var suma = 0.0, energia = 1e-4;
          for (var j = 0; j < _ventana; j += 4) {
            final a = en(s + d + j);
            suma += a * en(sigue + j);
            energia += a * a;
          }
          final parecido = suma / sqrt(energia);
          if (parecido > record) {
            record = parecido;
            mejor = d;
          }
        }
      }
      s += mejor;
    }
    previo = s;
    final g = fuerza(centro);
    if (g == 0) continue;
    for (var j = 0; j < _ventana; j++) {
      final o = t + j;
      if (o < 0 || o >= salida.length) continue;
      salida[o] +=
          g * en(s + j) * (0.5 - 0.5 * cos(2 * pi * (j + 0.5) / _ventana));
    }
  }
}

/// El timbre de robot: la voz multiplicada por un tono grave y un eco cortísimo.
void _metalizar(Float32List x) {
  const eco = hzVoz ~/ 125;
  for (var i = x.length - 1; i >= 0; i--) {
    final anillo = 0.72 + 0.5 * sin(2 * pi * 62 * i / hzVoz);
    final atras = i >= eco ? x[i - eco] : 0;
    x[i] = 0.85 * (x[i] * anillo + 0.45 * atras);
  }
}

/// Un WAV con [x], para los reproductores que piden un archivo.
Uint8List enWav(Float32List x) {
  final datos = ByteData(44 + 2 * x.length);
  void texto(int donde, String s) {
    for (var i = 0; i < 4; i++) {
      datos.setUint8(donde + i, s.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  datos.setUint32(4, 36 + 2 * x.length, Endian.little);
  texto(8, 'WAVE');
  texto(12, 'fmt ');
  datos
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, hzVoz, Endian.little)
    ..setUint32(28, 2 * hzVoz, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  texto(36, 'data');
  datos.setUint32(40, 2 * x.length, Endian.little);
  for (var i = 0; i < x.length; i++) {
    datos.setInt16(
      44 + 2 * i,
      (x[i].clamp(-1, 1) * 32767).round(),
      Endian.little,
    );
  }
  return datos.buffer.asUint8List();
}
