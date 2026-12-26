/// La parte que piensa: un modelo de lenguaje escribe la respuesta y las reglas
/// del [Cerebro] la revisan. Si el modelo no está, contestan las reglas solas.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cerebro.dart';

/// Un intercambio anterior de la misma batalla.
typedef Cruce = ({List<String> rival, List<String> tu});

/// Todo lo que el modelo necesita para contestar un turno.
class Pedido {
  const Pedido({
    required this.lineas,
    required this.rimas,
    this.antes = const [],
    this.yaDicho = const [],
    this.rechazados = const [],
  });

  final List<String> lineas;

  /// La palabra con la que debe rimar cada verso de la respuesta.
  final List<String> rimas;
  final List<Cruce> antes;
  final List<String> yaDicho;
  final List<Rechazo> rechazados;

  Pedido corregir(List<Rechazo> rechazados) => Pedido(
    lineas: lineas,
    rimas: rimas,
    antes: antes,
    yaDicho: yaDicho,
    rechazados: rechazados,
  );

  Map<String, Object> aJson() => {
    'lineas': lineas,
    'versos': [
      for (final r in rimas) {'rima_con': r},
    ],
    'antes': [
      for (final c in antes) {'rival': c.rival, 'tu': c.tu},
    ],
    'ya_dicho': yaDicho,
    'rechazados': [
      for (final r in rechazados) {'verso': r.verso, 'motivo': r.motivo},
    ],
  };
}

/// Lo que contestó el modelo.
typedef Idea = ({List<String> versos, bool crisis});

abstract interface class Mente {
  /// Devuelve null si no pudo pensar una respuesta. No lanza errores.
  Future<Idea?> pensar(Pedido pedido, Duration espera);
}

/// Le pregunta al servicio de `api/versos.js`, que es quien paga el modelo.
class MenteRemota implements Mente {
  MenteRemota({http.Client? cliente, Uri? direccion})
    : _cliente = cliente ?? http.Client(),
      _direccion =
          direccion ??
          // En la web es el mismo sitio, también en las vistas previas.
          (kIsWeb ? Uri.base : Uri.parse('https://hipbot.vercel.app')).resolve(
            '/api/versos',
          );

  final http.Client _cliente;
  final Uri _direccion;

  /// Hasta cuándo no insistir, si el servicio está apagado o sin saldo.
  DateTime? _descanso;

  @override
  Future<Idea?> pensar(Pedido pedido, Duration espera) async {
    if (_descanso?.isAfter(DateTime.now()) ?? false) return null;
    try {
      final r = await _cliente
          .post(
            _direccion,
            headers: {'content-type': 'application/json'},
            body: jsonEncode(pedido.aJson()),
          )
          .timeout(espera);
      if (r.statusCode != 200) {
        // 404: un servidor de desarrollo, que no trae el servicio.
        if (const {404, 429, 503}.contains(r.statusCode)) {
          _descanso = DateTime.now().add(const Duration(minutes: 1));
        }
        return null;
      }
      final datos = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      return (
        versos: [for (final v in datos['versos'] as List) v as String],
        crisis: datos['crisis'] == true,
      );
    } catch (e) {
      // Sin internet, tarde o con algo ilegible: contestan las reglas.
      debugPrint('El modelo no respondió: $e');
      return null;
    }
  }
}

/// Lo que se espera al modelo en total antes de contestar con las reglas.
const _paciencia = Duration(seconds: 14);

/// Si el primer intento tardó más que esto, no se le pide que corrija.
const _tardanza = Duration(seconds: 7);

/// Contesta un turno con lo mejor que haya: el modelo revisado o las reglas.
/// [dicho] es todo lo que ya dijo el bot, para no repetirse.
Future<Contestacion> pensarRespuesta(
  Cerebro cerebro,
  Mente? mente,
  List<String> lineas, {
  List<Cruce> antes = const [],
  List<Respuesta> dicho = const [],
  int? largo,
}) async {
  Contestacion reglas() => cerebro.contestar(lineas, dicho, largo);
  // Una crisis no se le consulta a nadie.
  if (mente == null || cerebro.enCrisis(lineas)) return reglas();

  final reloj = Stopwatch()..start();
  final pedido = Pedido(
    lineas: lineas,
    rimas: cerebro.rimasPedidas(lineas, largo),
    antes: antes.length > 4 ? antes.sublist(antes.length - 4) : antes,
    yaDicho: [for (final r in dicho.reversed.take(16)) r.texto],
  );
  final idea = await mente.pensar(pedido, _paciencia);
  if (idea == null) return reglas();
  if (idea.crisis) return Contestacion.pausa;

  var revision = cerebro.revisar(lineas, idea.versos, dicho, largo);
  if (revision.rechazos.isNotEmpty && reloj.elapsed < _tardanza) {
    final otra = await mente.pensar(
      pedido.corregir(revision.rechazos),
      _paciencia - reloj.elapsed,
    );
    if (otra != null && !otra.crisis) {
      final segunda = cerebro.revisar(lineas, otra.versos, dicho, largo);
      if (segunda.rechazos.length < revision.rechazos.length) {
        revision = segunda;
      }
    }
  }
  return revision.contestacion ?? reglas();
}
