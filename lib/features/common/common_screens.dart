import 'package:flutter/material.dart';

import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../assistant/open_jobs.dart' show OpenJobScreen;
import '../customer/billing_screens.dart';
import '../customer/request_screens.dart';
import 'task_detail.dart';

void openRelated(BuildContext c, AppNotification n) {
  final id = n.relatedId;
  if (id == null || id.isEmpty) return;
  final isAssistant = c.app.account?.userType == 'assistant';
  switch (n.relatedType) {
    case 'ServiceRequest':
      // Assistants see requests only as jobs on the board (new job, price
      // decision, job closed); families open the request itself.
      c.push(isAssistant ? OpenJobScreen(jobId: id) : RequestDetailScreen(requestId: id));
    case 'Task':
      c.push(TaskDetailScreen(taskId: id));
    case 'Invoice':
      c.push(InvoiceDetailScreen(invoiceId: id));
    default:
      break;
  }
}

/// Alerts tab icon with the unread count.
NavigationDestination alertsDestination(BuildContext context) =>
    NavigationDestination(
      icon: AlertsIcon(selected: false),
      selectedIcon: AlertsIcon(selected: true),
      label: 'Alerts',
    );

class AlertsIcon extends StatelessWidget {
  const AlertsIcon({super.key, required this.selected});
  final bool selected;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: context.app.unread,
        builder: (_, n, __) => Badge(
          isLabelVisible: n > 0,
          label: Text(n > 99 ? '99+' : '$n'),
          child: Icon(
              selected ? Icons.notifications : Icons.notifications_outlined),
        ),
      );
}

class NotificationsTab extends StatelessWidget {
  const NotificationsTab({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Alerts')),
        // Reload the list whenever the unread count changes (new alert arrived).
        body: ValueListenableBuilder<int>(
          valueListenable: context.app.unread,
          builder: (context, n, _) => AsyncView(
            key: ValueKey(n),
            load: () => context.app.common.notifications(),
            builder: (c, page, reload) => RefreshIndicator(
              onRefresh: () async {
                await c.app.refreshUnread();
                await reload();
              },
              child: Pad(children: [
                if (page.items.any((n) => !n.read))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        await guard(c, c.app.common.markAllRead);
                        await c.app.refreshUnread();
                      },
                      child: const Text('Mark all read'),
                    ),
                  ),
                if (page.items.isEmpty) const Empty('Nothing yet'),
                for (final n in page.items)
                  Row2(
                    title: n.title,
                    subtitle: n.body,
                    trailing: n.read
                        ? null
                        : const Icon(Icons.circle, size: 10, color: C.primary),
                    onTap: () async {
                      if (!n.read)
                        await guard(c, () => c.app.common.markRead(n.id));
                      if (c.mounted) openRelated(c, n);
                      if (c.mounted) await c.app.refreshUnread();
                    },
                  ),
              ]),
            ),
          ),
        ),
      );
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, this.extra = const []});
  final List<Widget> extra;
  @override
  Widget build(BuildContext context) {
    final a = context.app.account!;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Pad(children: [
        Text(a.fullName, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(a.phone ?? a.email ?? '',
            style: Theme.of(context).textTheme.bodySmall),
        if (!a.isVerified) ...[
          const SizedBox(height: 16),
          Soft(
            onTap: () => context.push(_VerifyPrompt(a: a)),
            child: const Row(children: [
              Expanded(child: Text('Verify your account')),
              Icon(Icons.chevron_right),
            ]),
          ),
        ],
        const SectionTitle('Language'),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'en', label: Text('English')),
            ButtonSegment(value: 'ne', label: Text('नेपाली')),
          ],
          selected: {a.language == 'ne' ? 'ne' : 'en'},
          onSelectionChanged: (s) async {
            final acc = await guard(
                context,
                () =>
                    context.app.auth.updateMe({'preferred_language': s.first}));
            if (acc != null) context.app.setAccount(acc);
          },
        ),
        ...extra,
        const SizedBox(height: 32),
        OutlinedButton(
            onPressed: context.app.logout, child: const Text('Log out')),
      ]),
    );
  }
}

class _VerifyPrompt extends StatelessWidget {
  const _VerifyPrompt({required this.a});
  final Account a;
  @override
  Widget build(BuildContext context) {
    final id = a.phone ?? a.email ?? '';
    return _SendThenOtp(identifier: id);
  }
}

class _SendThenOtp extends StatelessWidget {
  const _SendThenOtp({required this.identifier});
  final String identifier;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Pad(children: [
          Text(identifier),
          const SizedBox(height: 16),
          BusyButton(
            label: 'Send code',
            onPressed: () async {
              final ok = await guard(context, () async {
                await context.app.auth.sendOtp(identifier, 'verify');
                return true;
              });
              if (ok == true && context.mounted) {
                Navigator.pop(context);
                context.push(_OtpEntry(identifier: identifier));
              }
            },
          ),
        ]),
      );
}

class _OtpEntry extends StatefulWidget {
  const _OtpEntry({required this.identifier});
  final String identifier;
  @override
  State<_OtpEntry> createState() => _OtpEntryState();
}

class _OtpEntryState extends State<_OtpEntry> {
  final code = TextEditingController();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Pad(children: [
          TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8),
              decoration: const InputDecoration(counterText: '')),
          BusyButton(
            label: 'Verify',
            onPressed: () async {
              final ok = await guard(context, () async {
                await context.app.auth
                    .verifyContact(widget.identifier, code.text.trim());
                await context.app.refreshAccount();
                return true;
              });
              if (ok == true && context.mounted) Navigator.pop(context);
            },
          ),
          Center(child: ResendTimer(onResend: () async {
            await guard(context,
                () => context.app.auth.sendOtp(widget.identifier, 'verify'));
          })),
        ]),
      );
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = TextEditingController(), m = TextEditingController();
    return Scaffold(
      appBar: AppBar(title: const Text('Support')),
      body: Pad(children: [
        TextField(
            controller: s,
            decoration: const InputDecoration(labelText: 'Subject')),
        const SizedBox(height: 16),
        TextField(
            controller: m,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Message')),
        const SizedBox(height: 16),
        BusyButton(
          label: 'Send',
          onPressed: () async {
            final r = await guard(
                context,
                () => context.app.common.createTicket(
                    subject: s.text.trim(), message: m.text.trim()));
            if (r != null && context.mounted) {
              context.toast('Sent');
              Navigator.pop(context);
            }
          },
        ),
      ]),
    );
  }
}
