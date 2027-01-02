import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cerebro/cerebro.dart';
import '../cerebro/estrofa.dart';
import '../duelo/cabina.dart';
import '../duelo/compases.dart';
import '../duelo/duelo.dart';
import '../duelo/enlace.dart';
import '../pantalla_encendida/pantalla_encendida.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../voz/pistas.dart';
import '../voz/rapeo.dart';
import '../voz/voz.dart';
import '../widgets/escenario.dart';
import '../widgets/marcha.dart';
import '../widgets/opciones.dart';
import '../widgets/pagina.dart';
import '../widgets/rapero.dart';

/// El duelo entre dos personas: entrar a una sala, acordar las reglas y batallar.
class PantallaDuelo extends StatefulWidget {
  const PantallaDuelo({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.abrir,
    this.codigo = '',
    this.crearCabina = Cabina.crear,
    this.grabar,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final AbrirEnlace abrir;

  /// El de la invitación, si llegó por una.
  final String codigo;
  final Cabina? Function() crearCabina;
  final Grabar? grabar;

  @override
  State<PantallaDuelo> createState() => _PantallaDueloState();
}

class _PantallaDueloState extends State<PantallaDuelo> {
  late final _nombre = TextEditingController(text: widget.perfil.nombre);
  late final _codigo = TextEditingController(text: widget.codigo);
  late final _estudio = Estudio();
  late final AppLifecycleListener _ciclo;
  Duelo? _duelo;
  var _entrando = false;
  String? _aviso;

  /// Cómo va la prueba de palmas.
  var _midiendo = false;
  String? _medida;

  /// Los compases desde que empieza el tramo que se muestra.
  final _delTramo = ValueNotifier<double?>(null);

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onHide: () {
        // Sin la app a la vista, el teléfono apaga el micrófono.
        if (_duelo?.paso == Paso.batalla) _duelo!.cortar();
      },
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _soltar();
    _nombre.dispose();
    _codigo.dispose();
    _delTramo.dispose();
    super.dispose();
  }

  void _soltar() {
    _duelo
      ?..removeListener(_alCambiar)
      ..compases.removeListener(_marcar)
      ..dispose();
    _duelo = null;
  }

  void _alCambiar() {
    final duelo = _duelo!;
    if (duelo.paso == Paso.cerrado) {
      _aviso = duelo.aviso;
      // No se puede soltar mientras está avisando.
      scheduleMicrotask(() {
        if (mounted && _duelo == duelo) setState(_soltar);
      });
      return;
    }
    setState(() {});
  }

  void _marcar() {
    final duelo = _duelo!;
    final t = duelo.tramo ?? duelo.siguiente;
    final van = duelo.compases.value;
    _delTramo.value = t == null || van == null ? null : van - t.desde;
  }

  Future<void> _entrar({required bool crear}) async {
    final codigo = crear
        ? nuevoCodigo()
        : _codigo.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (codigo.length != 6) {
      setState(() => _aviso = 'El código tiene 6 letras y números.');
      return;
    }
    final cabina = widget.crearCabina();
    if (cabina == null) {
      setState(
        () => _aviso =
            'Para batallar contra otra persona, abre Hipbot en Chrome '
            'o Safari.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final nombre = _nombre.text.trim();
    if (nombre.isNotEmpty) widget.perfil.nombre = nombre;
    setState(() {
      _entrando = true;
      _aviso = null;
    });
    Enlace? enlace;
    try {
      enlace = await widget.abrir(codigo);
    } catch (e) {
      debugPrint('No se pudo abrir la sala: $e');
    }
    if (enlace == null || !mounted) {
      unawaited(cabina.cerrar());
      unawaited(enlace?.cerrar());
      if (!mounted) return;
      setState(() {
        _entrando = false;
        _aviso = 'No pude conectarme. Revisa tu internet y prueba de nuevo.';
      });
      return;
    }
    final pista = widget.perfil.pista;
    setState(() {
      _entrando = false;
      _medida = null;
      _duelo = Duelo(
        yo: Mc(nombre.isEmpty ? 'MC sin nombre' : nombre, widget.perfil.rival),
        soyAnfitrion: crear,
        codigo: codigo,
        cerebro: widget.cerebro,
        cabina: cabina,
        enlace: enlace!,
        grabar: widget.grabar ?? _estudio.grabar,
        // Una pista propia está solo en el teléfono de su dueño.
        reglas: Reglas(pista: pista.propia ? Pista.boombap : pista),
      );
    });
    _duelo!
      ..addListener(_alCambiar)
      ..compases.addListener(_marcar);
  }

  Future<void> _medir() async {
    final duelo = _duelo!;
    setState(() {
      _midiendo = true;
      _medida = null;
    });
    String dicho;
    try {
      dicho = await duelo.medirVuelta()
          ? 'Listo: tu voz va a caer en el golpe.'
          : 'No oí palmas parejas. Prueba de nuevo, más cerca del micrófono.';
    } on FallaDeVoz catch (e) {
      dicho = e.falla.mensaje;
    }
    if (!mounted || _duelo != duelo) return;
    setState(() {
      _midiendo = false;
      _medida = dicho;
    });
  }

  void _invitar() {
    final codigo = _duelo!.codigo;
    final link = Uri.base.replace(queryParameters: {'sala': codigo});
    unawaited(
      Clipboard.setData(
        ClipboardData(
          text:
              'Te reto a una batalla en Hipbot. Sala $codigo: '
              '${link.removeFragment()}',
        ),
      ),
    );
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Invitación copiada. Pégala en un mensaje.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  TextStyle _cuerpo(Colores c) =>
      TextStyle(fontSize: 16, height: 1.45, color: c.tinta);

  // En la sala también: si el teléfono se bloquea, se corta la conexión.
  @override
  Widget build(BuildContext context) => PantallaEncendida(
    activa: _duelo != null && _duelo!.paso != Paso.fin,
    child: _pantalla(),
  );

  Widget _pantalla() {
    final duelo = _duelo;
    final batalla = duelo?.paso == Paso.batalla;
    final t = batalla ? duelo!.tramo ?? duelo.siguiente : null;
    final acento = t == null
        ? widget.perfil.rival
        : (duelo!.esMio(t) ? duelo.yo : duelo.otro!).personaje;
    return ConAcento(
      Color(acento.escenario),
      child: PopScope(
        canPop: !batalla,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) _duelo?.cortar();
        },
        child: Builder(
          builder: (context) {
            final c = Colores.de(context);
            return Scaffold(
              extendBodyBehindAppBar: true,
              appBar: AppBar(
                backgroundColor: fondoDeBarra(c),
                foregroundColor: c.tinta,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: batalla ? 'Cortar la batalla' : 'Volver a Batalla',
                  icon: Icon(batalla ? Icons.close : Icons.arrow_back),
                ),
              ),
              body: batalla
                  ? _batalla(c, duelo!, t)
                  : Pagina(
                      cabeza: [
                        const SizedBox(height: 64),
                        Semantics(
                          header: true,
                          child: Text(switch (duelo?.paso) {
                            Paso.sala =>
                              '${duelo!.yo.nombre} contra '
                                  '${duelo.otro!.nombre}',
                            Paso.fin => 'Se acabó la batalla',
                            Paso.esperando when duelo!.soyAnfitrion =>
                              'Invita a tu rival',
                            _ => '1 contra 1',
                          }, style: titular(c.tinta, 44)),
                        ),
                      ],
                      hijos: switch (duelo?.paso) {
                        Paso.esperando => _espera(c, duelo!),
                        Paso.sala => _sala(c, duelo!),
                        Paso.fin => _final(c, duelo!),
                        _ => _entrada(c),
                      },
                    ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _dichoAviso(Colores c, String? aviso) => [
    if (aviso != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Semantics(
          liveRegion: true,
          child: Text(aviso, style: _cuerpo(c).copyWith(color: c.rima)),
        ),
      ),
  ];

  List<Widget> _entrada(Colores c) => [
    ..._dichoAviso(c, _aviso),
    Text(
      'Cada uno rapea desde su teléfono y se oyen a tiempo, sobre la misma '
      'pista.',
      style: _cuerpo(c),
    ),
    const SizedBox(height: 20),
    TextField(
      controller: _nombre,
      maxLength: Mc.largoDeNombre,
      textCapitalization: TextCapitalization.words,
      style: TextStyle(fontSize: 17, color: c.tinta),
      decoration: decorarCampo(c, etiqueta: 'Tu nombre de MC'),
    ),
    const SizedBox(height: 20),
    if (widget.codigo.isEmpty) ...[
      FilledButton(
        onPressed: _entrando ? null : () => _entrar(crear: true),
        style: botonLleno(c),
        child: const Text('Crear una sala'),
      ),
      const Subtitulo('¿Te invitaron?'),
    ],
    Row(
      spacing: 8,
      children: [
        Expanded(
          child: TextField(
            controller: _codigo,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            maxLength: 8,
            onSubmitted: (_) => _entrar(crear: false),
            style: TextStyle(fontSize: 17, letterSpacing: 2, color: c.tinta),
            decoration: decorarCampo(c, etiqueta: 'Código de la sala'),
          ),
        ),
        FilledButton(
          onPressed: _entrando ? null : () => _entrar(crear: false),
          style: botonLleno(c),
          child: const Text('Entrar'),
        ),
      ],
    ),
  ];

  List<Widget> _espera(Colores c, Duelo duelo) => [
    if (duelo.soyAnfitrion) ...[
      Text('Mándale este código a la otra persona:', style: _cuerpo(c)),
      const SizedBox(height: 8),
      SelectableText(
        duelo.codigo,
        style: titular(c.acento, 64).copyWith(letterSpacing: 6),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _invitar,
        style: botonLleno(c),
        icon: const Icon(Icons.copy),
        label: const Text('Copiar la invitación'),
      ),
      const SizedBox(height: 20),
      Text('Esperando a que entre…', style: _cuerpo(c)),
    ] else
      Text('Buscando la sala ${duelo.codigo}…', style: _cuerpo(c)),
  ];

  List<Widget> _sala(Colores c, Duelo duelo) {
    final r = duelo.reglas;
    return [
      ..._dichoAviso(c, duelo.aviso),
      if (duelo.soyAnfitrion) ...[
        Opciones(
          titulo: 'Equipos',
          opciones: const {false: 'Solos', true: 'Cada uno con su bot'},
          elegida: r.conBots,
          alElegir: (v) => duelo.cambiarReglas(r.con(conBots: v)),
        ),
        Opciones(
          titulo: 'Formato',
          opciones: {
            for (final f in Formato.values)
              if (f.lineas != null) f: f.nombre,
          },
          elegida: r.formato,
          alElegir: (f) => duelo.cambiarReglas(r.con(formato: f)),
        ),
        Opciones(
          titulo: 'Pasadas: cuántas veces tira cada uno',
          opciones: {
            for (final n in const [1, 2, 3, 4]) n: '$n',
          },
          elegida: r.pasadas,
          alElegir: (n) => duelo.cambiarReglas(r.con(pasadas: n)),
        ),
        const Rotulo('Pista'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final p in Pista.values)
              ChoiceChip(
                label: Text(p.nombre),
                selected: p == r.pista,
                showCheckmark: false,
                onSelected: (_) => duelo.cambiarReglas(r.con(pista: p)),
                backgroundColor: c.tarjeta,
                selectedColor: c.acento,
                side: BorderSide(color: c.borde),
                labelStyle: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  color: p == r.pista ? c.sobreAcento : c.tinta,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ] else ...[
        Text(
          '${r.formato.nombre}, ${r.pasadas} '
          '${r.pasadas == 1 ? 'pasada' : 'pasadas'}, sobre ${r.pista.nombre}.',
          style: titular(c.tinta, 24),
        ),
        const SizedBox(height: 4),
        Text('Las reglas las elige ${duelo.otro!.nombre}.', style: _cuerpo(c)),
        const SizedBox(height: 16),
      ],
      if (r.conBots) ...[
        Row(
          spacing: 12,
          children: [
            for (final mc in [duelo.yo, duelo.otro!])
              Expanded(
                child: Row(
                  spacing: 10,
                  children: [
                    SizedBox(
                      width: 56,
                      child: Retrato(mc.personaje, elegido: true),
                    ),
                    Expanded(
                      child: Text(
                        '${mc.nombre} y ${mc.personaje.nombre}',
                        style: TextStyle(fontSize: 15, color: c.tinta),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Los bots se contestan entre ellos. Tu bot es el rival que tienes '
          'elegido en Batalla.',
          style: _cuerpo(c),
        ),
        const SizedBox(height: 16),
      ],
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Calza tu voz con la pista', style: titular(c.tinta, 22)),
            const SizedBox(height: 6),
            Text(
              'Ponte los audífonos que vas a usar. Suenan ocho golpes: da una palma en '
              'cada uno y Hipbot mide cuánto demora tu equipo.',
              style: _cuerpo(c),
            ),
            TextButton(
              onPressed: _midiendo || duelo.partiendo || duelo.yoListo
                  ? null
                  : _medir,
              style: botonTexto(c),
              child: Text(
                _midiendo
                    ? 'Oyendo tus palmas…'
                    : duelo.vueltaMedida == null
                    ? 'Probar con palmas'
                    : 'Probar otra vez',
              ),
            ),
            if (_medida case final medida?)
              Semantics(
                liveRegion: true,
                child: Text(medida, style: _cuerpo(c)),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Text(
        duelo.empiezoYo ? 'Empiezas tú.' : 'Empieza ${duelo.otro!.nombre}.',
        style: _cuerpo(c),
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed:
            _midiendo ||
                duelo.partiendo ||
                duelo.yoListo ||
                duelo.soyAnfitrion && !duelo.otroListo
            ? null
            : duelo.estoyListo,
        style: botonLleno(c),
        child: Text(
          duelo.partiendo
              ? 'Preparando el sonido…'
              : duelo.soyAnfitrion
              ? 'Empezar la batalla'
              : 'Estoy listo',
        ),
      ),
      if (duelo.soyAnfitrion && !duelo.otroListo || duelo.yoListo)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            duelo.soyAnfitrion
                ? 'Falta que ${duelo.otro!.nombre} avise que está listo.'
                : 'Falta que ${duelo.otro!.nombre} empiece la batalla.',
            style: _cuerpo(c),
          ),
        ),
    ];
  }

  Widget _batalla(Colores c, Duelo duelo, Tramo? t) {
    final rapeando = duelo.tramo;
    final mc = t == null || duelo.esMio(t) ? duelo.yo : duelo.otro!;
    final rapeoYo = rapeando != null && duelo.esMio(rapeando) && !rapeando.bot;
    final enCuenta = t == duelo.tramos.first && rapeando == null;
    final viene = rapeando == null ? null : duelo.siguiente;
    final sigo = viene != null && duelo.esMio(viene) && !viene.bot;
    final pista = duelo.reglas.pista;
    return Column(
      children: [
        Expanded(
          flex: 5,
          child: Escenario(
            golpe: Duration(microseconds: 60000000 ~/ pista.bpm),
            figura: (pulso) => Rapero(
              rival: mc.personaje,
              hablando: rapeando != null,
              pulso: pulso,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  t == null
                      ? ''
                      : duelo.esMio(t) && !t.bot
                      ? 'Tú'
                      : duelo.quien(t),
                  style: titular(c.tinta, 44),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (t != null)
                        Marcha(
                          _delTramo,
                          compas: pista.compas,
                          lineas: t.lineas,
                          cuenta: enCuenta,
                          rival: enCuenta || duelo.esMio(t) && !t.bot
                              ? null
                              : duelo.quien(t),
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (rapeoYo)
                                Row(
                                  spacing: 10,
                                  children: [
                                    Icon(Icons.mic, color: c.rima),
                                    Text(
                                      'Tu voz va en vivo',
                                      style: _cuerpo(c),
                                    ),
                                  ],
                                )
                              else if (enCuenta && !duelo.esMio(t!))
                                Text(
                                  'Empieza ${duelo.otro!.nombre}. Escucha.',
                                  style: _cuerpo(c),
                                ),
                              if (rapeando != null && rapeando.bot)
                                for (final verso in duelo.versosDe(rapeando))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      verso,
                                      style: titular(
                                        c.tinta,
                                        rapeando.lineas > 4 ? 19 : 24,
                                      ),
                                    ),
                                  ),
                              if (sigo)
                                Text(
                                  'Prepárate: después vas tú.',
                                  style: _cuerpo(c)
                                      .copyWith(color: c.rima, fontSize: 18),
                                ),
                              if (duelo.aviso case final aviso?)
                                Text(aviso, style: _cuerpo(c)),
                            ],
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: duelo.cortar,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.tinta,
                          side: BorderSide(color: c.borde),
                          minimumSize: const Size(80, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: const Text('Cortar la batalla'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _final(Colores c, Duelo duelo) => [
    if (duelo.tarde > 0) ...[
      Text(
        duelo.tarde > duelo.aTiempo ~/ 20
            ? 'La conexión se cortó a ratos, y parte de la voz de '
                  '${duelo.otro!.nombre} se perdió.'
            : 'La conexión falló un momento, pero casi toda la voz llegó a tiempo.',
        style: _cuerpo(c),
      ),
      const SizedBox(height: 16),
    ],
    ..._dichoAviso(c, duelo.aviso),
    if (duelo.soyAnfitrion)
      FilledButton(
        onPressed: duelo.revancha,
        style: botonLleno(c),
        child: const Text('Revancha'),
      )
    else
      Text(
        'Si ${duelo.otro!.nombre} pide la revancha, vuelves a la sala.',
        style: _cuerpo(c),
      ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: botonTexto(c),
      child: const Text('Salir de la sala'),
    ),
  ];
}
