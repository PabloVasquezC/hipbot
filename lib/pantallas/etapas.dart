import 'package:material_ui/material_ui.dart';

import '../etapas/etapas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/escenario.dart';
import '../widgets/estrellas.dart';
import '../widgets/pagina.dart';

/// El camino de etapas: las superadas, la que toca y las que faltan por abrir.
class ListaEtapas extends StatelessWidget {
  const ListaEtapas({super.key, required this.perfil, required this.onAbrir});

  final Perfil perfil;

  /// Recibe el lugar de la etapa en [etapas].
  final ValueChanged<int> onAbrir;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final c = Colores.de(context);
      final superadas = etapas.where((e) => perfil.estrellas(e.id) > 0).length;
      final estrellas = etapas.fold(0, (n, e) => n + perfil.estrellas(e.id));
      final texto = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
      return Pagina(
        figura: const Objeto('etapas'),
        cabeza: [
          Text('Etapas', style: titular(c.tinta, 52)),
          const SizedBox(height: 8),
          Text(
            'Responde mis líneas cumpliendo la regla de cada etapa. Al '
            'superarla se abre la siguiente.',
            style: texto,
          ),
          const SizedBox(height: 16),
          Text(rangoPor(superadas), style: titular(c.tinta, 22)),
          const SizedBox(height: 8),
          Barra(valor: superadas, total: etapas.length),
          const SizedBox(height: 8),
          Text(
            '$superadas de ${etapas.length} etapas superadas, $estrellas de '
            '${etapas.length * 3} estrellas',
            style: TextStyle(fontSize: 14, color: c.apagada),
          ),
        ],
        hijos: [
          for (final (i, e) in etapas.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Fila(
                numero: i + 1,
                etapa: e,
                estrellas: perfil.estrellas(e.id),
                onTap: perfil.abierta(i) ? () => onAbrir(i) : null,
              ),
            ),
        ],
      );
    },
  );
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.numero,
    required this.etapa,
    required this.estrellas,
    required this.onTap,
  });

  final int numero;
  final Etapa etapa;
  final int estrellas;

  /// Null si todavía está cerrada.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final cerrada = onTap == null;
    // La que toca jugar resalta con el acento.
    final toca = !cerrada && estrellas == 0;
    final tinta = toca
        ? c.sobreAcento
        : cerrada
        ? c.apagada
        : c.tinta;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: !cerrada,
        child: Material(
          color: cerrada
              ? Colors.transparent
              : toca
              ? c.acento
              : c.tarjeta,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: toca ? c.acento : c.borde),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text('$numero', style: titular(tinta, 28)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          etapa.nombre,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: tinta,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          etapa.resumen,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            color: tinta,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (cerrada)
                    Icon(
                      Icons.lock_outline,
                      color: tinta,
                      semanticLabel: 'Cerrada',
                    )
                  else if (toca)
                    Icon(Icons.play_arrow, color: tinta, semanticLabel: 'Jugar')
                  else
                    Estrellas(estrellas, tamano: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
