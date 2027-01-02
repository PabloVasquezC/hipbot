import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../evento/evento.dart';
import '../pantalla_encendida/pantalla_encendida.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/voz.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/selector_pistas.dart';
import '../widgets/tornamesa.dart';

/// Ser el DJ: la tornamesa, con su velocidad y el scratch. Para rapear no se
/// necesita, así que solo está aquí.
class Cabina extends StatefulWidget {
  const Cabina({
    super.key,
    required this.perfil,
    required this.voz,
    required this.activa,
    required this.alSalir,
  });

  final Perfil perfil;
  final Voz voz;

  /// Falso mientras se ve otro módulo: ahí la cabina no suena.
  final bool activa;
  final VoidCallback alSalir;

  @override
  State<Cabina> createState() => _CabinaState();
}

class _CabinaState extends State<Cabina> {
  var _suena = false;
  var _ajustando = false;

  /// Por qué no sonó la pista.
  String? _aviso;
  late final _ciclo = AppLifecycleListener(onHide: _parar);

  Pista get _pista => widget.perfil.pista;

  @override
  void initState() {
    super.initState();
    _ciclo;
  }

  @override
  void didUpdateWidget(Cabina anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.activa && !widget.activa) _parar();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    if (_suena) widget.voz.pararPista();
    super.dispose();
  }

  void _parar() {
    if (!_suena) return;
    widget.voz.pararPista();
    setState(() => _suena = false);
  }

  void _salir() {
    _parar();
    // Al rapear no hay perilla: la pista vuelve a su velocidad.
    if (_pista.velocidad != 1) widget.perfil.pista = _pista.aVelocidad(1);
    widget.alSalir();
  }

  Future<void> _poner(Pista pista) async {
    setState(() {
      widget.perfil.pista = pista;
      _aviso = null;
      _suena = true;
    });
    final sono = await widget.voz.sonarPista(pista);
    if (sono || !mounted || !_suena || pista != _pista) return;
    _parar();
    setState(
      () => _aviso = pista.youtube == null
          ? 'No pude poner ${pista.nombre}. Elige otra pista.'
          : 'El video no partió. Toca su play y prueba de nuevo.',
    );
  }

  void _cambiarVelocidad(Pista pista) {
    if (_suena) {
      unawaited(_poner(pista));
    } else {
      setState(() => widget.perfil.pista = pista);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.activa,
    onPopInvokedWithResult: (salio, _) {
      if (!salio && widget.activa) _salir();
    },
    child: PantallaEncendida(
      activa: _suena,
      child: _pantalla(Colores.de(context)),
    ),
  );

  Widget _pantalla(Colores c) {
    final video = widget.activa && !_ajustando
        ? widget.voz.video(_pista)
        : null;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Pagina(
              figura: const Objeto('dj'),
              cabeza: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: _salir,
                    color: c.tinta,
                    tooltip: 'Volver al menú',
                    icon: const Icon(Icons.arrow_back),
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text('Tú eres el DJ', style: titular(c.tinta, 44)),
                ),
                const SizedBox(height: 8),
                Text(
                  'Hoy $dj te presta su cabina. Elige una pista y juega con '
                  'ella.',
                  style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
                ),
              ],
              hijos: [
                if (_aviso case final aviso?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        aviso,
                        style: TextStyle(fontSize: 16, color: c.rima),
                      ),
                    ),
                  ),
                SelectorDePistas(
                  perfil: widget.perfil,
                  voz: widget.voz,
                  conTornamesa: true,
                  suena: _suena,
                  alAlternar: () => _suena ? _parar() : _poner(_pista),
                  alElegir: _poner,
                  alCambiarVelocidad: _cambiarVelocidad,
                  alAjustar: (ajustando) {
                    if (ajustando) _parar();
                    setState(() => _ajustando = ajustando);
                  },
                ),
              ],
            ),
          ),
          if (video != null)
            SafeArea(
              top: false,
              child: Caratula(
                pista: _pista,
                suena: _suena,
                // El vinilo ya está en la tornamesa.
                conVinilo: false,
                video: video,
              ),
            ),
        ],
      ),
    );
  }
}
