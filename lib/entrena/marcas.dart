/// Los récords de entrenamiento que guarda el perfil.
library;

import 'calza.dart';

/// Cuánto puede durar el minuto libre, en segundos.
const duraciones = {30: '30 s', 60: '1 min', 120: '2 min'};

String marcaDeMinuto(int segundos) => 'minuto-$segundos';

/// La marca de cada entrenamiento y cómo se llama su récord.
final entrenamientos = {
  for (final n in Nivel.values)
    for (final p in Practica.values)
      marcaDeCalza(n, p):
          'Récord en Calza la rima, ${n.nombre}'
          '${p == Practica.todo ? '' : ', ${p.nombre.toLowerCase()}'}',
  for (final MapEntry(key: segundos, value: nombre) in duraciones.entries)
    marcaDeMinuto(segundos): 'Récord en Minuto libre, $nombre',
};
