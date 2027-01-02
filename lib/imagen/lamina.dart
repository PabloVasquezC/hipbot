import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../tema.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/verso.dart';

/// Los versos seguidos de una misma voz, con lo que se pinta en cada uno.
class Estrofa {
  const Estrofa(this.lineas, this.tramos, {this.quien, this.pausas = const {}});

  final List<String> lineas;
  final List<List<Tramo>> tramos;

  /// De quién es, si en la lámina hay más de una voz.
  final String? quien;

  /// Los versos que llevan un espacio antes, porque abren una estrofa.
  final Set<int> pausas;
}

/// La imagen que se comparte: la letra con sus colores sobre la tarima, sin
/// botones ni menús. Mide [ancho] por [alto], y crece si la letra es larga.
class Lamina extends StatelessWidget {
  const Lamina(this.estrofas, {super.key, this.titulo = ''});

  final List<Estrofa> estrofas;

  /// Lo que va arriba: de quién es la letra, o «Mi letra» si no se sabe.
  final String titulo;

  /// Solo con las líneas de esos [lugares], contadas de corrido. Conservan sus
  /// colores aunque su pareja no venga. Si queda una sola voz, va en el título.
  Lamina solo(Set<int> lugares) {
    final quedan = <Estrofa>[];
    var van = 0;
    for (final e in estrofas) {
      final suyas = [
        for (var i = 0; i < e.lineas.length; i++)
          if (lugares.contains(van + i)) i,
      ];
      van += e.lineas.length;
      if (suyas.isEmpty) continue;
      quedan.add(
        Estrofa(
          [for (final i in suyas) e.lineas[i]],
          [for (final i in suyas) e.tramos.elementAtOrNull(i) ?? const []],
          quien: e.quien,
          pausas: {
            for (var j = 1; j < suyas.length; j++)
              // También si el que abría la estrofa no viene.
              if (e.pausas.any((p) => p > suyas[j - 1] && p <= suyas[j])) j,
          },
        ),
      );
    }
    if (quedan case [
      Estrofa(:final lineas, :final tramos, :final quien?, :final pausas),
    ]) {
      return Lamina([
        Estrofa(lineas, tramos, pausas: pausas),
      ], titulo: quien == yo ? '' : quien);
    }
    return Lamina(quedan, titulo: titulo);
  }

  /// Cómo se llama el usuario si no ha elegido nombre.
  static const yo = 'Yo';

  static const ancho = 1080.0;

  /// Vertical, como se ve más grande en un teléfono.
  static const alto = 1350.0;

  /// Hay teléfonos que no dibujan imágenes más altas que esto.
  static const altoMaximo = 4096.0;

  static const _margen = 80.0;
  static const _anchoDeLetra = ancho - 2 * _margen;

  /// Lo que ocupan el título, el pie y los márgenes.
  static const _resto = 440.0;
  static const _altoDeQuien = 56.0;
  static const _entreEstrofas = 44.0;

  /// Desde este tamaño se prefiere que cada verso quepa en un renglón.
  static const _comodo = 50.0;

  static TextStyle _letra(Color color, double tamano) =>
      titular(color, tamano).copyWith(height: 1.2, letterSpacing: 0);

  static double _entreVersos(double tamano) => tamano * 0.3;

  /// Cuánto mide la letra con ese [tamano], y si algún verso se parte.
  (double, bool) _medir(double tamano) {
    var total = _entreEstrofas * (estrofas.length - 1);
    var parte = false;
    for (final e in estrofas) {
      if (e.quien != null) total += _altoDeQuien;
      total += _entreVersos(tamano) * (e.lineas.length - 1);
      total += _entreEstrofas * e.pausas.length;
      for (final linea in e.lineas) {
        final p = TextPainter(
          text: TextSpan(text: linea, style: _letra(Colors.white, tamano)),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: _anchoDeLetra);
        total += p.height;
        parte = parte || p.height > tamano * 1.9;
        p.dispose();
      }
    }
    return (total, parte);
  }

  /// La letra más grande que cabe. Si es larga crece la lámina, y solo al
  /// llegar al máximo se achica más.
  double get tamano {
    double? cabe;
    for (var t = 92.0; t >= 42; t -= 2) {
      final (total, parte) = _medir(t);
      if (total > alto - _resto) continue;
      cabe ??= t;
      if (!parte && t >= _comodo) return t;
    }
    if (cabe != null) return cabe;
    for (var t = 42.0; t > 24; t -= 2) {
      if (_medir(t).$1 <= altoMaximo - _resto) return t;
    }
    return 24;
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final tamano = this.tamano;
    final presentes = {
      for (final e in estrofas)
        for (final verso in e.tramos)
          for (final t in verso) t.timbre,
    };
    final pie = TextStyle(
      fontFamily: 'Barlow',
      fontSize: 30,
      height: 1.2,
      fontWeight: FontWeight.w500,
      color: c.apagada,
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: ancho,
        constraints: const BoxConstraints(minHeight: alto),
        color: c.fondo,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              // Si la letra empieza arriba, las luces le dejan el fondo oscuro.
              height: _medir(tamano).$1 > alto - _resto ? 300 : 460,
              child: const Escenario(child: SizedBox.expand()),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: alto),
              child: Padding(
                padding: const EdgeInsets.all(_margen),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 100,
                      width: _anchoDeLetra,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: Text(
                          titulo.isEmpty ? 'Mi letra' : titulo,
                          style: titular(c.tinta, 76),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: _entreEstrofas,
                      children: [
                        for (final e in estrofas) _estrofa(c, e, tamano),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Row(
                        children: [
                          for (final t in Timbre.values)
                            if (presentes.contains(t)) ...[
                              Icon(
                                Icons.circle,
                                size: 22,
                                color: Colores.timbres[t],
                              ),
                              const SizedBox(width: 10),
                              Text(t.nombre, style: pie),
                              const SizedBox(width: 28),
                            ],
                          const Spacer(),
                          Text(
                            'hipbot.vercel.app',
                            style: pie.copyWith(color: c.tinta),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _estrofa(Colores c, Estrofa e, double tamano) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (e.quien case final quien?)
        SizedBox(
          height: _altoDeQuien,
          child: Text(
            quien,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 32,
              height: 1.2,
              color: c.apagada,
            ),
          ),
        ),
      for (final (i, linea) in e.lineas.indexed)
        Padding(
          padding: EdgeInsets.only(
            top:
                (i == 0 ? 0 : _entreVersos(tamano)) +
                (e.pausas.contains(i) ? _entreEstrofas : 0),
          ),
          child: Verso(
            linea,
            estilo: _letra(c.tinta, tamano),
            tramos: e.tramos.elementAtOrNull(i) ?? const [],
          ),
        ),
    ],
  );
}
