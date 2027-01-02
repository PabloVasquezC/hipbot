import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../entrena/sesion.dart';
import '../pantalla_encendida/pantalla_encendida.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/voz.dart';
import '../widgets/opciones.dart';
import '../widgets/pagina.dart';
import '../widgets/selector_pistas.dart';
import '../widgets/tornamesa.dart';

/// En qué va un entrenamiento.
enum Momento { presentacion, rapeando, resultado }

/// Lo que comparten las pantallas de entrenamiento: elegir la pista, rapear o
/// escribir sobre ella y volver.
abstract class PantallaDeEntrenamiento extends StatefulWidget {
  const PantallaDeEntrenamiento({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;
}

abstract class EstadoDeEntrenamiento<T extends PantallaDeEntrenamiento>
    extends State<T>
    with TickerProviderStateMixin {
  var momento = Momento.presentacion;
  Sesion? sesion;

  /// Por qué se cortó.
  String? aviso;

  /// Si se dijo algo que importa más que el juego.
  var crisis = false;

  late var hablando = widget.voz.puedeEscuchar;
  var _probando = false;
  var _ajustando = false;
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    widget.voz.preparar(widget.perfil.rival, widget.perfil.pista);
    _ciclo = AppLifecycleListener(
      onHide: () {
        _callarPrueba();
        if (momento == Momento.rapeando) {
          cortar('Paré porque saliste de la app.');
        }
      },
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    sesion?.soltar();
    if (_probando) widget.voz.pararPista();
    super.dispose();
  }

  String get titulo;

  /// Cuántos compases dura y qué hacer en cada cuadro, al oír algo y al final.
  Sesion crearSesion();
  void alTerminar();
  List<Widget> presentar(Colores c);
  Widget jugar(Colores c);
  List<Widget> resultado(Colores c);

  void empezar() {
    FocusManager.instance.primaryFocus?.unfocus();
    sesion?.soltar();
    _probando = false;
    setState(() {
      aviso = null;
      crisis = false;
      momento = Momento.rapeando;
      sesion = crearSesion();
    });
    unawaited(sesion!.empezar(widget.perfil.rival));
  }

  void cortar([String? motivo]) {
    sesion?.soltar();
    sesion = null;
    setState(() {
      aviso = motivo;
      momento = Momento.presentacion;
    });
  }

  void mostrarResultado() => setState(() {
    crisis = widget.cerebro.hayCrisis(sesion!.texto);
    momento = Momento.resultado;
  });

  void _callarPrueba() {
    if (!_probando) return;
    widget.voz.pararPista();
    setState(() => _probando = false);
  }

  void _alternarPrueba() {
    if (_probando) return _callarPrueba();
    unawaited(widget.voz.sonarPista(widget.perfil.pista));
    setState(() => _probando = true);
  }

  TextStyle cuerpo(Colores c) =>
      TextStyle(fontSize: 16, height: 1.45, color: c.tinta);

  /// Con voz o escribiendo, la pista y el botón para empezar.
  List<Widget> preparativos(Colores c) => [
    if (widget.voz.puedeEscuchar)
      Opciones(
        titulo: 'Cómo juegas',
        opciones: const {true: 'Hablando', false: 'Escribiendo'},
        elegida: hablando,
        alElegir: (v) => setState(() => hablando = v),
      )
    else
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          'Este navegador no entiende la voz, así que aquí se juega '
          'escribiendo. Para hablar, abre Hipbot en Chrome o Safari.',
          style: cuerpo(c),
        ),
      ),
    const Rotulo('Pista'),
    SelectorDePistas(
      perfil: widget.perfil,
      voz: widget.voz,
      suena: _probando,
      alAlternar: _alternarPrueba,
      alCambiarVelocidad: (pista) {
        setState(() => widget.perfil.pista = pista);
        if (_probando) unawaited(widget.voz.sonarPista(pista));
      },
      alElegir: (pista) {
        setState(() {
          widget.perfil.pista = pista;
          aviso = null;
          _probando = true;
        });
        widget.voz.preparar(widget.perfil.rival, pista);
        unawaited(widget.voz.sonarPista(pista));
      },
      alAjustar: (ajustando) {
        if (ajustando) _callarPrueba();
        setState(() => _ajustando = ajustando);
      },
    ),
    const SizedBox(height: 12),
    if (aviso case final aviso?)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          liveRegion: true,
          child: Text(aviso, style: cuerpo(c).copyWith(color: c.rima)),
        ),
      ),
    FilledButton(
      onPressed: empezar,
      style: botonLleno(c),
      child: const Text('Empezar'),
    ),
    if (hablando) ...[
      const SizedBox(height: 10),
      Text(
        'Usa audífonos: así el micrófono oye tu voz y no la pista.',
        style: cuerpo(c),
      ),
    ],
  ];

  /// La cuenta, grande, hasta que empieza. Null cuando ya empezó.
  String? cuenta(double? van) => switch (van) {
    null => 'Prepárate…',
    >= 0 => null,
    < -1 => '',
    _ => const ['3', '2', '1', '¡Tiempo!'][((van + 1) * 4).floor()],
  };

  List<Widget> botonesDelFinal(Colores c, String otra) => [
    FilledButton(onPressed: empezar, style: botonLleno(c), child: Text(otra)),
    TextButton(
      onPressed: () => setState(() => momento = Momento.presentacion),
      style: botonTexto(c),
      child: const Text('Cambiar las opciones'),
    ),
    TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: botonTexto(c),
      child: const Text('Ver los entrenamientos'),
    ),
  ];

  /// El video de la pista, que YouTube pide mostrar mientras suena.
  Widget? get _video =>
      _ajustando ? null : widget.voz.video(widget.perfil.pista);

  @override
  Widget build(BuildContext context) => PantallaEncendida(
    activa: momento == Momento.rapeando,
    child: _pantalla(Colores.de(context)),
  );

  Widget _pantalla(Colores c) {
    final rapeando = momento == Momento.rapeando;
    final presentacion = momento == Momento.presentacion;
    return PopScope(
      // Volver en medio de la pista la termina, sin salir de la pantalla.
      canPop: !rapeando,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) cortar();
      },
      child: Scaffold(
        extendBodyBehindAppBar: presentacion,
        appBar: AppBar(
          backgroundColor: fondoDeBarra(c),
          foregroundColor: c.tinta,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: rapeando ? 'Dejar de rapear' : 'Volver a Entrena',
            icon: Icon(rapeando ? Icons.close : Icons.arrow_back),
          ),
          title: presentacion
              ? null
              : Text(
                  titulo,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: c.tinta,
                  ),
                ),
        ),
        // El video va siempre en el mismo lugar: moverlo lo haría partir de nuevo.
        body: Column(
          children: [
            Expanded(
              child: switch (momento) {
                Momento.rapeando => SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: jugar(c),
                    ),
                  ),
                ),
                Momento.presentacion => Pagina(
                  cabeza: [
                    const SizedBox(height: 64),
                    Semantics(
                      header: true,
                      child: Text(titulo, style: titular(c.tinta, 44)),
                    ),
                  ],
                  hijos: presentar(c),
                ),
                Momento.resultado => Pagina(
                  hijos: crisis
                      ? [
                          Tarjeta(child: Text(mensajeCrisis, style: cuerpo(c))),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: botonTexto(c),
                            child: const Text('Ver los entrenamientos'),
                          ),
                        ]
                      : resultado(c),
                ),
              },
            ),
            if (_video case final video?)
              if (momento != Momento.resultado)
                Caratula(
                  pista: widget.perfil.pista,
                  suena: rapeando || _probando,
                  conVinilo: rapeando,
                  video: video,
                  alAgarrar: widget.voz.puedeScratchear
                      ? widget.voz.agarrar
                      : null,
                  alGirar: widget.voz.girar,
                  alSoltar: widget.voz.soltar,
                ),
          ],
        ),
      ),
    );
  }
}
