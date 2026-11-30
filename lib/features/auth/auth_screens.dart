import 'dart:io';

import 'package:flutter/material.dart';

import '../../src/core/api_client.dart';
import '../../src/ui/assistant_work_fields.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/splash.dart';

const _codes = ['+977', '+1', '+44', '+61', '+91', '+971', '+974', '+966', '+60', '+81'];

/// Country-code picker (default +977) + number. Read [value] for E.164.
class PhoneField extends StatefulWidget {
  const PhoneField({super.key, required this.controller, this.label = 'Phone'});
  final PhoneController controller;
  final String label;
  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class PhoneController extends TextEditingController {
  String code = '+977';
  String get e164 {
    final d = text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
    return d.isEmpty ? '' : '$code$d';
  }
}

class _PhoneFieldState extends State<PhoneField> {
  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(
          width: 104,
          child: DropdownButtonFormField<String>(
            initialValue: widget.controller.code,
            items: [
              for (final c in _codes) DropdownMenuItem(value: c, child: Text(c))
            ],
            onChanged: (v) => setState(() => widget.controller.code = v!),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            controller: widget.controller,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: widget.label),
          ),
        ),
      ]);
}

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 24),
              ...children,
            ],
          ),
        ),
      );
}

/// Continues straight from the splash: same stacked logo, same starting
/// position, then it glides up and the actions fade in beneath it.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  static bool _played = false; // intro only on the first show after launch
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _move = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
  // Vertical offset (dp) of the emblem's centre from the screen centre.
  static const double _endDy = -167;
  late final Animation<double> _dy = Tween(begin: 0.0, end: _endDy).animate(_move);
  late final Animation<double> _actions =
      CurvedAnimation(parent: _c, curve: const Interval(0.45, 1.0, curve: Curves.easeOut));
  late final Animation<Offset> _actionsRise = Tween(begin: const Offset(0, 0.12), end: Offset.zero)
      .animate(CurvedAnimation(parent: _c, curve: const Interval(0.45, 1.0, curve: Curves.easeOutCubic)));

  @override
  void initState() {
    super.initState();
    if (WelcomeScreen._played) {
      _c.value = 1;
    } else {
      WelcomeScreen._played = true;
      // Wait for the splash -> welcome swap to finish (the two frames are identical).
      Future.delayed(const Duration(milliseconds: 260), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Stack(children: [
              Center(
                child: Transform.translate(
                  offset: Offset(0, _dy.value),
                  child: Image.asset('assets/icon/splash.png',
                      width: 288, height: 288, semanticLabel: 'Mero Sahara'),
                ),
              ),
              Center(
                child: Transform.translate(
                  offset: Offset(0, _dy.value + kWordmarkDy),
                  child: Image.asset('assets/images/wordmark.png', width: 210),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: FadeTransition(
                    opacity: _actions,
                    child: SlideTransition(
                      position: _actionsRise,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          FilledButton(
                              onPressed: () => context.push(const LoginScreen()),
                              child: const Text('Log in')),
                          const SizedBox(height: 12),
                          OutlinedButton(
                              onPressed: () => context.push(const SignupScreen()),
                              child: const Text('Create account')),
                          const SizedBox(height: 4),
                          TextButton(
                              onPressed: () => context.push(const ParentLoginScreen()),
                              child: const Text('Parent sign in')),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final id = TextEditingController(), pw = TextEditingController();
  bool hide = true;

  Future<void> _login() async {
    final a = await guard(context, () => context.app.auth.login(
        id.text.trim(), pw.text,
        deviceName: Platform.localHostname,
        platform: Platform.isIOS ? 'ios' : 'android'));
    if (a != null && mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      context.app.setAccount(a);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(title: 'Log in', children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Image.asset('assets/images/logo.png',
                width: 200, semanticLabel: 'Mero Sahara'),
          ),
        ),
        TextField(
            controller: id,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(labelText: 'Email or phone (+977…)')),
        const SizedBox(height: 16),
        TextField(
          controller: pw,
          obscureText: hide,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Password',
            suffixIcon: IconButton(
              tooltip: hide ? 'Show password' : 'Hide password',
              icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => hide = !hide),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
              onPressed: () => context.push(const ForgotPasswordScreen()),
              child: const Text('Forgot password?')),
        ),
        const SizedBox(height: 8),
        BusyButton(label: 'Log in', onPressed: _login),
      ]);
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  String type = 'customer';
  int step = 0; // assistants only: 0 = account, 1 = "Your work"
  final name = TextEditingController(), pw = TextEditingController();
  final email = TextEditingController();
  final phone = PhoneController();
  final qualifications = TextEditingController(), years = TextEditingController();
  List<String> tags = const [];
  Map<String, List<String>> fieldErrors = const {};
  bool showLocalErrors = false;

  static const _step0Keys = {'full_name', 'phone_number', 'email', 'password'};

  Future<void> _go() async {
    final p = phone.e164;
    final e = email.text.trim();
    if (e.isEmpty && p.isEmpty) {
      context.toast('Enter an email or a phone number');
      return;
    }
    if (type == 'assistant' && step == 0) {
      setState(() => step = 1);
      return;
    }
    final isAssistant = type == 'assistant';
    if (isAssistant && (qualifications.text.trim().isEmpty || tags.isEmpty)) {
      setState(() => showLocalErrors = true);
      return;
    }
    try {
      final a = await context.app.auth.signup(
        userType: type,
        fullName: name.text.trim(),
        password: pw.text,
        phoneNumber: p.isEmpty ? null : p,
        email: e.isEmpty ? null : e,
        qualifications: isAssistant ? qualifications.text.trim() : null,
        yearsOfExperience: isAssistant ? parseYears(years.text) : null,
        specialties: isAssistant ? tags : null,
      );
      if (!mounted) return;
      // Signed in already; the OTP screen gates verification.
      context.app.setAccount(a);
      Navigator.of(context).popUntil((r) => r.isFirst);
      context.push(OtpScreen(identifier: e.isNotEmpty ? e : p));
    } on ApiError catch (err) {
      if (!mounted) return;
      if (err.status == 400 && err.fieldErrors.isNotEmpty) {
        setState(() {
          fieldErrors = err.fieldErrors;
          if (err.fieldErrors.keys.any(_step0Keys.contains)) step = 0;
        });
        if (err.fieldErrors.keys.any(_step0Keys.contains)) context.toast(err.message);
      } else {
        context.toast(err.message); // incl. 409 duplicate phone/email
      }
    }
  }

  @override
  void dispose() {
    for (final c in [name, pw, email, phone, qualifications, years]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (type == 'assistant' && step == 1) {
      return AuthScaffold(title: 'Your work', children: [
        AssistantWorkFields(
          qualifications: qualifications,
          years: years,
          initialTags: tags,
          tags: tags,
          errors: fieldErrors,
          showLocalErrors: showLocalErrors,
          onTags: (t) => setState(() => tags = t),
        ),
        const SizedBox(height: 24),
        BusyButton(label: 'Create account', onPressed: _go),
        TextButton(
            onPressed: () => setState(() => step = 0), child: const Text('Back')),
      ]);
    }
    String? err(String k) => fieldErrors[k]?.first;
    return AuthScaffold(title: 'Create account', children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'customer', label: Text('Family')),
            ButtonSegment(value: 'assistant', label: Text('Assistant')),
          ],
          selected: {type},
          onSelectionChanged: (s) => setState(() => type = s.first),
        ),
        const SizedBox(height: 20),
        TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Full name', errorText: err('full_name'))),
        const SizedBox(height: 16),
        TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: 'Email', errorText: err('email'))),
        const SizedBox(height: 16),
        PhoneField(controller: phone, label: 'Phone (optional)'),
        if (err('phone_number') != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(err('phone_number')!,
                style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
          ),
        const SizedBox(height: 16),
        TextField(
            controller: pw,
            obscureText: true,
            decoration: InputDecoration(
                labelText: 'Password (8+ characters)', errorText: err('password'))),
        const SizedBox(height: 24),
        BusyButton(label: type == 'assistant' ? 'Next' : 'Continue', onPressed: _go),
      ]);
  }
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.identifier, this.onVerified});
  final String identifier;
  final VoidCallback? onVerified;
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final code = TextEditingController();

  Future<void> _verify() async {
    final ok = await guard(context,
        () async { await context.app.auth.verifyContact(widget.identifier, code.text.trim()); return true; });
    if (ok == true && mounted) {
      await guard(context, context.app.refreshAccount);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(title: 'Enter code', children: [
        Text(widget.identifier, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofocus: true,
          style: const TextStyle(fontSize: 24, letterSpacing: 8),
          textAlign: TextAlign.center,
          decoration: const InputDecoration(counterText: ''),
        ),
        const SizedBox(height: 8),
        BusyButton(label: 'Verify', onPressed: _verify),
        Center(
          child: ResendTimer(
              onResend: () async { await guard(context, () => context.app.auth.sendOtp(widget.identifier, 'verify')); }),
        ),
      ]);
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final id = TextEditingController(), code = TextEditingController(), pw = TextEditingController();
  bool sent = false;

  Future<void> _send() async {
    final ok = await guard(context, () async { await context.app.auth.requestPasswordReset(id.text.trim()); return true; });
    if (ok == true) setState(() => sent = true);
  }

  Future<void> _reset() async {
    final ok = await guard(context, () async { await context.app.auth.resetPassword(id.text.trim(), code.text.trim(), pw.text); return true; });
    if (ok == true && mounted) {
      context.toast('Password updated');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(title: 'Reset password', children: [
        TextField(
            controller: id,
            enabled: !sent,
            decoration: const InputDecoration(labelText: 'Email or phone (+977…)')),
        const SizedBox(height: 16),
        if (!sent) BusyButton(label: 'Send code', onPressed: _send),
        if (sent) ...[
          TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Code', counterText: '')),
          const SizedBox(height: 16),
          TextField(
              controller: pw,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password')),
          const SizedBox(height: 16),
          BusyButton(label: 'Update password', onPressed: _reset),
          Center(child: ResendTimer(onResend: _send)),
        ],
      ]);
}

/// Parent sign-in: phone + code. First-time users activate (optionally set a password).
class ParentLoginScreen extends StatefulWidget {
  const ParentLoginScreen({super.key});
  @override
  State<ParentLoginScreen> createState() => _ParentLoginScreenState();
}

class _ParentLoginScreenState extends State<ParentLoginScreen> {
  final phone = PhoneController(), code = TextEditingController(), pw = TextEditingController();
  bool sent = false, first = false;

  Future<void> _send() async {
    final ok = await guard(context, () async { await context.app.auth.sendOtp(phone.e164, 'login'); return true; });
    if (ok == true) setState(() => sent = true);
  }

  Future<void> _go() async {
    final a = await guard(context, () => first
        ? context.app.auth.activateParent(phone.e164, code.text.trim(), password: pw.text)
        : context.app.auth.loginWithOtp(phone.e164, code.text.trim()));
    if (a != null && mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      context.app.setAccount(a);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(title: 'Sign in', children: [
        if (!sent) ...[
          PhoneField(controller: phone),
          const SizedBox(height: 16),
          BusyButton(label: 'Send code', onPressed: _send),
        ] else ...[
          TextField(
            controller: code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofocus: true,
            style: const TextStyle(fontSize: 28, letterSpacing: 8),
            textAlign: TextAlign.center,
            decoration: const InputDecoration(counterText: ''),
          ),
          if (first) ...[
            const SizedBox(height: 8),
            TextField(
                controller: pw,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password (optional)')),
          ],
          const SizedBox(height: 16),
          BusyButton(label: 'Continue', onPressed: _go),
          Center(child: ResendTimer(onResend: _send)),
          Center(
            child: TextButton(
                onPressed: () => setState(() => first = !first),
                child: Text(first ? 'I have signed in before' : 'First time here')),
          ),
        ],
      ]);
}

String errorText(Object e) => e is ApiError ? e.message : 'Something went wrong.';
