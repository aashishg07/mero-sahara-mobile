import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/assistant/assistant_shell.dart';
import 'features/auth/auth_screens.dart';
import 'features/customer/customer_shell.dart';
import 'features/parent/parent_shell.dart';
import 'features/common/common_screens.dart' show openRelated;
import 'src/core/mero_sahara.dart';
import 'src/core/push.dart';
import 'src/models/models.dart';
import 'src/ui/kit.dart';
import 'src/ui/splash.dart';
import 'src/ui/theme.dart';

class MeroSaharaApp extends StatefulWidget {
  const MeroSaharaApp({super.key, required this.baseUrl});
  final String baseUrl;
  @override
  State<MeroSaharaApp> createState() => _MeroSaharaAppState();
}

class _MeroSaharaAppState extends State<MeroSaharaApp> {
  late final MeroSahara app = MeroSahara(baseUrl: widget.baseUrl)..boot();
  final _nav = GlobalKey<NavigatorState>();
  bool _splashDone = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    // Tapping a push notification opens the related request / task / invoice.
    Push.onOpen = (type, id) {
      final ctx = _nav.currentContext;
      if (ctx == null || app.account == null) return;
      openRelated(ctx, AppNotification({'related_object_type': type, 'related_object_id': id}));
      app.refreshUnread();
    };
    // Show the animated splash for at least this long, even if boot is faster.
    _splashTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        app: app,
        child: ListenableBuilder(
          listenable: app,
          builder: (context, _) => MaterialApp(
            navigatorKey: _nav,
            title: 'Mero Sahara',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            locale: Locale(app.lang == 'ne' ? 'ne' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ne')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOut,
              // The outgoing splash stays fully opaque while the next screen
              // fades in over it. Cross-fading two translucent screens lets the
              // dark window behind show through as a grey flash.
              transitionBuilder: (child, animation) =>
                  child.key == const ValueKey('splash')
                      ? child
                      : FadeTransition(opacity: animation, child: child),
              child: KeyedSubtree(
                key: ValueKey(_showSplash ? 'splash' : 'main'),
                child: _showSplash ? const AppSplash() : _home(),
              ),
            ),
          ),
        ),
      );

  bool get _showSplash => app.booting || !_splashDone;

  Widget _home() {
    final a = app.account;
    if (a == null) return const WelcomeScreen();
    return switch (a.userType) {
      'customer' => const CustomerShell(),
      'parent' => const ParentShell(),
      'assistant' => const AssistantShell(),
      _ => const UseWebScreen(),
    };
  }
}

class UseWebScreen extends StatelessWidget {
  const UseWebScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Please use the web dashboard.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18)),
                  const SizedBox(height: 24),
                  OutlinedButton(
                      onPressed: context.app.logout, child: const Text('Log out')),
                ]),
          ),
        ),
      );
}
