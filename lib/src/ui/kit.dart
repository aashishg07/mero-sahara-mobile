import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/mero_sahara.dart';
import 'theme.dart';

/// Gives any widget access to the app facade.
class AppScope extends InheritedNotifier<MeroSahara> {
  const AppScope({super.key, required MeroSahara app, required super.child})
      : super(notifier: app);
  static MeroSahara of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppCtx on BuildContext {
  MeroSahara get app => AppScope.of(this);
  void toast(String m) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));
  Future<T?> push<T>(Widget w) =>
      Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => w));
}

/// Runs [f]; on [ApiError] shows its message. Returns null on failure.
Future<T?> guard<T>(BuildContext c, Future<T> Function() f) async {
  try {
    return await f();
  } on ApiError catch (e) {
    if (c.mounted) c.toast(e.message);
    return null;
  }
}

// ---- formatting (display only; the server owns every number) ----
String money(String? v) {
  if (v == null) return '—';
  final d = double.tryParse(v);
  if (d == null) return v;
  return NumberFormat.currency(locale: 'en_IN', symbol: 'NPR ', decimalDigits: d == d.roundToDouble() ? 0 : 2)
      .format(d);
}

String fmtDate(DateTime? d) =>
    d == null ? '' : DateFormat.MMMd().add_jm().format(d.toLocal());

String fmtDay(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? (iso ?? '') : DateFormat.yMMMd().format(d);
}

Future<void> callPhone(String? p) async {
  if (p == null || p.isEmpty) return;
  await launchUrl(Uri(scheme: 'tel', path: p));
}

Future<void> openMaps(String? address) async {
  if (address == null || address.isEmpty) return;
  await launchUrl(
      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': address}),
      mode: LaunchMode.externalApplication);
}

// ---- status chip ----
const _labels = {
  'in_progress': 'In progress',
  'awaiting_completion_review': 'In review',
  'clarification_required': 'Needs info',
  'converted_to_task': 'Scheduled',
};

Color _statusColor(String s) {
  if (const {'completed', 'paid', 'succeeded', 'confirmed', 'approved', 'verified'}
      .contains(s)) {
    return C.ok;
  }
  if (const {'cancelled', 'rejected', 'failed', 'overdue', 'disputed', 'refunded'}
      .contains(s)) {
    return C.danger;
  }
  if (const {'clarification_required', 'awaiting_approval', 'quotation_prepared',
    'awaiting_confirmation', 'payment_pending', 'partially_paid', 'pending'}.contains(s)) {
    return C.warn;
  }
  return C.primary;
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final label = _labels[status] ??
        (status.isEmpty
            ? ''
            : status[0].toUpperCase() + status.substring(1).replaceAll('_', ' '));
    final col = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: col.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(color: col, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

// ---- async ----
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _f = widget.load();

  Future<void> _reload() {
    final f = widget.load();
    setState(() {
      _f = f;
    });
    return f.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            final e = s.error;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(e is ApiError ? e.message : 'Something went wrong.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(140, 48)),
                      onPressed: _reload,
                      child: const Text('Retry')),
                ]),
              ),
            );
          }
          return RefreshIndicator(
              onRefresh: _reload,
              child: widget.builder(c, s.data as T, _reload));
        },
      );
}

/// Scrollable list that always supports pull-to-refresh.
class Pad extends StatelessWidget {
  const Pad({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children,
      );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Center(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Row(children: [
          Expanded(
              child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          if (trailing != null) trailing!,
        ]),
      );
}

/// A tappable row: the default list element. Avoids a card per item.
class Row2 extends StatelessWidget {
  const Row2({super.key, required this.title, this.subtitle, this.trailing, this.onTap});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: C.line))),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!,
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                  ]),
            ),
            if (trailing != null) trailing!,
            if (onTap != null && trailing == null)
              const Icon(Icons.chevron_right, color: C.muted),
          ]),
        ),
      );
}

/// Selected / grouped surface used sparingly.
class Soft extends StatelessWidget {
  const Soft({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: C.rose,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );
}

class KV extends StatelessWidget {
  const KV(this.k, this.v, {super.key, this.bold = false});
  final String k;
  final String? v;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    if (v == null || v!.isEmpty) return const SizedBox.shrink();
    final st = TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: Text(k, style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(width: 12),
        Flexible(child: Text(v!, style: st, textAlign: TextAlign.right)),
      ]),
    );
  }
}

/// Button that disables itself while its async action runs (stops double taps).
class BusyButton extends StatefulWidget {
  const BusyButton(
      {super.key, required this.label, required this.onPressed, this.outlined = false, this.danger = false});
  final String label;
  final Future<void> Function()? onPressed;
  final bool outlined, danger;
  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;
  Future<void> _go() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cb = (widget.onPressed == null || _busy) ? null : _go;
    final child = _busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: C.muted))
        : Text(widget.label);
    if (widget.outlined) {
      return OutlinedButton(
          style: widget.danger
              ? OutlinedButton.styleFrom(
                  foregroundColor: C.danger,
                  side: const BorderSide(color: C.danger))
              : null,
          onPressed: cb,
          child: child);
    }
    return FilledButton(onPressed: cb, child: child);
  }
}

Future<String?> askText(BuildContext c, String title,
    {String action = 'Send', bool required = true}) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, maxLines: 3),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
            onPressed: () {
              final t = ctl.text.trim();
              if (required && t.isEmpty) return;
              Navigator.pop(ctx, t);
            },
            child: Text(action)),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String text, {String yes = 'Yes'}) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

/// OTP resend countdown (60 s cooldown).
class ResendTimer extends StatefulWidget {
  const ResendTimer({super.key, required this.onResend});
  final Future<void> Function() onResend;
  @override
  State<ResendTimer> createState() => _ResendTimerState();
}

class _ResendTimerState extends State<ResendTimer> {
  int _left = 60;
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _left = 60;
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) t.cancel();
      if (mounted) setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: _left > 0
            ? null
            : () async {
                await widget.onResend();
                if (mounted) setState(_start);
              },
        child: Text(_left > 0 ? 'Resend in ${_left}s' : 'Resend code'),
      );
}

/// Mandatory emergency copy: verbatim server text + call button.
class EmergencyDisclaimer extends StatelessWidget {
  const EmergencyDisclaimer({super.key, required this.text, this.number});
  final String text;
  final String? number; // confirm with operations before release
  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Soft(child: Text(text)),
            if (number != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => callPhone(number),
                icon: const Icon(Icons.phone),
                label: const Text('Call emergency services'),
              ),
            ],
          ]);
}
