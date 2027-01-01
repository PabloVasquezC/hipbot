import 'package:material_ui/material_ui.dart';

import '../cerebro/jurado.dart';
import '../evento/evento.dart';
import '../tema.dart';
import 'pagina.dart';

/// La cara de alguien del evento, por el nombre de su imagen.
class Cara extends StatelessWidget {
  const Cara(this.quien, {super.key, this.lado = 64});

  final String quien;
  final double lado;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: Image.asset(
      'assets/escena/cara_$quien.webp',
      width: lado,
      height: lado,
      excludeFromSemantics: true,
    ),
  );
}

/// Lo que dice el host.
class DiceElHost extends StatelessWidget {
  const DiceElHost(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const Cara('host', lado: 72),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(host, style: titular(c.tinta, 20)),
                Text(
                  texto,
                  style: TextStyle(fontSize: 16, height: 1.35, color: c.tinta),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// El fallo: lo anuncia el host y cada juez dice por quién votó y por qué.
class VistaDelFallo extends StatelessWidget {
  const VistaDelFallo(
    this.veredicto, {
    super.key,
    required this.anuncio,
    required this.rival,
  });

  final Resultado veredicto;
  final String anuncio;
  final String rival;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Divider(height: 1, color: c.borde),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(switch (veredicto.ganador) {
              Voto.usuario => 'Ganaste',
              Voto.rival => 'Gana $rival',
              Voto.replica => 'Réplica',
            }, style: titular(c.tinta, 40)),
          ),
          DiceElHost(anuncio),
          for (final f in veredicto.fallos)
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Cara(f.juez.name),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          '${f.juez.nombre} ${switch (f.voto) {
                            Voto.usuario => 'vota por ti',
                            Voto.rival => 'vota por $rival',
                            Voto.replica => 'pide réplica',
                          }}',
                          style: titular(c.tinta, 20),
                        ),
                        Text(
                          f.motivo,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.35,
                            color: c.tinta,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Las fotos de los lugares, para elegir dónde se batalla.
class SelectorDeLugares extends StatelessWidget {
  const SelectorDeLugares({
    super.key,
    required this.elegido,
    required this.alElegir,
  });

  final Lugar elegido;
  final ValueChanged<Lugar> alElegir;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        for (final l in Lugar.values)
          Expanded(
            child: Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              checked: l == elegido,
              label: '${l.nombre}: ${l.aspecto}',
              excludeSemantics: true,
              onTap: () => alElegir(l),
              child: InkWell(
                onTap: () => alElegir(l),
                borderRadius: BorderRadius.circular(6),
                child: Column(
                  spacing: 6,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: l == elegido
                              ? Border.all(color: c.acento, width: 2)
                              : null,
                        ),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: c.tarjeta,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Image.asset(
                          l.imagen ?? 'assets/escena/humo.webp',
                          fit: BoxFit.cover,
                          cacheHeight: 240,
                          alignment: const Alignment(0, -0.3),
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    Text(
                      l.nombre,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: l == elegido ? c.tinta : c.apagada,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
