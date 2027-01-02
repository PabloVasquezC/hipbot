/// Escribe portada/src/contenido.json con lo que la portada web muestra de la
/// app, para que no se desactualice. Se corre desde la raíz del repositorio:
///
///     dart run herramientas/contenido_portada.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/rimario.dart';
import 'package:hipbot/cerebro/trozos.dart';
import 'package:hipbot/etapas/etapas.dart';
import 'package:hipbot/voz/rivales.dart';

const _titular = ['Tú rapeas primero', 'y te contesta un rapero'];

const _letra = [
  'Traigo en la garganta una palabra que levanta,',
  'la pista se atraganta cuando mi barrio canta.',
  'Piso la cornisa y mi sonrisa no te avisa,',
  'llego con la brisa y me voy de prisa.',
  'Este juego es fuego y yo nunca me entrego,',
  'el que viene con ego se arrepiente luego.',
];

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());
  List<Object> pintar(List<String> versos) {
    final r = buscarRimas(versos, tildar: cerebro.tildar);
    return [for (final (i, v) in versos.indexed) trozos(v, r.tramos[i])];
  }

  final contenido = {
    'titular': pintar(_titular),
    'letra': pintar(_letra),
    'rivales': [
      for (final r in Rival.values)
        {
          'id': r.name,
          'nombre': r.nombre,
          'estilo': r.estilo,
          'aspecto': r.aspecto,
          'saludo': r.saludo,
          'color':
              '#${(r.escenario & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        },
    ],
    'etapas': [
      for (final e in etapas) {'nombre': e.nombre, 'resumen': e.resumen},
    ],
    'lecciones': [
      for (final l in lecciones)
        {
          'titulo': l.titulo,
          'resumen': l.resumen,
          'ejemplo': l.ejemplos.first.texto,
        },
    ],
  };
  File('portada/src/contenido.json').writeAsStringSync(
    '${jsonEncode(contenido)}\n',
  );
}
