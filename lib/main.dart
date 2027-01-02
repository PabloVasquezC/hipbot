import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cerebro/cerebro.dart';
import 'comunidad/comunidad.dart';
import 'duelo/enlace.dart';
import 'duelo/enlace_servidor.dart';
import 'pantallas/inicio.dart';
import 'perfil/perfil.dart';
import 'servidor/servidor.dart';
import 'tema.dart';
import 'voz/rivales.dart';
import 'voz/voz.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (lexico, perfil, servidor) = await (
    rootBundle.loadString('assets/lexico.json'),
    Perfil.abrir(),
    abrirServidor(),
  ).wait;
  runApp(
    HipbotApp(
      cerebro: Cerebro(lexico),
      perfil: perfil,
      voz: Voz(),
      comunidad: servidor == null ? null : ComunidadEnLinea(servidor),
      abrirSala:
          enlaceLocal ??
          (servidor == null
              ? null
              : (codigo) => EnlaceEnLinea.abrir(servidor, codigo)),
    ),
  );
}

class HipbotApp extends StatelessWidget {
  const HipbotApp({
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

  /// Es null si no hay servidor: la app no la muestra.
  final Comunidad? comunidad;

  /// Conecta a dos personas para un duelo. También es null sin servidor.
  final AbrirEnlace? abrirSala;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hipbot',
    debugShowCheckedModeBanner: false,
    theme: crearTema(Color(Rival.hipbot.escenario)),
    home: Inicio(
      cerebro: cerebro,
      perfil: perfil,
      voz: voz,
      comunidad: comunidad,
      abrirSala: abrirSala,
    ),
  );
}
