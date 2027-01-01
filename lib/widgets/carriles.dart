import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../entrena/calza.dart';
import '../tema.dart';
import 'pagina.dart';

/// Un carril por vocal, con los colores que tienen en toda la app.
const _timbres = [Timbre.a, Timbre.e, Timbre.i, Timbre.o, Timbre.u];

/// La pista por donde bajan las terminaciones hasta la línea.
class Carriles extends StatefulWidget {
  const Carriles(this.juego, this.van, {super.key});

  final JuegoDeCalzar juego;

  /// Los compases que van, o null si todavía no parte.
  final ValueListenable<double?> van;

  @override
  State<Carriles> createState() => _CarrilesState();
}

class _CarrilesState extends State<Carriles> {
  final _letras = <(String, Color), TextPainter>{};

  TextPainter _letra(String texto, Color color) =>
      _letras[(texto, color)] ??= TextPainter(
        text: TextSpan(text: texto, style: titular(color, 30)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void dispose() {
    for (final l in _letras.values) {
      l.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _Pintor(widget.juego, widget.van, Colores.de(context), _letra),
  );
}

class _Pintor extends CustomPainter {
  _Pintor(this.juego, this.van, this.c, this.letra) : super(repaint: van);

  final JuegoDeCalzar juego;
  final ValueListenable<double?> van;
  final Colores c;
  final TextPainter Function(String, Color) letra;

  /// Cuánto se achica lo que está al fondo.
  static const _fondo = 1.5;

  @override
  void paint(Canvas lienzo, Size caja) {
    final ahora = van.value ?? -1;
    final linea = caja.height * 0.82;
    // La pista empieza justo en el borde de arriba.
    const lejos = 1 / (1 + _fondo), horizonte = lejos / (1 - lejos);
    final medio = caja.width / 2, ancho = min(caja.width - 20, 460) / 5;

    // Lo que falta para la línea, de 0 a 1, da la escala; lo demás sale de ahí.
    double escala(double compas) =>
        1 / (1 + _fondo * max(-0.25, (compas - ahora) / juego.nivel.vista));
    double alto(double s) => linea * (s - horizonte * (1 - s));
    double lado(double lugar, double s) => medio + (lugar - 2.5) * ancho * s;

    const arriba = lejos, abajo = 1.5;
    lienzo.save();
    lienzo.clipRect(Offset.zero & caja);

    for (final (i, timbre) in _timbres.indexed) {
      final carril = Path()
        ..moveTo(lado(i + 0.0, arriba), alto(arriba))
        ..lineTo(lado(i + 1.0, arriba), alto(arriba))
        ..lineTo(lado(i + 1.0, abajo), alto(abajo))
        ..lineTo(lado(i + 0.0, abajo), alto(abajo))
        ..close();
      final color = Colores.timbres[timbre]!;
      lienzo.drawPath(
        carril,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.16)],
          ).createShader(Rect.fromLTRB(0, alto(arriba), caja.width, linea)),
      );
    }
    for (var i = 0; i <= 5; i++) {
      lienzo.drawLine(
        Offset(lado(i.toDouble(), arriba), alto(arriba)),
        Offset(lado(i.toDouble(), abajo), alto(abajo)),
        Paint()
          ..color = c.tinta.withValues(alpha: 0.22)
          ..strokeWidth = 1,
      );
    }

    // Un trazo en cada golpe, más fuerte en el uno.
    for (
      var g = ((ahora - 0.3) * 4).ceil();
      g / 4 < ahora + juego.nivel.vista;
      g++
    ) {
      final s = escala(g / 4);
      lienzo.drawLine(
        Offset(lado(0, s), alto(s)),
        Offset(lado(5, s), alto(s)),
        Paint()
          ..color = c.tinta.withValues(alpha: (g % 4 == 0 ? 0.34 : 0.12) * s)
          ..strokeWidth = 1.5 * s,
      );
    }

    // La línea, con una marca por carril.
    lienzo.drawLine(
      Offset(lado(0, 1), linea),
      Offset(lado(5, 1), linea),
      Paint()
        ..color = c.tinta
        ..strokeWidth = 3,
    );
    for (final (i, timbre) in _timbres.indexed) {
      final lugar = Offset(lado(i + 0.5, 1), linea);
      lienzo
        ..drawCircle(lugar, 11, Paint()..color = c.fondo)
        ..drawCircle(
          lugar,
          11,
          Paint()
            ..color = Colores.timbres[timbre]!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
    }

    // De la más lejana a la más cercana, para que esta quede encima.
    for (final n in juego.notas.reversed) {
      if (n.calzada || n.compas > ahora + juego.nivel.vista) continue;
      final s = escala(n.compas);
      if (s > 1.45) continue;
      final pasada = n.perdida;
      final color = Colores.timbres[n.terminacion.timbre]!;
      final texto = letra('-${n.terminacion.texto}', Colores.tintaOscura);
      final carril = _timbres.indexOf(n.terminacion.timbre);
      final double w = max(64, texto.width + 24), h = 44;
      // Las largas de las orillas no se salen de la pantalla.
      final double x = lado(carril + 0.5, s).clamp(
        min(w * s / 2 + 4, medio),
        max(caja.width - w * s / 2 - 4, medio),
      );
      // Entra de a poco y se apaga al pasar la línea.
      final luz =
          ((s - arriba) / 0.08).clamp(0.0, 1.0) *
          (s > 1 ? (1.45 - s) / 0.45 : 1);
      lienzo
        ..save()
        ..translate(x, alto(s))
        ..scale(s);
      final ficha = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        const Radius.circular(22),
      );
      lienzo
        ..saveLayer(
          ficha.outerRect.inflate(6),
          Paint()..color = Colors.white.withValues(alpha: luz),
        )
        ..drawRRect(
          ficha.shift(const Offset(0, 4)),
          Paint()..color = Color.lerp(color, Colors.black, 0.55)!,
        )
        ..drawRRect(ficha, Paint()..color = pasada ? c.apagada : color);
      texto.paint(lienzo, Offset(-texto.width / 2, -texto.height / 2));
      lienzo
        ..restore()
        ..restore();
    }

    // Lo que calza estalla en su carril, con la palabra que se dijo.
    for (final n in juego.notas) {
      if (!n.calzada) continue;
      final hace = (ahora - n.resuelta!) * juego.segundosPorCompas;
      if (hace < 0 || hace > 0.8) continue;
      final t = hace / 0.8, queda = 1 - t;
      final color = Colores.timbres[n.terminacion.timbre]!;
      final carril = _timbres.indexOf(n.terminacion.timbre);
      final lugar = Offset(lado(carril + 0.5, 1), linea);
      lienzo
        ..drawCircle(
          lugar,
          12 + 46 * Curves.easeOut.transform(t),
          Paint()
            ..color = color.withValues(alpha: queda)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8 * queda,
        )
        ..drawCircle(lugar, 11, Paint()..color = color);
      final texto = letra(n.palabra!, color);
      texto.paint(
        lienzo,
        Offset(
          (lugar.dx - texto.width / 2).clamp(
            4.0,
            max(4.0, caja.width - texto.width - 4),
          ),
          linea - 52 - 26 * Curves.easeOut.transform(t),
        ),
      );
    }
    lienzo.restore();
  }

  @override
  bool shouldRepaint(_Pintor anterior) => true;
}
