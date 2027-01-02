import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/cerebro.dart';
import '../comunidad/comunidad.dart';
import '../duelo/enlace.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/voz.dart';
import 'aprende.dart';
import 'batalla.dart';
import 'calza.dart';
import 'colorear.dart';
import 'comunidad.dart';
import 'duelo.dart';
import 'entrena.dart';
import 'etapas.dart';
import 'leccion.dart';
import 'mi_perfil.dart';
import 'minuto.dart';
import 'partida.dart';

/// Los módulos de la app y la barra para moverse entre ellos.
class Inicio extends StatefulWidget {
  const Inicio({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
    this.comunidad,
    this.abrirSala,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;
  final Comunidad? comunidad;

  /// Conecta a dos personas para un duelo, o null si no hay cómo.
  final AbrirEnlace? abrirSala;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  var _modulo = 0;

  void _ir(int modulo) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _modulo = modulo);
  }

  @override
  void initState() {
    super.initState();
    // Quien llega por una invitación entra directo a su sala.
    final sala = Uri.base.queryParameters['sala'];
    if (sala == null || widget.abrirSala == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _batallar(sala));
  }

  /// Abre el duelo entre dos personas.
  void _batallar([String codigo = '']) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaDuelo(
          cerebro: widget.cerebro,
          perfil: widget.perfil,
          abrir: widget.abrirSala!,
          codigo: codigo,
        ),
      ),
    );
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
      0 => Color(widget.perfil.rival.escenario),
      1 => Colores.etapas,
      2 => Colores.entrena,
      3 => Colores.aprende,
      _ => Colores.perfil,
    }, child: Builder(builder: _modulos)),
  );

  Widget _modulos(BuildContext context) {
    final c = Colores.de(context);
    return Scaffold(
      // Los módulos siguen vivos al cambiar: la batalla no se pierde.
      body: IndexedStack(
        index: _modulo,
        children: [
          Batalla(
            cerebro: widget.cerebro,
            perfil: widget.perfil,
            voz: widget.voz,
            activa: _modulo == 0,
            alBatallarConAlguien: widget.abrirSala == null ? null : _batallar,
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
            onAprender: () => _ir(3),
            onBatalla: () => _ir(0),
            comunidad: widget.comunidad,
            onComunidad: _abrirComunidad,
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.borde)),
        ),
        child: NavigationBar(
          height: 68,
          selectedIndex: _modulo,
          onDestinationSelected: _ir,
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
              (Icons.mic_none, 'Batalla'),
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
    );
  }
}
