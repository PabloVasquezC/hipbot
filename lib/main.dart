import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cerebro/cerebro.dart';
import 'pantallas/inicio.dart';
import 'perfil/perfil.dart';
import 'tema.dart';
import 'voz/voz.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (lexico, perfil) = await (
    rootBundle.loadString('assets/lexico.json'),
    Perfil.abrir(),
  ).wait;
  runApp(HipbotApp(cerebro: Cerebro(lexico), perfil: perfil, voz: Voz()));
}

class HipbotApp extends StatelessWidget {
  const HipbotApp({
    super.key,
    required this.cerebro,
    required this.perfil,
    required this.voz,
  });

  final Cerebro cerebro;
  final Perfil perfil;
  final Voz voz;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hipbot',
    debugShowCheckedModeBanner: false,
    theme: crearTema(Brightness.light),
    darkTheme: crearTema(Brightness.dark),
    home: Inicio(cerebro: cerebro, perfil: perfil, voz: voz),
  );
}
