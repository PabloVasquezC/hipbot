import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cerebro/cerebro.dart';
import 'pantallas/batalla.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final lexico = await rootBundle.loadString('assets/lexico.json');
  runApp(HipbotApp(cerebro: Cerebro(lexico)));
}

class HipbotApp extends StatelessWidget {
  const HipbotApp({super.key, required this.cerebro});

  final Cerebro cerebro;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hipbot',
    debugShowCheckedModeBanner: false,
    theme: crearTema(Brightness.light),
    darkTheme: crearTema(Brightness.dark),
    home: Batalla(cerebro: cerebro),
  );
}
