import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../etapas/etapas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/pagina.dart';
import '../widgets/rapero.dart';
import 'inicio.dart';

/// Lo primero que se ve: desde aquí se entra a la batalla y a todo lo demás.
class Menu extends StatelessWidget {
  const Menu({
    super.key,
    required this.perfil,
    required this.scratch,
    required this.pendiente,
    required this.alElegir,
  });

  final Perfil perfil;

  /// Si en este dispositivo se puede scratchear.
  final bool scratch;

  /// En qué iba la batalla que quedó a medias, o null.
  final String? pendiente;
  final ValueChanged<Modulo> alElegir;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final c = Colores.de(context);
      final nombre = perfil.nombre;
      final superadas = etapas.where((e) => perfil.estrellas(e.id) > 0).length;
      final hechas = lecciones.where((l) => perfil.aprendio(l.id)).length;
      return Pagina(
        figura: Rapero(rival: perfil.rival, hablando: false),
        cabeza: [
          const SizedBox(height: 130),
          Semantics(
            header: true,
            child: Text('Hipbot', style: titular(c.tinta, 52)),
          ),
          Text(
            nombre.isEmpty ? '¿Qué hacemos hoy?' : '$nombre, ¿qué hacemos hoy?',
            style: TextStyle(fontSize: 18, color: c.tinta),
          ),
        ],
        hijos: [
          _Entrada(
            imagen: 'cara_${perfil.rival.name}',
            nombre: pendiente == null ? 'Batalla' : 'Seguir la batalla',
            texto:
                pendiente ??
                'Rapea contra un rival. Eliges el formato, el concepto y el '
                    'escenario.',
            destacada: true,
            onTap: () => alElegir(Modulo.batalla),
          ),
          _Entrada(
            imagen: 'cara_dj',
            nombre: 'Ser el DJ',
            texto: scratch
                ? 'Toma la tornamesa: cambia la velocidad y scratchea.'
                : 'Toma la tornamesa y cambia la velocidad de la pista.',
            onTap: () => alElegir(Modulo.cabina),
          ),
          for (final (imagen, titulo, texto, modulo) in [
            (
              'etapas',
              'Etapas',
              '$superadas de ${etapas.length} superadas',
              Modulo.etapas,
            ),
            (
              'entrena',
              'Entrena',
              'Practica sin rival, a tu ritmo',
              Modulo.entrena,
            ),
            (
              'aprende',
              'Aprende',
              '$hechas de ${lecciones.length} lecciones aprobadas',
              Modulo.aprende,
            ),
            (
              'perfil',
              'Mi perfil',
              'Tu progreso y tus rimas guardadas',
              Modulo.perfil,
            ),
          ])
            _Entrada(
              imagen: imagen,
              nombre: titulo,
              texto: texto,
              onTap: () => alElegir(modulo),
            ),
        ],
      );
    },
  );
}

class _Entrada extends StatelessWidget {
  const _Entrada({
    required this.imagen,
    required this.nombre,
    required this.texto,
    required this.onTap,
    this.destacada = false,
  });

  /// El nombre de su imagen en assets/escena.
  final String imagen;
  final String nombre;
  final String texto;
  final VoidCallback onTap;

  /// La principal: más grande y del color del acento.
  final bool destacada;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final tinta = destacada ? c.sobreAcento : c.tinta;
    final lado = destacada ? 84.0 : 60.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Material(
            color: destacada ? c.acento : c.tarjeta,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(color: destacada ? c.acento : c.borde),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.all(destacada ? 14 : 10),
                child: Row(
                  spacing: 14,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.asset(
                        'assets/escena/$imagen.webp',
                        width: lado,
                        height: lado,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            nombre,
                            style: titular(tinta, destacada ? 34 : 23),
                          ),
                          Text(
                            texto,
                            style: TextStyle(
                              fontSize: destacada ? 16 : 15,
                              height: 1.3,
                              color: tinta,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: tinta),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
