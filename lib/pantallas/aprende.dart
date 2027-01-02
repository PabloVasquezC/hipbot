import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/pares.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';

/// Lista de lecciones, agrupadas por lo que trabajan.
class Aprende extends StatelessWidget {
  const Aprende({
    super.key,
    required this.perfil,
    required this.onAbrir,
    required this.onColorear,
    this.onCancion,
  });

  final Perfil perfil;
  final ValueChanged<Leccion> onAbrir;
  final VoidCallback onColorear;

  /// Null donde no se puede transcribir.
  final VoidCallback? onCancion;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return ListenableBuilder(
      listenable: perfil,
      builder: (context, _) {
        final hechas = lecciones.where((l) => perfil.aprendio(l.id)).length;
        return Pagina(
          figura: const Objeto('aprende'),
          cabeza: [
            Text('Aprende', style: titular(c.tinta, 52)),
            const SizedBox(height: 8),
            Text(
              'Recursos literarios y estructuras poéticas, con ejemplos y '
              'espacio para practicar.',
              style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
            ),
            const SizedBox(height: 16),
            Barra(valor: hechas, total: lecciones.length),
            const SizedBox(height: 8),
            Text(
              '$hechas de ${lecciones.length} lecciones aprobadas',
              style: TextStyle(fontSize: 14, color: c.apagada),
            ),
          ],
          hijos: [
            Tarjeta(
              relleno: EdgeInsets.zero,
              child: ListTile(
                onTap: onColorear,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                title: Text.rich(
                  TextSpan(
                    style: titular(c.tinta, 24),
                    children: [
                      const TextSpan(text: 'C'),
                      for (final (letra, timbre) in const [
                        ('o', Timbre.o),
                        ('l', null),
                        ('o', Timbre.o),
                        ('r', null),
                        ('e', Timbre.e),
                        ('a', Timbre.a),
                      ])
                        TextSpan(
                          text: letra,
                          style: TextStyle(color: Colores.timbres[timbre]),
                        ),
                      const TextSpan(text: ' tus rimas'),
                    ],
                  ),
                  semanticsLabel: 'Colorea tus rimas',
                ),
                subtitle: Text(
                  'Pega una letra y mira qué rima con qué',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    height: 1.3,
                    color: c.tinta,
                  ),
                ),
                trailing: Icon(Icons.chevron_right, color: c.tinta),
              ),
            ),
            if (onCancion case final abrir?) ...[
              const SizedBox(height: 12),
              Tarjeta(
                relleno: EdgeInsets.zero,
                child: ListTile(
                  onTap: abrir,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  title: Text(
                    'Analiza una canción',
                    style: titular(c.tinta, 24),
                  ),
                  subtitle: Text(
                    'Ponla a sonar y mira su letra pintada, con puntaje',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 15,
                      height: 1.3,
                      color: c.tinta,
                    ),
                  ),
                  trailing: Icon(Icons.chevron_right, color: c.tinta),
                ),
              ),
            ],
            for (final grupo in Grupo.values) ...[
              Subtitulo(grupo.titulo),
              Tarjeta(
                relleno: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final l in lecciones.where((l) => l.grupo == grupo))
                      _Fila(
                        l,
                        hecha: perfil.aprendio(l.id),
                        onTap: () => onAbrir(l),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.leccion, {required this.hecha, required this.onTap});

  final Leccion leccion;
  final bool hecha;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        leccion.titulo,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: c.tinta,
        ),
      ),
      subtitle: Text(
        leccion.resumen,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 15,
          height: 1.3,
          color: c.apagada,
        ),
      ),
      trailing: Icon(
        hecha ? Icons.check : Icons.chevron_right,
        color: hecha ? c.acento : c.tinta,
        semanticLabel: hecha ? 'Aprobada' : null,
      ),
    );
  }
}
