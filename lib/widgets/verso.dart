import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../cerebro/trucos.dart';
import '../tema.dart';

/// Una línea de texto con las sílabas que riman pintadas según cómo suenan: el
/// mismo color es el mismo sonido. Lo que no rima queda como está, y los juegos
/// de palabras van subrayados. Las palabras de un recurso literario llevan un
/// fondo claro, que no se confunde con los colores de los sonidos.
class Verso extends StatelessWidget {
  const Verso(
    this.texto, {
    super.key,
    required this.estilo,
    this.tramos = const [],
    this.marcas = const [],
  });

  final String texto;
  final TextStyle estilo;
  final List<Tramo> tramos;

  /// Las palabras que arman un recurso literario.
  final List<Lugar> marcas;

  @override
  Widget build(BuildContext context) {
    if (tramos.isEmpty && marcas.isEmpty) return Text(texto, style: estilo);
    // Si dos tramos ocupan el mismo lugar, como en «flow» o «20», vale el que
    // suena último.
    final lugares = {for (final t in tramos) t.inicio: t};
    final trozos = <TextSpan>[];

    var hasta = 0;
    for (final inicio in lugares.keys.toList()..sort()) {
      final t = lugares[inicio]!;
      if (inicio < hasta) continue;
      final color = Colores.timbres[t.timbre]!;
      trozos
        ..add(TextSpan(text: texto.substring(hasta, inicio)))
        ..add(
          TextSpan(
            text: texto.substring(inicio, t.fin),
            style: TextStyle(
              color: color,
              decoration: t.juego ? TextDecoration.underline : null,
              decorationColor: color,
              decorationThickness: 2,
            ),
          ),
        );
      hasta = t.fin;
    }
    trozos.add(TextSpan(text: texto.substring(hasta)));
    final letra = TextSpan(
      style: DefaultTextStyle.of(context).style.merge(estilo),
      children: trozos,
    );
    final verso = Text.rich(letra, semanticsLabel: texto);
    if (marcas.isEmpty) return verso;
    return CustomPaint(
      painter: _Fondos(
        letra,
        marcas,
        Colores.de(context).marca,
        MediaQuery.textScalerOf(context),
      ),
      child: verso,
    );
  }
}

/// El fondo de las palabras marcadas, de una pieza aunque tengan varios colores.
class _Fondos extends CustomPainter {
  const _Fondos(this.letra, this.marcas, this.color, this.escala);

  final TextSpan letra;
  final List<Lugar> marcas;
  final Color color;
  final TextScaler escala;

  @override
  void paint(Canvas canvas, Size size) {
    // Lo mismo que dibuja el texto, para saber dónde quedó cada palabra.
    final medida = TextPainter(
      text: letra,
      textDirection: TextDirection.ltr,
      textScaler: escala,
    )..layout(maxWidth: size.width);
    final pintura = Paint()..color = color;
    for (final (:inicio, :fin) in {
      for (final m in marcas) (inicio: m.inicio, fin: m.fin),
    }) {
      // Una por renglón, si lo marcado pasa de uno a otro.
      final renglones = <double, Rect>{};
      for (final caja in medida.getBoxesForSelection(
        TextSelection(baseOffset: inicio, extentOffset: fin),
      )) {
        final r = caja.toRect();
        renglones.update(
          r.top.roundToDouble(),
          (otra) => otra.expandToInclude(r),
          ifAbsent: () => r,
        );
      }
      for (final r in renglones.values) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(r.left - 3, r.top + 1, r.right + 3, r.bottom - 1),
            const Radius.circular(5),
          ),
          pintura,
        );
      }
    }
    medida.dispose();
  }

  @override
  bool shouldRepaint(_Fondos otro) =>
      letra != otro.letra ||
      marcas != otro.marcas ||
      color != otro.color ||
      escala != otro.escala;
}
