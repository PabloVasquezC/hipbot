import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../entrena/calza.dart';
import '../entrena/marcas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';

/// Los entrenamientos. Para sumar otro basta con agregar su [_Ficha].
class Entrena extends StatelessWidget {
  const Entrena({
    super.key,
    required this.perfil,
    required this.onCalza,
    required this.onMinuto,
  });

  final Perfil perfil;
  final VoidCallback onCalza;
  final VoidCallback onMinuto;

  int _mejor(Iterable<String> marcas) =>
      marcas.map(perfil.marca).reduce((a, b) => a > b ? a : b);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final c = Colores.de(context);
      return Pagina(
        figura: const Objeto('entrena'),
        cabeza: [
          Text('Entrena', style: titular(c.tinta, 52)),
          const SizedBox(height: 8),
          Text(
            'Practica sin rival, sobre la pista que quieras, y mira cuánto '
            'mejoras.',
            style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
          ),
        ],
        hijos: [
          _Ficha(
            dibujo: const _Carriles(),
            nombre: 'Calza la rima',
            texto:
                'Los retos bajan con la pista: terminaciones, antítesis, '
                'esdrújulas… Cúmplelos justo cuando lleguen a la línea.',
            record: _mejor([
              for (final n in Nivel.values)
                for (final p in Practica.values) marcaDeCalza(n, p),
            ]),
            onTap: onCalza,
          ),
          const SizedBox(height: 12),
          _Ficha(
            dibujo: const _Ondas(),
            nombre: 'Minuto libre',
            texto:
                'Rapea solo hasta que se acabe el tiempo. Después ves tu letra '
                'pintada, qué rimó y tu puntaje.',
            record: _mejor(duraciones.keys.map(marcaDeMinuto)),
            onTap: onMinuto,
          ),
        ],
      );
    },
  );
}

class _Ficha extends StatelessWidget {
  const _Ficha({
    required this.dibujo,
    required this.nombre,
    required this.texto,
    required this.record,
    required this.onTap,
  });

  final CustomPainter dibujo;
  final String nombre;
  final String texto;

  /// Cero si todavía no lo ha hecho.
  final int record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Tarjeta(
          relleno: EdgeInsets.zero,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 92, child: CustomPaint(painter: dibujo)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(nombre, style: titular(c.tinta, 28)),
                      Text(
                        texto,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          color: c.tinta,
                        ),
                      ),
                      if (record > 0)
                        Text(
                          'Tu récord: $record puntos',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: c.acento,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Terminaciones que llegan por sus carriles, de lado.
class _Carriles extends CustomPainter {
  const _Carriles();

  static const _notas = [
    (Timbre.a, 0.30),
    (Timbre.e, 0.62),
    (Timbre.i, 0.14),
    (Timbre.o, 0.80),
    (Timbre.u, 0.46),
  ];

  @override
  void paint(Canvas lienzo, Size caja) {
    final alto = caja.height / 6;
    for (final (i, (timbre, lugar)) in _notas.indexed) {
      final color = Colores.timbres[timbre]!, y = alto * (i + 1);
      lienzo
        ..drawLine(
          Offset(0, y),
          Offset(caja.width, y),
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..strokeWidth = 1.5,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(caja.width * lugar, y),
              width: 46,
              height: 12,
            ),
            const Radius.circular(6),
          ),
          Paint()..color = color,
        );
    }
    lienzo.drawLine(
      Offset(caja.width * 0.14, 4),
      Offset(caja.width * 0.14, caja.height),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_Carriles anterior) => false;
}

/// La voz como una fila de barras.
class _Ondas extends CustomPainter {
  const _Ondas();

  static const _alturas = [
    3, 5, 8, 6, 9, 4, 7, 10, 6, 3, 5, 9, 7, 4, 8, 10, 5, 7, 3, 6, 9, 5, 8, 4, //
  ];

  @override
  void paint(Canvas lienzo, Size caja) {
    final colores = [
      for (final t in Timbre.values.take(5)) Colores.timbres[t]!,
    ];
    final paso = (caja.width - 32) / _alturas.length;
    for (final (i, alto) in _alturas.indexed) {
      lienzo.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(16 + paso * (i + 0.5), caja.height / 2 + 6),
            width: paso * 0.5,
            height: alto / 10 * (caja.height - 24),
          ),
          const Radius.circular(3),
        ),
        // Cada cuatro golpes cae una rima.
        Paint()..color = i % 4 == 3 ? colores[i ~/ 8] : const Color(0xFF4A4548),
      );
    }
  }

  @override
  bool shouldRepaint(_Ondas anterior) => false;
}
