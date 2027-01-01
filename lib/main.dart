import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cerebro/cerebro.dart';
import 'comunidad/comunidad.dart';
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
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  /// Es null si no hay servidor: la app no la muestra.
  final Comunidad? comunidad;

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
    ),
  );
}
