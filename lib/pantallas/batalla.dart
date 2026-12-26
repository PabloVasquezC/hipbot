import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../cerebro/fonetica.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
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

class Batalla extends StatefulWidget {
  const Batalla({super.key, required this.cerebro, required this.perfil});

  final Cerebro cerebro;
  final Perfil perfil;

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

  bool get _pensando => _turnos.isNotEmpty && _turnos.last.respuesta == null;

  @override
  void dispose() {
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
    _campo.clear();
    _foco.requestFocus();
    setState(() => _turnos.add(Turno(texto.trim())));
    _contestar(_turnos.last, nuevo: true);
  }

  void _otraRima() {
    setState(() => _turnos.last.respuesta = null);
    _contestar(_turnos.last);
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
        _hablando = !respuesta.crisis;
      });
      _alFinal();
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
                  _entrada(c),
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
          )
        else
          const SizedBox(height: 48),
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
                ? 'Escribe una línea y te la devuelvo rimada'
                : '${widget.perfil.nombre}, escribe una línea y te la '
                      'devuelvo rimada',
            style: TextStyle(
              fontFamily: 'Bowlby One',
              fontSize: 26,
              height: 1.15,
              color: c.tinta,
            ),
          ),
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
      );
    },
  );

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
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _pensando ? null : () => _enviar(_campo.text),
          style: FilledButton.styleFrom(
            backgroundColor: c.tinta,
            foregroundColor: c.fondo,
            minimumSize: const Size(80, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Rubik',
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Rimar'),
        ),
      ],
    ),
  );
}

class _TurnoVista extends StatelessWidget {
  const _TurnoVista(this.turno, {required this.perfil, this.onOtraRima});

  final Turno turno;
  final Perfil perfil;

  /// Solo el último turno permite pedir otra rima.
  final VoidCallback? onOtraRima;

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
                if (onOtraRima != null)
                  TextButton(
                    onPressed: onOtraRima,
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
                    child: const Text('Otra rima'),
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
