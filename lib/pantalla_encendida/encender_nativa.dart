import 'package:wakelock_plus/wakelock_plus.dart';

/// Impide que el teléfono apague la pantalla, o lo vuelve a permitir.
Future<void> encender(bool si) => WakelockPlus.toggle(enable: si);
