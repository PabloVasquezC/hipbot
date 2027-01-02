import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/cerebro.dart';
import '../comunidad/comunidad.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/voz.dart';
import 'aprende.dart';
import 'batalla.dart';
import 'cabina.dart';
import 'calza.dart';
import 'colorear.dart';
import 'comunidad.dart';
import 'entrena.dart';
import 'etapas.dart';
import 'leccion.dart';
import 'menu.dart';
import 'mi_perfil.dart';
import 'minuto.dart';
import 'partida.dart';

/// Los módulos de la app. Los primeros están en la barra; a la batalla y a la
/// cabina del DJ, que ocupan toda la pantalla, se entra por el menú.
enum Modulo { menu, etapas, entrena, aprende, perfil, batalla, cabina }

/// Parte en el menú y muestra el módulo que se elija.
class Inicio extends StatefulWidget {
  const Inicio({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
    this.comunidad,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;
  final Comunidad? comunidad;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  var _modulo = Modulo.menu;

  /// En qué iba la batalla que quedó a medias.
  String? _pendiente;

  void _ir(Modulo modulo) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _modulo = modulo);
  }

  void _abrirLeccion(Leccion leccion, {String? volver}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConAcento(
          Colores.aprende,
          child: PantallaLeccion(
            leccion: leccion,
            cerebro: widget.cerebro,
            perfil: widget.perfil,
            volver: volver ?? 'Volver a las lecciones',
          ),
        ),
      ),
    );
  }

  void _abrirColorear() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConAcento(
          Colores.aprende,
          child: Colorear(tildar: widget.cerebro.tildar, perfil: widget.perfil),
        ),
      ),
    );
  }

  void _abrirComunidad(Comunidad comunidad) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConAcento(
          Colores.perfil,
          child: PantallaComunidad(
            comunidad: comunidad,
            perfil: widget.perfil,
            tildar: widget.cerebro.tildar,
          ),
        ),
      ),
    );
  }

  void _entrenar(Widget pantalla) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConAcento(Colores.entrena, child: pantalla),
      ),
    );
  }

  void _abrirEtapa(int lugar, {bool reemplazar = false}) {
    final ruta = MaterialPageRoute<void>(
      builder: (_) => ConAcento(
        Colores.etapas,
        child: Partida(
          lugar: lugar,
          cerebro: widget.cerebro,
          perfil: widget.perfil,
          voz: widget.voz,
          onLeccion: (id) => _abrirLeccion(
            lecciones.firstWhere((l) => l.id == id),
            volver: 'Volver a la etapa',
          ),
          onSiguiente: () => _abrirEtapa(lugar + 1, reemplazar: true),
        ),
      ),
    );
    final navegador = Navigator.of(context);
    unawaited(
      reemplazar ? navegador.pushReplacement(ruta) : navegador.push(ruta),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.perfil,
    builder: (_, _) => ConAcento(switch (_modulo) {
      Modulo.menu || Modulo.batalla => Color(widget.perfil.rival.escenario),
      Modulo.etapas => Colores.etapas,
      Modulo.entrena => Colores.entrena,
      Modulo.aprende => Colores.aprende,
      Modulo.perfil => Colores.perfil,
      Modulo.cabina => Colores.cabina,
    }, child: Builder(builder: _modulos)),
  );

  Widget _modulos(BuildContext context) {
    final c = Colores.de(context);
    final enBarra = _modulo.index < Modulo.batalla.index;
    return PopScope(
      // Volver lleva al menú, y desde ahí sale de la app. La batalla y la cabina
      // tienen su propio camino de vuelta.
      canPop: _modulo == Modulo.menu || !enBarra,
      onPopInvokedWithResult: (salio, _) {
        if (!salio && enBarra) _ir(Modulo.menu);
      },
      child: Scaffold(
        // Los módulos siguen vivos al cambiar: la batalla no se pierde.
        body: IndexedStack(
          index: _modulo.index,
          // En el orden de [Modulo].
          children: [
            Menu(
              perfil: widget.perfil,
              scratch: widget.voz.puedeScratchear,
              pendiente: _pendiente,
              alElegir: _ir,
            ),
            ListaEtapas(perfil: widget.perfil, onAbrir: _abrirEtapa),
            Entrena(
              perfil: widget.perfil,
              onCalza: () => _entrenar(
                Calza(
                  cerebro: widget.cerebro,
                  perfil: widget.perfil,
                  voz: widget.voz,
                ),
              ),
              onMinuto: () => _entrenar(
                Minuto(
                  cerebro: widget.cerebro,
                  perfil: widget.perfil,
                  voz: widget.voz,
                ),
              ),
            ),
            Aprende(
              perfil: widget.perfil,
              onAbrir: _abrirLeccion,
              onColorear: _abrirColorear,
            ),
            MiPerfil(
              perfil: widget.perfil,
              tildar: widget.cerebro.tildar,
              onAprender: () => _ir(Modulo.aprende),
              onBatalla: () => _ir(Modulo.batalla),
              comunidad: widget.comunidad,
              onComunidad: _abrirComunidad,
            ),
            Batalla(
              cerebro: widget.cerebro,
              perfil: widget.perfil,
              voz: widget.voz,
              activa: _modulo == Modulo.batalla,
              alSalir: (pendiente) {
                _pendiente = pendiente;
                _ir(Modulo.menu);
              },
            ),
            Cabina(
              perfil: widget.perfil,
              voz: widget.voz,
              activa: _modulo == Modulo.cabina,
              alSalir: () => _ir(Modulo.menu),
            ),
          ],
        ),
        bottomNavigationBar: !enBarra
            ? null
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.borde)),
                ),
                child: NavigationBar(
                  height: 68,
                  selectedIndex: _modulo.index,
                  onDestinationSelected: (i) => _ir(Modulo.values[i]),
                  backgroundColor: c.fondo,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: Colors.transparent,
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (estados) => TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: estados.contains(WidgetState.selected)
                          ? c.tinta
                          : c.apagada,
                    ),
                  ),
                  destinations: [
                    for (final (icono, nombre) in const [
                      (Icons.home_outlined, 'Inicio'),
                      (Icons.emoji_events_outlined, 'Etapas'),
                      (Icons.timer_outlined, 'Entrena'),
                      (Icons.menu_book_outlined, 'Aprende'),
                      (Icons.person_outline, 'Mi perfil'),
                    ])
                      NavigationDestination(
                        icon: Icon(icono, color: c.apagada),
                        selectedIcon: Icon(icono, color: c.tinta),
                        label: nombre,
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
