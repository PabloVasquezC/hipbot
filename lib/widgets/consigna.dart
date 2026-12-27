import 'package:material_ui/material_ui.dart';

import '../cerebro/temas.dart';
import '../tema.dart';

/// El dibujo de cada objeto, por su nombre.
const iconosDeObjetos = {
  'paraguas': Icons.umbrella,
  'llave': Icons.key,
  'reloj': Icons.watch,
  'silla': Icons.chair,
  'teléfono': Icons.phone_iphone,
  'cámara': Icons.photo_camera,
  'libro': Icons.menu_book,
  'tijera': Icons.content_cut,
  'martillo': Icons.hardware,
  'linterna': Icons.flashlight_on,
  'mochila': Icons.backpack,
  'maleta': Icons.luggage,
  'bicicleta': Icons.pedal_bike,
  'pelota': Icons.sports_soccer,
  'lápiz': Icons.edit,
  'pizza': Icons.local_pizza,
  'lámpara': Icons.light,
  'dado': Icons.casino,
  'regalo': Icons.card_giftcard,
  'helado': Icons.icecream,
  'diamante': Icons.diamond,
  'candado': Icons.lock,
  'brújula': Icons.explore,
  'billetera': Icons.wallet,
};

/// Antes de batallar: lo que tocó, con un botón para sortear de nuevo.
class TarjetaDeConsigna extends StatelessWidget {
  const TarjetaDeConsigna(this.consigna, {super.key, required this.alCambiar});

  final Consigna consigna;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final concepto = consigna.modo == Modo.concepto;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: c.tarjeta,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.borde),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                if (concepto)
                  Text(
                    consigna.motivos.single.nombre,
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontWeight: FontWeight.w600,
                      fontSize: 30,
                      height: 1.15,
                      color: c.tinta,
                    ),
                  )
                else
                  _Objetos(consigna.motivos),
                Text(
                  concepto
                      ? 'Los dos rapean sobre esto toda la batalla.'
                      : 'Los dos los meten en sus versos. Cambian en cada '
                            'turno.',
                  style: TextStyle(fontSize: 15, color: c.tinta),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: alCambiar,
            color: c.tinta,
            tooltip: concepto ? 'Otro concepto' : 'Otros objetos',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.casino_outlined),
          ),
        ],
      ),
    );
  }
}

/// Durante la batalla: lo que hay que nombrar, siempre a la vista. Cada objeto
/// se marca cuando aparece en lo [dicho].
class TiraDeConsigna extends StatelessWidget {
  const TiraDeConsigna(this.consigna, {super.key, required this.dicho});

  final Consigna consigna;
  final String dicho;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: consigna.modo == Modo.concepto
          ? Text.rich(
              TextSpan(
                text: 'Concepto: ',
                style: TextStyle(fontSize: 16, color: c.tinta),
                children: [
                  TextSpan(
                    text: consigna.motivos.single.nombre,
                    style: const TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontWeight: FontWeight.w600,
                      fontSize: 24,
                    ),
                  ),
                ],
              ),
            )
          : _Objetos(consigna.motivos, dicho: dicho),
    );
  }
}

class _Objetos extends StatelessWidget {
  const _Objetos(this.objetos, {this.dicho = ''});

  final List<Motivo> objetos;
  final String dicho;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [for (final o in objetos) _Objeto(o, usado: nombra(dicho, o))],
  );
}

class _Objeto extends StatelessWidget {
  const _Objeto(this.objeto, {required this.usado});

  final Motivo objeto;
  final bool usado;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final tinta = usado ? c.sobreAcento : c.tinta;
    return Semantics(
      label: usado ? '${objeto.nombre}, ya lo usaste' : objeto.nombre,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: usado ? c.acento : c.fondo,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: usado ? c.acento : c.borde),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Icon(
              usado ? Icons.check : iconosDeObjetos[objeto.nombre],
              size: 22,
              color: tinta,
            ),
            Text(
              objeto.nombre,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: tinta,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
