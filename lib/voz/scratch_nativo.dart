/// El vinilo bajo la mano en Android. El sonido lo hace Scratch.kt, porque el
/// reproductor de los teléfonos no puede tocar hacia atrás.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ScratchNativo {
  static const _canal = MethodChannel('hipbot/scratch');

  String? _pedida;
  String? _lista;

  /// Si la última pista que se cargó ya se puede agarrar.
  bool get listo => _pedida != null && _pedida == _lista;

  /// Lee entera la grabación de [ruta], mientras la pista ya suena.
  Future<void> cargar(String ruta) async {
    if (_pedida == ruta) return;
    _pedida = ruta;
    _lista = null;
    try {
      final bien = await _canal.invokeMethod<bool>('cargar', ruta) ?? false;
      if (_pedida != ruta) return;
      bien ? _lista = ruta : _pedida = null;
    } catch (e) {
      debugPrint('Aquí no se puede scratchear: $e');
      if (_pedida == ruta) _pedida = null;
    }
  }

  /// La mano cae en el segundo [van] de la grabación, que sonaba a [velocidad].
  void agarrar({
    required double van,
    required double velocidad,
    required double nivel,
  }) =>
      _mandar('agarrar', {'van': van, 'velocidad': velocidad, 'nivel': nivel});

  /// Dónde va la mano: a cuántos segundos de grabación de donde agarró.
  void girar(double segundos) => _mandar('girar', segundos);

  void soltar() => _mandar('soltar');

  void _mandar(String orden, [Object? datos]) => unawaited(
    _canal
        .invokeMethod<void>(orden, datos)
        .catchError((Object e) => debugPrint('El scratch falló: $e')),
  );
}
