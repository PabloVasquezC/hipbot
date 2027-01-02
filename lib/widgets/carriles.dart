import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../entrena/calza.dart';
import '../entrena/retos.dart';
import '../tema.dart';
import 'pagina.dart';

/// Un carril por vocal, con los colores que tienen en toda la app.
const _timbres = [Timbre.a, Timbre.e, Timbre.i, Timbre.o, Timbre.u];

/// El color de un reto: el de su vocal o, si es un recurso, el del [acento].
Color colorDeReto(Reto reto, Color acento) => switch (reto) {
  Terminacion(:final timbre) => Colores.timbres[timbre]!,
  Recurso() => acento,
};

/// La pista por donde bajan los retos hasta la línea.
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
        text: TextSpan(text: texto, style: titular(color, 32)),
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

  /// Lo que dura el estallido de un acierto, en segundos.
  static const _estallido = 0.9;

  @override
  void paint(Canvas lienzo, Size caja) {
    final ahora = van.value ?? -1;
    final linea = caja.height * 0.84;
    // La pista empieza justo en el borde de arriba.
    const arriba = 1 / (1 + _fondo), abajo = 1.5;
    const horizonte = arriba / (1 - arriba);
    final medio = caja.width / 2, ancho = min(caja.width - 20, 460) / 5;

    // Lo que falta para la línea, de 0 a 1, da la escala; lo demás sale de ahí.
    double escala(double compas) =>
        1 / (1 + _fondo * max(-0.25, (compas - ahora) / juego.nivel.vista));
    double alto(double s) => linea * (s - horizonte * (1 - s));
    double lado(double lugar, double s) => medio + (lugar - 2.5) * ancho * s;
    Path franja(double desde, double hasta, double s1, double s2) => Path()
      ..moveTo(lado(desde, s1), alto(s1))
      ..lineTo(lado(hasta, s1), alto(s1))
      ..lineTo(lado(hasta, s2), alto(s2))
      ..lineTo(lado(desde, s2), alto(s2))
      ..close();

    // Cada golpe enciende un poco la pista, y más si la racha multiplica.
    final golpe = 1 - (ahora * 4) % 1;
    final fuerza = 0.10 + 0.07 * juego.multiplicador + 0.06 * golpe * golpe;

    lienzo
      ..save()
      ..clipRect(Offset.zero & caja);
    final marco = Rect.fromLTRB(0, 0, caja.width, linea);
    for (final (i, timbre) in _timbres.indexed) {
      final color = Colores.timbres[timbre]!;
      lienzo.drawPath(
        franja(i + 0.0, i + 1.0, arriba, abajo),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0),
              color.withValues(alpha: fuerza),
            ],
          ).createShader(marco),
      );
    }
    for (var i = 0; i <= 5; i++) {
      final orilla = i == 0 || i == 5;
      lienzo.drawLine(
        Offset(lado(i.toDouble(), arriba), alto(arriba)),
        Offset(lado(i.toDouble(), abajo), alto(abajo)),
        Paint()
          ..color = orilla && juego.multiplicador > 1
              ? c.acento
              : c.tinta.withValues(alpha: orilla ? 0.5 : 0.2)
          ..strokeWidth = orilla ? 2.5 : 1,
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
          ..color = c.tinta.withValues(alpha: (g % 4 == 0 ? 0.34 : 0.10) * s)
          ..strokeWidth = 1.5 * s,
      );
    }

    // La línea late con la pista. Cada carril tiene su marca.
    lienzo.drawLine(
      Offset(lado(0, 1), linea),
      Offset(lado(5, 1), linea),
      Paint()
        ..color = c.tinta
        ..strokeWidth = 3 + 2 * golpe * golpe,
    );
    for (final (i, timbre) in _timbres.indexed) {
      final lugar = Offset(lado(i + 0.5, 1), linea);
      lienzo
        ..drawCircle(lugar, 13, Paint()..color = c.fondo)
        ..drawCircle(
          lugar,
          13,
          Paint()
            ..color = Colores.timbres[timbre]!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
    }

    double centro(Reto r) => switch (r) {
      Terminacion(:final timbre) => _timbres.indexOf(timbre) + 0.5,
      Recurso() => 2.5,
    };

    // De la más lejana a la más cercana, para que esta quede encima.
    for (final n in juego.notas.reversed) {
      if (n.compas > ahora + juego.nivel.vista) continue;
      final color = colorDeReto(n.reto, c.acento);
      if (n.resuelta case final cuando?) {
        final hace = (ahora - cuando) * juego.segundosPorCompas;
        if (hace < 0 || hace > _estallido) continue;
        final t = hace / _estallido;
        final lugar = Offset(lado(centro(n.reto), 1), linea);
        n.calzada
            ? _estallar(lienzo, caja, n, lugar, t, color, lado)
            : _apagar(lienzo, lugar, t, n.reto is Recurso ? ancho * 2.5 : 13);
        continue;
      }
      // Ya tocó la línea y falta que el micrófono entregue la palabra: se queda
      // ahí, gastando lo que le queda.
      final pasaron = (ahora - n.compas) * juego.segundosPorCompas;
      if (pasaron > 0) {
        final queda = (1 - pasaron / juego.espera(n)).clamp(0.0, 1.0);
        _esperar(
          lienzo,
          n.reto,
          Offset(lado(centro(n.reto), 1), linea),
          queda,
          color,
          ancho,
        );
        continue;
      }
      final s = escala(n.compas);
      // Entra de a poco.
      final luz = ((s - arriba) / 0.06).clamp(0.0, 1.0);
      _ficha(
        lienzo,
        caja,
        n.reto,
        Offset(lado(centro(n.reto), s), alto(s)),
        s,
        luz,
        color,
        ancho,
      );
    }
    lienzo.restore();
  }

  void _ficha(
    Canvas lienzo,
    Size caja,
    Reto reto,
    Offset lugar,
    double s,
    double luz,
    Color color,
    double ancho,
  ) {
    final esRecurso = reto is Recurso;
    final texto = letra(reto.texto, Colores.tintaSobre(color));
    final double w = esRecurso ? ancho * 5 : max(70, texto.width + 26), h = 50;
    // Lo que no cabe en su barra se achica.
    final k = min(1.0, (w - 20) / texto.width);
    // Las largas de las orillas no se salen de la pantalla.
    final double x = lugar.dx.clamp(
      min(w * s / 2 + 4, caja.width / 2),
      max(caja.width - w * s / 2 - 4, caja.width / 2),
    );
    final ficha = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Radius.circular(esRecurso ? 8 : h / 2),
    );
    lienzo
      ..save()
      ..translate(x, lugar.dy)
      ..scale(s)
      ..saveLayer(
        ficha.outerRect.inflate(8),
        Paint()..color = Colors.white.withValues(alpha: luz),
      )
      ..drawRRect(
        ficha.shift(const Offset(0, 5)),
        Paint()..color = Color.lerp(color, Colors.black, 0.55)!,
      )
      ..drawRRect(
        ficha,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.35)!, color],
          ).createShader(ficha.outerRect),
      )
      ..scale(k);
    texto.paint(lienzo, Offset(-texto.width / 2, -texto.height / 2));
    lienzo
      ..restore()
      ..restore();
  }

  /// Una nota en la línea, mientras se sabe si calzó.
  void _esperar(
    Canvas lienzo,
    Reto reto,
    Offset lugar,
    double queda,
    Color color,
    double ancho,
  ) {
    if (reto is Recurso) {
      final w = ancho * 5 * queda;
      lienzo.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: lugar, width: w, height: 12),
          const Radius.circular(6),
        ),
        Paint()..color = color,
      );
      return;
    }
    final aro = Rect.fromCircle(center: lugar, radius: 21);
    lienzo
      ..drawCircle(lugar, 13, Paint()..color = color)
      ..drawArc(
        aro,
        -pi / 2,
        2 * pi * queda,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5,
      );
  }

  /// Un acierto: aro, chispas y lo que se dijo, con sus puntos.
  void _estallar(
    Canvas lienzo,
    Size caja,
    Nota n,
    Offset lugar,
    double t,
    Color color,
    double Function(double, double) lado,
  ) {
    final sale = Curves.easeOutCubic.transform(t), queda = 1 - t;
    final tinta = color.withValues(alpha: queda);
    if (n.reto is Recurso) {
      // Un recurso enciende la línea entera.
      lienzo.drawRect(
        Rect.fromLTRB(
          lado(0, 1),
          lugar.dy - 70 * sale,
          lado(5, 1),
          lugar.dy + 8,
        ),
        Paint()..color = color.withValues(alpha: 0.35 * queda),
      );
    }
    lienzo
      ..drawCircle(
        lugar,
        13 + 50 * sale,
        Paint()
          ..color = tinta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * queda,
      )
      ..drawCircle(lugar, 13, Paint()..color = color);
    final chispas = n.aTiempo ? 12 : 6;
    for (var i = 0; i < chispas; i++) {
      final a = 2 * pi * (i + 0.5) / chispas;
      final lejos = (i.isEven ? 78 : 56) * sale;
      lienzo.drawCircle(
        lugar + Offset(cos(a) * lejos, sin(a) * lejos * 0.7),
        4.5 * queda,
        Paint()..color = tinta,
      );
    }
    final texto = letra('${n.calce!.dicho}  +${n.puntos}', color);
    final k = min(1.0, (caja.width - 16) / texto.width);
    final double x = (lugar.dx - texto.width * k / 2).clamp(
      8.0,
      max(8.0, caja.width - texto.width * k - 8),
    );
    lienzo
      ..save()
      ..translate(x, lugar.dy - 62 - 34 * sale)
      ..scale(k);
    // Con sombra, para que se lea sobre las fichas que vienen.
    final fondo = Rect.fromLTWH(-8, -2, texto.width + 16, texto.height + 4);
    lienzo.drawRRect(
      RRect.fromRectAndRadius(fondo, const Radius.circular(6)),
      Paint()..color = c.fondo.withValues(alpha: 0.8 * min(1, queda * 3)),
    );
    if (queda > 0.1) texto.paint(lienzo, Offset.zero);
    lienzo.restore();
  }

  void _apagar(Canvas lienzo, Offset lugar, double t, double radio) =>
      lienzo.drawOval(
        Rect.fromCenter(
          center: lugar + Offset(0, 40 * t),
          width: radio * 2 * (1 - t),
          height: 26 * (1 - t),
        ),
        Paint()..color = c.apagada.withValues(alpha: 0.7 * (1 - t)),
      );

  @override
  bool shouldRepaint(_Pintor anterior) => true;
}
