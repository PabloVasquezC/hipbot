import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../cerebro/fonetica.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/voz.dart';
import '../widgets/robot.dart';
import '../widgets/verso.dart';

/// Un turno: lo que escribió el usuario y lo que contestó el bot.
class Turno {
  Turno(this.linea);

  final String linea;
  Respuesta? respuesta;
}

const _ejemplos = [
  'Soy el rey de la calle',
  'Mi flow no tiene final',
  'Vengo a ganarte, robot',
];

/// En qué va la batalla hablada.
enum Fase {
  /// Se juega escribiendo.
  texto,
  entrada,
  escuchando,
  respondiendo,
}

class Batalla extends StatefulWidget {
  const Batalla({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
    required this.activa,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  /// Falso mientras se ve otro módulo: ahí la batalla no suena.
  final bool activa;

  @override
  State<Batalla> createState() => _BatallaState();
}

class _BatallaState extends State<Batalla> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  final _lista = ScrollController();

  /// Todo lo que dijo el bot, incluidas las rimas que el usuario cambió.
  final _dicho = <Respuesta>[];
  var _turnos = <Turno>[];
  Timer? _reloj;
  var _hablando = false;

  var _fase = Fase.texto;
  var _baseSuena = false;

  /// El usuario apagó la base: la batalla hablada va sin ella.
  var _sinBase = false;

  /// Lo que se le va entendiendo al usuario.
  var _oido = '';

  /// Por qué se cortó la batalla hablada.
  String? _aviso;

  /// Cambia con cada interrupción, para que lo que quedó a medias no siga.
  var _ronda = 0;

  late final AppLifecycleListener _ciclo;

  Voz get _voz => widget.voz;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onHide: _silencio);
  }

  @override
  void didUpdateWidget(Batalla anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.activa && !widget.activa) _silencio();
  }

  bool get _pensando => _turnos.isNotEmpty && _turnos.last.respuesta == null;

  @override
  void dispose() {
    _ronda++;
    _ciclo.dispose();
    _voz
      ..callar()
      ..pararBase();
    _reloj?.cancel();
    _campo.dispose();
    _foco.dispose();
    _lista.dispose();
    super.dispose();
  }

  void _enviar(String texto) {
    if (_pensando) return;
    if (palabras(texto).isEmpty) {
      _foco.requestFocus();
      return;
    }
    _interrumpir();
    _campo.clear();
    _foco.requestFocus();
    setState(() {
      _aviso = null;
      _turnos.add(Turno(texto.trim()));
    });
    _contestar(_turnos.last, nuevo: true);
  }

  void _otraRima() {
    _interrumpir();
    setState(() {
      _turnos.last.respuesta = null;
      if (_fase != Fase.texto) _fase = Fase.respondiendo;
    });
    _contestar(_turnos.last);
  }

  /// Corta lo que el bot esté diciendo u oyendo.
  void _interrumpir() {
    _ronda++;
    _voz.callar();
    _reloj?.cancel();
    _hablando = false;
  }

  /// Apaga todo el sonido y vuelve al texto. Un verso ya enviado se contesta.
  void _silencio([String? aviso]) {
    _ronda++;
    _voz
      ..callar()
      ..pararBase();
    if (!mounted) return;
    setState(() {
      _fase = Fase.texto;
      _baseSuena = _hablando = false;
      _aviso = aviso;
    });
  }

  void _ponerBase() {
    _voz.volumenBase(Volumen.libre);
    unawaited(_voz.sonarBase());
    setState(() => _baseSuena = true);
  }

  void _alternarBase() {
    _sinBase = _baseSuena;
    if (!_baseSuena) return _ponerBase();
    _voz.pararBase();
    setState(() => _baseSuena = false);
  }

  Future<void> _rapear() async {
    _foco.unfocus();
    _interrumpir();
    final ronda = _ronda;
    if (!_sinBase && !_baseSuena) _ponerBase();
    setState(() {
      _fase = Fase.entrada;
      _aviso = null;
    });
    // Además de dar la entrada, hablar dentro del toque es lo que le abre la
    // voz al bot en iPhone.
    await _voz.decir('¡Dale!');
    if (ronda == _ronda) await _escuchar();
  }

  Future<void> _escuchar() async {
    final ronda = _ronda;
    _voz.volumenBase(Volumen.usuario);
    setState(() {
      _fase = Fase.escuchando;
      _oido = '';
    });
    String? verso;
    try {
      verso = await _voz.escuchar((parcial) {
        if (ronda == _ronda) setState(() => _oido = parcial);
      });
    } on FallaDeVoz catch (e) {
      if (ronda == _ronda) _silencio(e.falla.mensaje);
      return;
    }
    if (ronda != _ronda) return;
    if (verso == null || palabras(verso).isEmpty) {
      return _silencio('No te escuché. Toca el micrófono para seguir.');
    }
    setState(() {
      _fase = Fase.respondiendo;
      _turnos.add(Turno(verso!.trim()));
    });
    _voz.volumenBase(Volumen.bot);
    _contestar(_turnos.last, nuevo: true);
  }

  /// El bot dice su respuesta, entrando con la base si está sonando.
  Future<void> _decir(Respuesta respuesta) async {
    final ronda = _ronda;
    _voz.volumenBase(Volumen.bot);
    for (final linea in [?respuesta.entrada, respuesta.texto]) {
      await alGolpe(_voz);
      if (ronda != _ronda) return;
      setState(() => _hablando = true);
      await _voz.decir(linea);
      if (ronda != _ronda) return;
      setState(() => _hablando = false);
    }
    _voz.volumenBase(Volumen.libre);
  }

  /// Dice la respuesta y le devuelve el turno al usuario.
  Future<void> _seguirHablando(Respuesta respuesta) async {
    if (respuesta.crisis) {
      _silencio();
      return _voz.decir(respuesta.texto, rapeando: false);
    }
    final ronda = _ronda;
    await _decir(respuesta);
    if (ronda == _ronda) await _escuchar();
  }

  void _contestar(Turno turno, {bool nuevo = false}) {
    _alFinal();
    _reloj?.cancel();
    // Una pausa corta para que se sienta como un turno de batalla.
    _reloj = Timer(const Duration(milliseconds: 500), () {
      final respuesta = widget.cerebro.responder(turno.linea, _dicho)!;
      _dicho.add(respuesta);
      // Pedir otra rima no cuenta como otro verso, y una crisis no se anota.
      if (nuevo && !respuesta.crisis) {
        widget.perfil.anotarVerso(
          primero: _turnos.length == 1,
          cierre: respuesta.palabraUsuario,
        );
      }
      setState(() {
        turno.respuesta = respuesta;
        _hablando = _fase == Fase.texto && !respuesta.crisis;
      });
      _alFinal();
      if (_fase != Fase.texto) {
        unawaited(_seguirHablando(respuesta));
        return;
      }
      _reloj = Timer(
        const Duration(milliseconds: 2600),
        () => setState(() => _hablando = false),
      );
    });
  }

  void _alFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_lista.hasClients) return;
      _lista.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _nuevaBatalla() {
    _silencio();
    _reloj?.cancel();
    final anteriores = _turnos.where((t) => t.respuesta != null).toList();
    setState(() {
      _turnos = [];
      _hablando = false;
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Batalla nueva'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () {
              _reloj?.cancel();
              setState(() => _turnos = anteriores);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, caja) => Column(
                children: [
                  _cabecera(c),
                  // Con el teclado abierto el robot se achica y deja leer.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: caja.maxHeight < 480
                        ? 72
                        : min(250, caja.maxHeight * 0.3),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Robot(hablando: _hablando),
                  ),
                  Expanded(child: _turnos.isEmpty ? _inicio(c) : _versos(c)),
                  if (_aviso case final aviso?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          aviso,
                          style: TextStyle(fontSize: 16, color: c.tinta),
                        ),
                      ),
                    ),
                  if (_fase == Fase.texto) _entrada(c) else _turnoHablado(c),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cabecera(Colores c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Hipbot',
            style: TextStyle(
              fontFamily: 'Bowlby One',
              fontSize: 28,
              height: 1.1,
              color: c.tinta,
            ),
          ),
        ),
        if (_turnos.isNotEmpty)
          TextButton(
            onPressed: _nuevaBatalla,
            style: TextButton.styleFrom(
              foregroundColor: c.tinta,
              minimumSize: const Size(48, 48),
            ),
            child: const Text('Nueva batalla'),
          ),
        IconButton(
          onPressed: _alternarBase,
          isSelected: _baseSuena,
          color: c.tinta,
          tooltip: _baseSuena ? 'Apagar la base' : 'Poner la base',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(_baseSuena ? Icons.music_note : Icons.music_off),
        ),
      ],
    ),
  );

  Widget _inicio(Colores c) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListenableBuilder(
          listenable: widget.perfil,
          builder: (_, _) => Text(
            widget.perfil.nombre.isEmpty
                ? 'Rapea una línea y te la devuelvo rimada'
                : '${widget.perfil.nombre}, rapea una línea y te la '
                      'devuelvo rimada',
            style: TextStyle(
              fontFamily: 'Bowlby One',
              fontSize: 26,
              height: 1.15,
              color: c.tinta,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_voz.puedeEscuchar) ...[
          FilledButton.icon(
            onPressed: _rapear,
            style: _relleno(c),
            icon: const Icon(Icons.mic),
            label: const Text('Batallar con la voz'),
          ),
          const SizedBox(height: 8),
          Text(
            'Con audífonos te entiendo mejor.',
            style: TextStyle(fontSize: 16, color: c.tinta),
          ),
        ] else
          Text(
            'Este navegador no entiende la voz. Escribe tu verso, o abre '
            'Hipbot en Chrome o Safari para hablar.',
            style: TextStyle(fontSize: 16, color: c.tinta),
          ),
        const SizedBox(height: 20),
        Text(
          'O empieza con una de estas:',
          style: TextStyle(fontSize: 16, color: c.tinta),
        ),
        const SizedBox(height: 8),
        for (final ejemplo in _ejemplos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => _enviar(ejemplo),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.tinta,
                side: BorderSide(color: c.tinta, width: 2),
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(ejemplo, style: const TextStyle(fontSize: 16)),
            ),
          ),
      ],
    ),
  );

  Widget _versos(Colores c) => ListView.builder(
    controller: _lista,
    reverse: true,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
    itemCount: _turnos.length,
    itemBuilder: (_, i) {
      final turno = _turnos[_turnos.length - 1 - i];
      return _TurnoVista(
        turno,
        perfil: widget.perfil,
        onOtraRima: i == 0 ? _otraRima : null,
        onEscuchar: i == 0 && _fase == Fase.texto && turno.respuesta != null
            ? () {
                _interrumpir();
                unawaited(_decir(turno.respuesta!));
              }
            : null,
      );
    },
  );

  ButtonStyle _relleno(Colores c) => FilledButton.styleFrom(
    backgroundColor: c.tinta,
    foregroundColor: c.fondo,
    minimumSize: const Size(80, 56),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(
      fontFamily: 'Rubik',
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
  );

  /// Ocupa el lugar del campo de texto mientras se batalla hablando.
  Widget _turnoHablado(Colores c) {
    final escuchando = _fase == Fase.escuchando;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: c.tarjeta,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  escuchando ? Icons.mic : Icons.mic_off,
                  color: escuchando ? c.rima : c.tinta,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    switch (_fase) {
                      Fase.escuchando when _oido.isNotEmpty => _oido,
                      Fase.escuchando => 'Te escucho, tira tu verso',
                      Fase.entrada => 'Prepárate…',
                      _ => 'Le toca a Hipbot',
                    },
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 17, color: c.tinta),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _silencio,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.tinta,
                    side: BorderSide(color: c.tinta, width: 2),
                    minimumSize: const Size(80, 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Terminar', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: escuchando && _oido.isNotEmpty
                      ? _voz.cerrarVerso
                      : null,
                  style: _relleno(c),
                  child: const Text('Responde'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entrada(Colores c) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _campo,
            focusNode: _foco,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.send,
            onSubmitted: _enviar,
            style: TextStyle(fontSize: 17, color: c.tinta),
            cursorColor: c.rima,
            decoration: InputDecoration(
              hintText: 'Tira tu verso',
              hintStyle: TextStyle(color: c.tinta.withValues(alpha: 0.65)),
              counterText: '',
              filled: true,
              fillColor: c.tarjeta,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: c.tinta, width: 2),
              ),
            ),
          ),
        ),
        if (_voz.puedeEscuchar)
          IconButton(
            onPressed: _pensando ? null : _rapear,
            color: c.tinta,
            tooltip: 'Batallar con la voz',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 56),
            icon: const Icon(Icons.mic, size: 28),
          )
        else
          const SizedBox(width: 8),
        FilledButton(
          onPressed: _pensando ? null : () => _enviar(_campo.text),
          style: _relleno(c),
          child: const Text('Rimar'),
        ),
      ],
    ),
  );
}

class _TurnoVista extends StatelessWidget {
  const _TurnoVista(
    this.turno, {
    required this.perfil,
    this.onOtraRima,
    this.onEscuchar,
  });

  final Turno turno;
  final Perfil perfil;

  /// Solo el último turno permite pedir otra rima.
  final VoidCallback? onOtraRima;

  /// Hace que el bot diga su respuesta en voz alta.
  final VoidCallback? onEscuchar;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final r = turno.respuesta;
    final rima = r?.rima;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r != null && !r.crisis)
                _Guardar(RimaGuardada(turno.linea, delBot: false), perfil)
              else
                const SizedBox(width: 48),
              Flexible(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.verso,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Verso(
                    turno.linea,
                    estilo: TextStyle(
                      fontSize: 17,
                      height: 1.3,
                      color: c.versoTexto,
                    ),
                    palabra: r?.palabraUsuario,
                    colorRima: c.versoRima,
                  ),
                ),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: c.tarjeta,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (r == null)
                          Text(
                            'Buscando la rima…',
                            style: TextStyle(fontSize: 16, color: c.tinta),
                          )
                        else if (r.crisis)
                          Text(
                            r.texto,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.45,
                              color: c.tinta,
                            ),
                          )
                        else ...[
                          if (r.entrada case final entrada?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                entrada,
                                style: TextStyle(fontSize: 16, color: c.tinta),
                              ),
                            ),
                          Verso(
                            r.texto,
                            estilo: TextStyle(
                              fontFamily: 'Bowlby One',
                              fontSize: 20,
                              height: 1.25,
                              color: c.tinta,
                            ),
                            palabra: r.palabraFinal,
                            colorRima: c.rima,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (rima != null)
                _Guardar(
                  RimaGuardada([?r!.entrada, r.texto].join('\n'), delBot: true),
                  perfil,
                )
              else
                const SizedBox(width: 48),
            ],
          ),
        ),
        if (r != null && !r.crisis)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                if (rima != null)
                  Text(
                    _explicar(r),
                    style: TextStyle(fontSize: 14, color: c.tinta),
                  ),
                for (final (accion, nombre) in [
                  (onOtraRima, 'Otra rima'),
                  (onEscuchar, 'Escuchar'),
                ])
                  if (accion != null)
                    TextButton(
                      onPressed: accion,
                      style: TextButton.styleFrom(
                        foregroundColor: c.tinta,
                        minimumSize: const Size(48, 48),
                        textStyle: const TextStyle(
                          fontFamily: 'Rubik',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      child: Text(nombre),
                    ),
              ],
            ),
          ),
      ],
    );
  }

  /// Por ejemplo: «Rima asonante esdrújula».
  static String _explicar(Respuesta r) {
    final acento = r.acentuacion;
    return [
      'Rima ${r.rima!.name}',
      if (acento != null && acento.index >= Acentuacion.esdrujula.index)
        acento.nombre
      else if (r.silabas >= 3)
        'multisilábica',
    ].join(' ');
  }
}

/// Marcador para guardar un verso en el perfil, o quitarlo.
class _Guardar extends StatelessWidget {
  const _Guardar(this.rima, this.perfil);

  final RimaGuardada rima;
  final Perfil perfil;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final guardada = perfil.tiene(rima);
      return IconButton(
        onPressed: () =>
            guardada ? perfil.quitarRima(rima) : perfil.guardarRima(rima),
        isSelected: guardada,
        color: Colores.de(context).tinta,
        tooltip: switch ((guardada, rima.delBot)) {
          (true, _) => 'Quitar de guardadas',
          (false, true) => 'Guardar la rima de Hipbot',
          (false, false) => 'Guardar mi verso',
        },
        icon: Icon(guardada ? Icons.bookmark : Icons.bookmark_border),
      );
    },
  );
}
