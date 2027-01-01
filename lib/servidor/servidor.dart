/// La conexión con el servidor de la app, que guarda las cuentas y lo que se
/// comparte. La usan la comunidad y todo lo que junte a más de una persona.
library;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// El proyecto de Supabase. Los dos datos son públicos: viajan en la app, y lo
/// que cada uno puede hacer lo deciden las reglas de `supabase/migrations`.
const _direccion = String.fromEnvironment(
  'SERVIDOR',
  defaultValue: 'https://rkojfnlforhooqhsynaa.supabase.co',
);
const _clave = String.fromEnvironment(
  'CLAVE_PUBLICA',
  defaultValue: 'sb_publishable_xY7pobW7rjgpl5meW2qR-g_KCmCACck',
);

/// Abre la conexión, o devuelve null si no se pudo abrir o si la app se compiló
/// con `--dart-define=SERVIDOR=`, sin servidor: lo demás funciona igual.
Future<SupabaseClient?> abrirServidor() async {
  if (_direccion.isEmpty || _clave.isEmpty) return null;
  try {
    final servidor = await Supabase.initialize(
      url: _direccion,
      publishableKey: _clave,
    );
    return servidor.client;
  } catch (e) {
    debugPrint('No se abrió el servidor: $e');
    return null;
  }
}

/// Abre una cuenta sin pedir datos, o sigue con la que ya tiene el dispositivo.
/// Más adelante se le puede sumar Google sin perder lo publicado.
Future<void> abrirCuenta(SupabaseClient servidor) async {
  if (servidor.auth.currentSession == null) {
    await servidor.auth.signInAnonymously();
  }
}
