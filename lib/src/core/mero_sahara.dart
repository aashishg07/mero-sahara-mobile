import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/models.dart';
import '../repos/repos.dart';
import 'api_client.dart';
import 'push.dart';

/// App facade + session. Everything hangs off this object.
class MeroSahara extends ChangeNotifier {
  MeroSahara({required String baseUrl}) {
    tokens = TokenStore();
    api = ApiClient(baseUrl: baseUrl, tokens: tokens, onLoggedOut: _expired);
    auth = AuthRepository(api);
    families = FamiliesRepository(api);
    requests = RequestsRepository(api);
    tasks = TasksRepository(api);
    billing = BillingRepository(api);
    assistant = AssistantRepository(api);
    common = CommonRepository(api);
  }

  late final TokenStore tokens;
  late final ApiClient api;
  late final AuthRepository auth;
  late final FamiliesRepository families;
  late final RequestsRepository requests;
  late final TasksRepository tasks;
  late final BillingRepository billing;
  late final AssistantRepository assistant;
  late final CommonRepository common;

  Account? account;
  bool booting = true;

  /// Unread alerts, shown as a badge on the Alerts tab. Polled while signed in
  /// and refreshed when the app comes back to the foreground.
  final unread = ValueNotifier<int>(0);
  Timer? _unreadTimer;
  AppLifecycleListener? _lifecycle;

  Future<void> refreshUnread() async {
    if (account == null) return;
    try {
      final page = await common.notifications(unreadOnly: true);
      unread.value = (page.extra['unread_count'] as num?)?.toInt() ?? page.count;
    } on ApiError {
      // offline or signed out — keep the last value
    }
  }

  void _watchUnread() {
    _unreadTimer?.cancel();
    if (account == null) {
      unread.value = 0;
      return;
    }
    Push.onForegroundMessage = refreshUnread;
    Push.register(api);
    refreshUnread();
    _unreadTimer = Timer.periodic(const Duration(seconds: 30), (_) => refreshUnread());
    _lifecycle ??= AppLifecycleListener(onResume: refreshUnread);
  }
  final textScale = ValueNotifier<double>(1.0); // parent "text size"

  String get lang => account?.language ?? 'en';

  Future<void> boot() async {
    await tokens.load();
    if (tokens.hasTokens) {
      try {
        account = await auth.me();
      } on ApiError {
        await tokens.clear();
      }
    }
    booting = false;
    _watchUnread();
    notifyListeners();
  }

  void setAccount(Account a) {
    account = a;
    _watchUnread();
    notifyListeners();
  }

  Future<void> refreshAccount() async => setAccount(await auth.me());

  Future<void> logout() async {
    await Push.unregister(api);
    await auth.logout();
    account = null;
    _watchUnread();
    notifyListeners();
  }

  void _expired() {
    account = null;
    _watchUnread();
    notifyListeners();
  }
}
