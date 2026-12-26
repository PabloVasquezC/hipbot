import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/cerebro.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/voz.dart';
import 'aprende.dart';
import 'batalla.dart';
import 'leccion.dart';
import 'mi_perfil.dart';

/// Los módulos de la app y la barra para moverse entre ellos.
class Inicio extends StatefulWidget {
  const Inicio({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  var _modulo = 0;

  void _ir(int modulo) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _modulo = modulo);
  }

  void _abrirLeccion(Leccion leccion) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaLeccion(
          leccion: leccion,
          cerebro: widget.cerebro,
          perfil: widget.perfil,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          ),
          Aprende(perfil: widget.perfil, onAbrir: _abrirLeccion),
          MiPerfil(
            perfil: widget.perfil,
            onAprender: () => _ir(1),
            onBatalla: () => _ir(0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 68,
        selectedIndex: _modulo,
        onDestinationSelected: _ir,
        backgroundColor: c.tarjeta,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.tinta,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Rubik',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: c.tinta,
          ),
        ),
        destinations: [
          for (final (icono, nombre) in const [
            (Icons.mic, 'Batalla'),
            (Icons.menu_book, 'Aprende'),
            (Icons.person, 'Mi perfil'),
          ])
            NavigationDestination(
              icon: Icon(icono, color: c.tinta),
              selectedIcon: Icon(icono, color: c.fondo),
              label: nombre,
            ),
        ],
      ),
    );
  }
}
