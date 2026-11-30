import 'package:flutter/material.dart';

import 'app.dart';
import 'src/core/push.dart';

// localhost reaches the dev backend on a USB device via `adb reverse tcp:8000 tcp:8000`.
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://localhost:8000');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Push.init();
  runApp(const MeroSaharaApp(baseUrl: apiBase));
}
