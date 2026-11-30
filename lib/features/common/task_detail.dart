import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../src/core/api_client.dart';
import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../customer/billing_screens.dart';
import 'emergency_screen.dart';
import 'trip_tracking.dart';

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final String taskId;

  @override
  Widget build(BuildContext context) {
    final role = context.app.account?.userType;
    return Scaffold(
      appBar: AppBar(),
      body: AsyncView<List<Object>>(
        load: () async => [
          await context.app.tasks.get(taskId),
          await context.app.tasks.events(taskId),
        ],
        builder: (c, d, reload) {
          final t = d[0] as Task;
          final events = d[1] as List<J>;
          return Pad(children: [
            Row(children: [
              Expanded(
                  child: Text(t.title,
                      style: Theme.of(c).textTheme.headlineSmall)),
              StatusChip(t.status),
            ]),
            const SizedBox(height: 12),
            if (t.parentName != null) KV('For', t.parentName),
            KV('When', t.scheduledAt != null ? fmtDate(t.scheduledAt) : fmtDay(t.scheduledDate)),
            if (role == 'assistant') ..._assistantInfo(c, t),
            if (t.assistantInfo != null && role != 'assistant') ..._assistant(c, t),
            if (t.workingHours != null)
              KV('Hours', '${t.workingHours!['status'] ?? ''}'.replaceAll('_', ' ')),
            const SizedBox(height: 16),
            if (role == 'assistant')
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AssistantTaskActions(task: t, onChanged: (_) => reload()),
                if (!t.isTerminal)
                  TextButton(
                      onPressed: () => c.push(EmergencyScreen(taskId: t.id)),
                      child: const Text('Emergency', style: TextStyle(color: C.danger))),
              ])
            else
              _FamilyActions(task: t, onChanged: reload),
            if (events.isNotEmpty) ...[
              const SectionTitle('Timeline'),
              for (final e in events)
                Row2(
                    title: '${e['event_type'] ?? ''}'.replaceAll('_', ' '),
                    subtitle: fmtDate(DateTime.tryParse('${e['created_at'] ?? ''}'))),
            ],
          ]);
        },
      ),
    );
  }

  List<Widget> _assistant(BuildContext c, Task t) {
    final a = t.assistantInfo!;
    final phone = a['phone_number']?.toString() ?? a['phone']?.toString();
    final tags = tagsOf(a);
    final yrs = a['years_of_experience'];
    final quals = a['qualifications']?.toString() ?? '';
    return [
      KV('Assistant', '${a['full_name'] ?? a['name'] ?? ''}'),
      if (yrs != null || tags.isNotEmpty)
        InkWell(
          onTap: quals.isEmpty
              ? null
              : () => showModalBottomSheet<void>(
                    context: c,
                    showDragHandle: true,
                    isScrollControlled: true,
                    builder: (ctx) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: SingleChildScrollView(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Qualifications',
                                    style: Theme.of(ctx).textTheme.titleMedium),
                                const SizedBox(height: 8),
                                Text(quals),
                              ]),
                        ),
                      ),
                    ),
                  ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (yrs != null) Text('$yrs yrs experience'),
              for (final t in tags.take(3)) Chip(label: Text(t), visualDensity: VisualDensity.compact),
              if (quals.isNotEmpty) const Icon(Icons.info_outline, size: 18),
            ]),
          ),
        ),
      if (phone != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: () => callPhone(phone),
              icon: const Icon(Icons.phone),
              label: Text(phone)),
        ),
    ];
  }

  List<Widget> _assistantInfo(BuildContext c, Task t) => [
        if (t.description != null) ...[
          const SectionTitle('Job'),
          Text(t.description!),
        ],
        KV('Address', t.parentAddress),
        KV('Accessibility', t.accessibilityNeeds),
        KV('Notes', t.assistanceNotes),
        Row(children: [
          if (t.parentPhone != null)
            TextButton.icon(
                onPressed: () => callPhone(t.parentPhone),
                icon: const Icon(Icons.phone),
                label: const Text('Call')),
          if (t.parentAddress != null)
            TextButton.icon(
                onPressed: () => openMaps(t.parentAddress),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Maps')),
        ]),
        for (final ec in t.emergencyContacts)
          Row2(
              title: '${ec['name'] ?? ec['full_name'] ?? ''}',
              subtitle: '${ec['relationship'] ?? ''}',
              trailing: IconButton(
                  tooltip: 'Call',
                  onPressed: () => callPhone('${ec['phone_number'] ?? ec['phone'] ?? ''}'),
                  icon: const Icon(Icons.phone, color: C.primary))),
      ];
}

class _FamilyActions extends StatelessWidget {
  const _FamilyActions({required this.task, required this.onChanged});
  final Task task;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final isParent = app.account?.userType == 'parent';
    final t = task;
    Future<void> run(Future<Object?> Function() f) async {
      await guard(context, f);
      await onChanged();
    }

    final preStart = const {'awaiting_assignment', 'assigned', 'accepted', 'scheduled'}.contains(t.status);
    final waiting = const {'accepted', 'scheduled'}.contains(t.status) && t.arrivedAt == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (t.onTheWay) ...[
        BusyButton(
          label: 'Track assistant live',
          onPressed: () async {
            await context.push(TrackAssistantScreen(taskId: t.id));
            await onChanged();
          },
        ),
        const SizedBox(height: 8),
      ] else if (waiting)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Soft(
            child: Text('You can follow the assistant on a map once they start their trip. '
                'We will remind you 1 hour, 30 minutes and 10 minutes before.'),
          ),
        ),
      if (isParent && t.arrivedAt != null && !t.isTerminal && t.status != 'awaiting_completion_review')
        BusyButton(label: 'Confirm arrival', onPressed: () => run(() => app.tasks.confirmArrival(t.id))),
      if (t.status == 'awaiting_completion_review')
        BusyButton(label: 'Confirm completion', onPressed: () => run(() => app.tasks.confirmCompletion(t.id))),
      if (t.workingHoursStatus == 'awaiting_confirmation') ...[
        const SizedBox(height: 8),
        BusyButton(label: 'Confirm hours', onPressed: () => run(() => app.tasks.confirmHours(t.id))),
      ],
      if (t.invoiceId != null && !isParent) ...[
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () => context.push(InvoiceDetailScreen(invoiceId: t.invoiceId!)),
            child: const Text('View invoice')),
      ],
      if (t.status == 'completed' && !isParent) ...[
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => _review(context), child: const Text('Rate')),
      ],
      if (preStart) ...[
        const SizedBox(height: 8),
        BusyButton(
            label: 'Cancel task',
            outlined: true,
            danger: true,
            onPressed: () async {
              final r = await askText(context, 'Reason', action: 'Cancel task');
              if (r != null) await run(() => app.tasks.cancel(t.id, reason: r));
            }),
      ],
      if (t.status == 'awaiting_completion_review' && !isParent)
        TextButton(
            onPressed: () async {
              final r = await askText(context, 'What went wrong?');
              if (r != null) await run(() => app.tasks.dispute(t.id, r));
            },
            child: const Text('Report a problem')),
      if (!isParent && !t.isTerminal)
        TextButton(
            onPressed: () => context.push(EmergencyScreen(parentId: t.parentId)),
            child: const Text('Emergency', style: TextStyle(color: C.danger))),
    ]);
  }

  Future<void> _review(BuildContext context) async {
    int rating = 5;
    final fb = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Rate'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i',
                  onPressed: () => set(() => rating = i),
                  icon: Icon(i <= rating ? Icons.star : Icons.star_border, color: C.gold, size: 32),
                ),
            ]),
            TextField(controller: fb, maxLines: 3, decoration: const InputDecoration(labelText: 'Feedback')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      final r = await guard(context, () => context.app.tasks.review(task.id, rating: rating, feedback: fb.text.trim()));
      if (r != null && context.mounted) context.toast('Thank you');
    }
  }
}

// ---------------------------------------------------------------------------
// Assistant buttons: a pure function of task.status. Time is server-side.
// ---------------------------------------------------------------------------
bool? _locationConsent; // asked once per session; never background tracking

Future<({double? lat, double? lng})> _maybeLocation(BuildContext c) async {
  _locationConsent ??= await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('Share your location?'),
      content: const Text('Our operations team sees it when you arrive, start or finish. '
          'During a trip the family can also follow you until you arrive.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No thanks')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Share')),
      ],
    ),
  );
  if (_locationConsent != true) return (lat: null, lng: null);
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return (lat: null, lng: null);
    }
    final p = await Geolocator.getCurrentPosition(timeLimit: const Duration(seconds: 10));
    return (lat: p.latitude, lng: p.longitude);
  } catch (_) {
    return (lat: null, lng: null);
  }
}

class AssistantTaskActions extends StatelessWidget {
  const AssistantTaskActions({super.key, required this.task, required this.onChanged});
  final Task task;
  final void Function(Task) onChanged;

  @override
  Widget build(BuildContext context) {
    final repo = context.app.tasks;
    final id = task.id;

    Future<void> act(Future<Task> Function() f) async {
      final t = await guard(context, f);
      onChanged(t ?? task); // on 409 etc. refetch so the screen reflects the world
    }

    Future<void> withLoc(Future<Task> Function(double?, double?) f) async {
      final l = await _maybeLocation(context);
      await act(() => f(l.lat, l.lng));
    }

    Widget b(String label, Future<void> Function() f, {bool outlined = false, bool danger = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: BusyButton(label: label, onPressed: f, outlined: outlined, danger: danger),
        );

    final finish = b('Finish task', () async {
      final report = await askText(context, 'Completion report', action: 'Finish');
      if (report == null || !context.mounted) return;
      final l = await _maybeLocation(context);
      await act(() => repo.complete(id, report: report, lat: l.lat, lng: l.lng));
    });

    final extras = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OutlinedButton(onPressed: () => _evidence(context), child: const Text('Add photo')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => _expense(context), child: const Text('Add expense')),
    ]);

    switch (task.status) {
      case 'assigned':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          b('Accept', () => act(() => repo.acknowledge(id))),
          b('Decline', () async {
            final r = await askText(context, 'Reason', action: 'Decline');
            if (r != null) await act(() => repo.decline(id, r));
          }, outlined: true, danger: true),
        ]);
      case 'accepted':
      case 'scheduled':
        final onTheWay = task.onTheWay;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (task.tripStartedAt == null && task.arrivedAt == null)
            b('Start trip', () async {
              final p = await tripPosition(context);
              if (p == null) return;
              await act(() => repo.startTrip(id, lat: p.latitude, lng: p.longitude));
            }),
          if (onTheWay) TripSharing(taskId: id),
          b('I have arrived', () => withLoc((a, o) => repo.arrive(id, lat: a, lng: o)),
              outlined: !onTheWay),
          b('Start work', () => withLoc((a, o) => repo.start(id, lat: a, lng: o)),
              outlined: task.arrivedAt == null),
          extras,
        ]);
      case 'in_progress':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          b('Take a break', () => act(() => repo.pause(id)), outlined: true),
          extras,
          const SizedBox(height: 8),
          finish,
        ]);
      case 'paused':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          b('Resume', () => act(() => repo.resume(id))),
          extras,
          const SizedBox(height: 8),
          finish,
        ]);
      case 'awaiting_completion_review':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Waiting for review'),
          const SizedBox(height: 8),
          extras,
        ]);
      default:
        return const SizedBox.shrink();
    }
  }

  Future<String?> _pick() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70, maxWidth: 1600);
    return x?.path;
  }

  Future<void> _evidence(BuildContext c) async {
    final path = await _pick();
    if (path == null || !c.mounted) return;
    final r = await guard(c, () => c.app.tasks.uploadEvidence(task.id, path));
    if (r != null && c.mounted) c.toast('Added');
  }

  Future<void> _expense(BuildContext c) async {
    final cats = await guard(c, c.app.tasks.expenseCategories) ?? [];
    if (!c.mounted) return;
    String? cat = cats.isNotEmpty ? '${(cats.first as Map)['id'] ?? (cats.first as Map)['code']}' : null;
    final desc = TextEditingController(), amt = TextEditingController();
    String? receipt;
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Add expense'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (cats.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final e in cats)
                      DropdownMenuItem(
                          value: '${(e as Map)['id'] ?? e['code']}',
                          child: Text('${e['name'] ?? e['label'] ?? e['code']}')),
                  ],
                  onChanged: (v) => set(() => cat = v),
                ),
              const SizedBox(height: 12),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 12),
              TextField(
                  controller: amt,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount (NPR)')),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final p = await _pick();
                  set(() => receipt = p);
                },
                icon: Icon(receipt == null ? Icons.receipt_long_outlined : Icons.check_circle, color: receipt == null ? null : C.ok),
                label: Text(receipt == null ? 'Add receipt' : 'Receipt added'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (ok == true && c.mounted && cat != null) {
      final r = await guard(c, () => c.app.tasks.submitExpense(task.id,
          category: cat!, description: desc.text.trim(), amount: amt.text.trim(), receiptPath: receipt));
      if (r != null && c.mounted) c.toast('Added');
    }
  }
}
