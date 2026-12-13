import 'package:flutter/material.dart';

import 'app.dart';
import 'src/core/push.dart';

// Production backend. Override for local dev: --dart-define=API_BASE=http://localhost:8000 (with `adb reverse tcp:8000 tcp:8000`).
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://merosahara.duckdns.org');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Push.init();
  runApp(const MeroSaharaApp(baseUrl: apiBase));
}
