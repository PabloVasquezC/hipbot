import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../etapas/etapas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/rivales.dart';
import '../voz/voz.dart';
import '../widgets/estrellas.dart';
import '../widgets/pagina.dart';
import '../widgets/rapero.dart';
import '../widgets/verso.dart';

enum _Fase {
  presentacion,
  jugando,

  /// Se muestra el juicio; el reloj espera.
  juicio,
  superada,
  perdida,
  crisis,
}

/// Una etapa en juego.
class Partida extends StatefulWidget {
  const Partida({
    super.key,
    required this.lugar,
    required this.cerebro,
    required this.perfil,
    required this.voz,
    required this.onLeccion,
    required this.onSiguiente,
    this.azar,
  });

  /// El lugar de la etapa en [etapas].
  final int lugar;
  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  /// Abre la lección que prepara para la etapa.
  final ValueChanged<String> onLeccion;
  final VoidCallback onSiguiente;
  final Random? azar;

  @override
  State<Partida> createState() => _PartidaState();
}

class _PartidaState extends State<Partida> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  late final AppLifecycleListener _ciclo;

  var _fase = _Fase.presentacion;
  var _rondas = <Ronda>[];
  var _actual = 0;
  var _fallos = 0;
  final _usadas = <String>{};
  Juicio? _juicio;

  /// Un aviso que no cuesta vidas.
  String? _aviso;

  Timer? _reloj;
  var _quedan = 0;

  var _escuchando = false;

  /// Cambia al dejar de escuchar, para ignorar lo que llegue tarde.
  var _oreja = 0;

  Etapa get _etapa => etapas[widget.lugar];
  Ronda get _ronda => _rondas[_actual];

  @override
  void initState() {
    super.initState();
    // Con la app en segundo plano el tiempo no corre.
    _ciclo = AppLifecycleListener(
      onHide: () {
        _reloj?.cancel();
        _callar();
      },
      onShow: () {
        if (_fase == _Fase.jugando) _andar();
      },
    );
  }

  @override
  void dispose() {
    _oreja++;
    if (_escuchando) widget.voz.callar();
    _reloj?.cancel();
    _ciclo.dispose();
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _empezar() {
    _campo.clear();
    setState(() {
      _rondas = _etapa.sortear(widget.azar ?? Random());
      _actual = _fallos = 0;
      _usadas.clear();
    });
    _abrirRonda();
  }

  void _abrirRonda() {
    setState(() {
      _fase = _Fase.jugando;
      _juicio = _aviso = null;
      _quedan = _etapa.segundos ?? 0;
    });
    _andar();
    _foco.requestFocus();
  }

  void _andar() {
    _reloj?.cancel();
    if (_etapa.segundos == null) return;
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _quedan--);
      if (_quedan <= 0) _seAcaboElTiempo();
    });
  }

  void _seAcaboElTiempo() {
    // Lo que alcanzó a escribir se revisa igual.
    final juicio = juzgar(widget.cerebro, _ronda, _campo.text, usadas: _usadas);
    _aplicar(
      juicio.fallo == Fallo.leve
          ? const Juicio(Fallo.grave, 'Se acabó el tiempo.')
          : juicio,
    );
  }

  void _responder() {
    if (_fase != _Fase.jugando) return;
    _callar();
    final juicio = juzgar(widget.cerebro, _ronda, _campo.text, usadas: _usadas);
    if (juicio.fallo == Fallo.leve) {
      setState(() => _aviso = juicio.mensaje);
      _foco.requestFocus();
      return;
    }
    _aplicar(juicio);
  }

  void _aplicar(Juicio juicio) {
    _reloj?.cancel();
    _callar();
    _foco.unfocus();
    setState(() {
      _juicio = juicio;
      _aviso = null;
      _fase = _Fase.juicio;
      if (juicio.fallo == Fallo.crisis) {
        _fase = _Fase.crisis;
      } else if (juicio.fallo == Fallo.grave) {
        _fallos++;
        if (_fallos >= _etapa.vidas) _fase = _Fase.perdida;
      }
    });
    if (juicio.fallo != Fallo.ninguno) return;
    if (juicio.cierre case final cierre?) {
      _usadas.add(cierre);
      widget.perfil.anotarVerso(primero: false, cierre: cierre);
    }
    // Se guarda al cumplir la última ronda, aunque cierre la app ahí mismo.
    if (_actual == _rondas.length - 1) {
      widget.perfil.superarEtapa(_etapa.id, estrellasPor(_fallos));
    }
  }

  void _seguir() {
    if (_juicio!.fallo == Fallo.ninguno) {
      _campo.clear();
      if (_actual == _rondas.length - 1) {
        setState(() => _fase = _Fase.superada);
        return;
      }
      _actual++;
    }
    _abrirRonda();
  }

  void _callar() {
    if (!_escuchando) return;
    _oreja++;
    widget.voz.callar();
    if (mounted) setState(() => _escuchando = false);
  }

  /// Pasa la voz al campo de texto. Se envía con el botón, para que un error
  /// del reconocimiento no cueste una vida.
  Future<void> _dictar() async {
    if (_escuchando) return _callar();
    _foco.unfocus();
    final oreja = ++_oreja;
    setState(() {
      _escuchando = true;
      _aviso = null;
    });
    String? aviso;
    try {
      final verso = await widget.voz.escuchar(
        (parcial) {
          if (oreja == _oreja) _campo.text = parcial;
        },
        conReloj: false,
        alAbrir: widget.voz.tuTurno,
      );
      if (oreja != _oreja) return;
      if (verso == null || verso.trim().isEmpty) {
        aviso = 'No te escuché. Toca el micrófono para repetir.';
      } else {
        _campo.text = verso.trim();
      }
    } on FallaDeVoz catch (e) {
      if (oreja != _oreja) return;
      aviso = e.falla.mensaje;
    }
    setState(() {
      _escuchando = false;
      _aviso = aviso;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Scaffold(
      // Las ondas de la cabeza siguen por detrás de la barra.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: fondoDeBarra(c),
        foregroundColor: c.sobreAcento,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Volver a las etapas',
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          'Etapa ${widget.lugar + 1}',
          style: TextStyle(
            fontFamily: 'Rubik',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: c.sobreAcento,
          ),
        ),
      ),
      body: Pagina(
        aRas: _fase != _Fase.crisis,
        cabeza: switch (_fase) {
          _Fase.presentacion => [_hipbot(alto: 220)],
          // Con el teclado abierto se achica, para que se vea el botón.
          _Fase.jugando || _Fase.juicio => [
            _hipbot(
              hablando: _juicio == null,
              alto: MediaQuery.viewInsetsOf(context).bottom > 0 ? 90 : 150,
            ),
          ],
          _Fase.superada => [_hipbot(hablando: true, alto: 220)],
          _Fase.perdida => [_hipbot()],
          _Fase.crisis => const [SizedBox(height: 24)],
        },
        hijos: switch (_fase) {
          _Fase.presentacion => _presentacion(c),
          _Fase.jugando || _Fase.juicio => _juego(c),
          _Fase.superada => _superada(c),
          _Fase.perdida => _perdida(c),
          _Fase.crisis => _crisis(c),
        },
      ),
    );
  }

  TextStyle _cuerpo(Colores c) =>
      TextStyle(fontSize: 16, height: 1.45, color: c.tinta);

  Widget _boton(Colores c, String texto, VoidCallback? alTocar) => FilledButton(
    onPressed: alTocar,
    style: botonLleno(c),
    child: Text(texto),
  );

  Widget _botonLeccion(Colores c) => TextButton(
    onPressed: () => widget.onLeccion(_etapa.leccion),
    style: botonTexto(c),
    child: const Text('Repasar la lección'),
  );

  Widget _botonLista(Colores c) => TextButton(
    onPressed: () => Navigator.of(context).pop(),
    style: botonTexto(c),
    child: const Text('Ver las etapas'),
  );

  Widget _hipbot({bool hablando = false, double alto = 190}) => SizedBox(
    height: alto,
    child: Rapero(rival: Rival.hipbot, hablando: hablando),
  );

  List<Widget> _presentacion(Colores c) {
    final e = _etapa;
    final ganadas = widget.perfil.estrellas(e.id);
    return [
      Semantics(
        header: true,
        child: Text(e.nombre, style: titular(c.tinta, 28)),
      ),
      const SizedBox(height: 12),
      Text(e.explicacion, style: _cuerpo(c)),
      const SizedBox(height: 16),
      for (final (icono, texto) in [
        (Icons.repeat, '${e.rondas} rondas'),
        (Icons.favorite, '${e.vidas} vidas'),
        if (e.segundos case final s?) (Icons.timer, '$s segundos por ronda'),
        (Icons.star, 'Sin fallos te llevas 3 estrellas'),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Icon(icono, size: 22, color: c.tinta),
              const SizedBox(width: 12),
              Expanded(child: Text(texto, style: _cuerpo(c))),
            ],
          ),
        ),
      if (ganadas > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text('Tu mejor resultado', style: _cuerpo(c)),
              Estrellas(ganadas, tamano: 22),
            ],
          ),
        ),
      const SizedBox(height: 16),
      _boton(c, 'Empezar', _empezar),
      _botonLeccion(c),
    ];
  }

  Widget _marcador(Colores c) {
    final vidas = _etapa.vidas - _fallos;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Ronda ${_actual + 1} de ${_rondas.length}',
            style: _cuerpo(c).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (_etapa.segundos != null) ...[
          Icon(Icons.timer, size: 22, color: c.tinta),
          const SizedBox(width: 4),
          Text(
            '$_quedan s',
            semanticsLabel: '$_quedan segundos',
            style: _cuerpo(c).copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: _quedan <= 10 ? c.rima : c.tinta,
            ),
          ),
          const SizedBox(width: 16),
        ],
        Semantics(
          label: vidas == 1 ? 'Queda 1 vida' : 'Quedan $vidas vidas',
          child: Row(
            children: [
              for (var i = 0; i < _etapa.vidas; i++)
                Icon(
                  i < vidas ? Icons.favorite : Icons.favorite_border,
                  size: 22,
                  color: c.tinta,
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _juego(Colores c) {
    final juicio = _juicio;
    final bien = juicio?.fallo == Fallo.ninguno;
    final hechas = _actual + (bien ? 1 : 0);
    return [
      _marcador(c),
      const SizedBox(height: 8),
      Barra(valor: hechas, total: _rondas.length),
      const SizedBox(height: 12),
      if (juicio == null)
        ..._pregunta(c)
      else ...[
        _lineas(c, juicio),
        const SizedBox(height: 16),
        Veredicto(bien: bien, texto: juicio.mensaje),
        const SizedBox(height: 20),
        _boton(
          c,
          !bien
              ? 'Intentar de nuevo'
              : _actual == _rondas.length - 1
              ? 'Ver resultado'
              : 'Siguiente ronda',
          _seguir,
        ),
      ],
    ];
  }

  Widget _lineas(Colores c, Juicio juicio) {
    final lineas = juicio.lineas.isEmpty
        ? [(_ronda.reto.linea, const <Never>[])]
        : juicio.lineas;
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (linea, tramos)) in lineas.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Verso(
                linea,
                estilo: titular(c.tinta, 19).copyWith(height: 1.4),
                tramos: tramos,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _pregunta(Colores c) => [
    Semantics(
      liveRegion: true,
      child: Tarjeta(
        child: Text(
          _ronda.reto.linea,
          style: titular(c.tinta, 22).copyWith(height: 1.3),
        ),
      ),
    ),
    const SizedBox(height: 16),
    Text(
      _ronda.regla.consigna,
      style: _cuerpo(c).copyWith(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _campo,
            focusNode: _foco,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            // El corrector cambiaría justo lo que se está probando.
            autocorrect: !_ronda.regla.juego,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _responder(),
            style: TextStyle(fontSize: 17, color: c.tinta),
            cursorColor: c.rima,
            decoration: decorarCampo(
              c,
              ejemplo: _escuchando
                  ? 'Te escucho'
                  : _ronda.regla.juego
                  ? 'Tu respuesta'
                  : 'Tu verso',
            ),
          ),
        ),
        // Hablando no se distingue «sincero» de «sin cero».
        if (widget.voz.puedeEscuchar && !_ronda.regla.juego)
          IconButton(
            onPressed: _dictar,
            isSelected: _escuchando,
            color: _escuchando ? c.rima : c.tinta,
            tooltip: _escuchando ? 'Dejar de escuchar' : 'Decir mi verso',
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            icon: Icon(_escuchando ? Icons.stop_circle : Icons.mic, size: 28),
          ),
      ],
    ),
    if (_aviso case final aviso?)
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Semantics(
          liveRegion: true,
          child: Text(aviso, style: _cuerpo(c)),
        ),
      ),
    const SizedBox(height: 14),
    _boton(c, 'Responder', _responder),
  ];

  List<Widget> _superada(Colores c) {
    final ganadas = estrellasPor(_fallos);
    final ultima = widget.lugar == etapas.length - 1;
    return [
      Center(child: Estrellas(ganadas, tamano: 56)),
      const SizedBox(height: 16),
      Semantics(
        liveRegion: true,
        child: Text(
          ultima ? 'Me ganaste la final' : 'Etapa superada',
          textAlign: TextAlign.center,
          style: titular(c.tinta, 28),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        switch (_fallos) {
          0 => 'Sin un solo fallo.',
          1 => 'Con 1 fallo. Sin fallos son 3 estrellas.',
          final n => 'Con $n fallos. Sin fallos son 3 estrellas.',
        },
        textAlign: TextAlign.center,
        style: _cuerpo(c),
      ),
      const SizedBox(height: 24),
      if (!ultima) _boton(c, 'Siguiente etapa', widget.onSiguiente),
      TextButton(
        onPressed: _empezar,
        style: botonTexto(c),
        child: const Text('Jugar otra vez'),
      ),
      _botonLista(c),
    ];
  }

  List<Widget> _perdida(Colores c) => [
    Text('Esta la gané yo', style: titular(c.tinta, 28)),
    const SizedBox(height: 14),
    _lineas(c, _juicio!),
    const SizedBox(height: 14),
    Veredicto(bien: false, texto: _juicio!.mensaje),
    const SizedBox(height: 14),
    Text('Podía ser: «${_ronda.reto.muestra}».', style: _cuerpo(c)),
    const SizedBox(height: 24),
    _boton(c, 'Volver a intentar', _empezar),
    _botonLeccion(c),
    _botonLista(c),
  ];

  List<Widget> _crisis(Colores c) => [
    Semantics(
      liveRegion: true,
      child: Tarjeta(child: Text(_juicio!.mensaje, style: _cuerpo(c))),
    ),
    const SizedBox(height: 16),
    _botonLista(c),
  ];
}
