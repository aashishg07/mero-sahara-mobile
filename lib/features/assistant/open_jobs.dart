import 'package:flutter/material.dart';

import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../common/task_detail.dart';

String _when(OpenJob j, BuildContext c) {
  final t = j.time;
  final hm = t == null || t.length < 5 ? '' : ' · ${t.substring(0, 5)}';
  final h = j.minutes ~/ 60, m = j.minutes % 60;
  final dur = h == 0 ? '$m min' : (m == 0 ? '$h h' : '$h h $m min');
  return '${fmtDay(j.day)}$hm · $dur';
}

/// Open job board: requests families priced, matched to this assistant.
class OpenJobsList extends StatelessWidget {
  const OpenJobsList({super.key});

  Future<(bool, List<OpenJob>)> _load(BuildContext c) async {
    final p = await c.app.assistant.profile();
    if ('${p['verification_status']}' != 'verified') {
      return (false, <OpenJob>[]);
    }
    return (true, await c.app.assistant.openJobs());
  }

  @override
  Widget build(BuildContext context) => AsyncView<(bool, List<OpenJob>)>(
        load: () => _load(context),
        builder: (c, d, reload) => RefreshIndicator(
          onRefresh: reload,
          child: !d.$1
              ? Pad(children: const [
                  SizedBox(height: 24),
                  Soft(
                    child: Text(
                        'Jobs appear here once your profile is verified. '
                        'Finish and submit your verification on the Home tab.'),
                  ),
                ])
              : Pad(children: [
                  const Text(
                      'Jobs that match your skills, areas and free time. '
                      'Accept the price to get the job, or ask for a little more.',
                      style: TextStyle(color: C.muted)),
                  const SizedBox(height: 12),
                  if (d.$2.isEmpty)
                    const Empty(
                        'No open jobs right now. Pull down to refresh.'),
                  for (final j in d.$2)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          await c.push(OpenJobScreen(jobId: j.id));
                          await reload();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                          child: Text(j.title,
                                              style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight:
                                                      FontWeight.w700))),
                                      const SizedBox(width: 8),
                                      Text(money(j.offeredAmount),
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: C.primary)),
                                    ]),
                                const SizedBox(height: 4),
                                Text(_when(j, c),
                                    style: const TextStyle(color: C.muted)),
                                if ((j.address ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(children: [
                                      const Icon(Icons.place_outlined,
                                          size: 16, color: C.muted),
                                      const SizedBox(width: 4),
                                      Expanded(
                                          child: Text(j.address!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: C.muted))),
                                    ]),
                                  ),
                                if (j.myOffer != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                        'You asked ${money('${j.myOffer!['amount']}')} — waiting for the family',
                                        style: const TextStyle(
                                            color: C.warn,
                                            fontWeight: FontWeight.w600)),
                                  ),
                              ]),
                        ),
                      ),
                    ),
                ]),
        ),
      );
}

class OpenJobScreen extends StatefulWidget {
  const OpenJobScreen({super.key, required this.jobId});
  final String jobId;
  @override
  State<OpenJobScreen> createState() => _OpenJobScreenState();
}

class _OpenJobScreenState extends State<OpenJobScreen> {
  Future<void> _accept(OpenJob j) async {
    if (!await confirm(context,
        'Take this job for ${money(j.offeredAmount)}? You commit to ${_when(j, context)}.',
        yes: 'Take job')) {
      return;
    }
    if (!mounted) return;
    final r = await guard(context, () => context.app.assistant.acceptJob(j.id));
    if (r == null || !mounted) return;
    context.toast('The job is yours');
    final tid = '${r['task_id'] ?? ''}';
    Navigator.of(context).pop();
    if (tid.isNotEmpty) context.push(TaskDetailScreen(taskId: tid));
  }

  Future<void> _counter(OpenJob j, Future<void> Function() reload) async {
    final offered = double.tryParse(j.offeredAmount ?? '') ?? 0;
    final cap = double.tryParse(j.maxCounterAmount ?? '') ?? offered;
    if (cap <= offered) return;
    var value = ((offered + cap) / 2).roundToDouble().clamp(offered + 1, cap);
    final note = TextEditingController();
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(
              24, 0, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Ask for a different price',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    'Family offers ${money(j.offeredAmount)}. You can ask up to ${money(j.maxCounterAmount)}. '
                    'They decide; meanwhile someone else may still take the original price.',
                    style: const TextStyle(color: C.muted)),
                const SizedBox(height: 16),
                Center(
                    child: Text('NPR ${value.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: C.primary))),
                Slider(
                  value: value,
                  min: offered + 1 > cap ? cap : offered + 1,
                  max: cap,
                  divisions: (cap - offered - 1).round().clamp(1, 1000),
                  label: value.toStringAsFixed(0),
                  onChanged: (v) => set(() => value = v.roundToDouble()),
                ),
                TextField(
                  controller: note,
                  maxLength: 300,
                  decoration: const InputDecoration(
                      labelText: 'Why? (optional)',
                      hintText: 'e.g. far from my area, heavy shopping'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(ctx, value),
                  child: const Text('Send to family'),
                ),
              ]),
        ),
      ),
    );
    if (amount == null || !mounted) return;
    final r = await guard(
        context,
        () => context.app.assistant.counterJob(j.id, amount.toStringAsFixed(2),
            note: note.text.trim()));
    if (r != null && mounted) {
      context.toast('Sent. We will tell you when the family decides.');
      await reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Job')),
        body: AsyncView<OpenJob>(
          load: () => context.app.assistant.openJob(widget.jobId),
          builder: (c, j, reload) {
            final mine = j.myOffer;
            final canCounter =
                (double.tryParse(j.maxCounterAmount ?? '') ?? 0) >
                    (double.tryParse(j.offeredAmount ?? '') ?? 0);
            return Pad(children: [
              Text(j.title,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700)),
              if (j.category != null)
                Text(j.category!, style: const TextStyle(color: C.muted)),
              const SizedBox(height: 16),
              Soft(
                child: Row(children: [
                  const Icon(Icons.payments_outlined, color: C.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(money(j.offeredAmount),
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w800)),
                          const Text('offered by the family for the whole job',
                              style: TextStyle(color: C.muted)),
                        ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              KV('When', _when(j, c)),
              KV('Where', j.address),
              KV('What they need', j.description),
              KV('Instructions', j.instructions),
              const SizedBox(height: 24),
              if (mine != null) ...[
                Soft(
                  child: Text(
                      'You asked for ${money('${mine['amount']}')}. Waiting for the family to decide.'),
                ),
                TextButton(
                  onPressed: () async {
                    final r = await guard(
                        c, () => c.app.assistant.withdrawCounter(j.id));
                    if (r != null) await reload();
                  },
                  child: const Text('Withdraw my price'),
                ),
                const SizedBox(height: 8),
              ],
              BusyButton(
                  label: 'Accept for ${money(j.offeredAmount)}',
                  onPressed: () => _accept(j)),
              if (canCounter) ...[
                const SizedBox(height: 8),
                BusyButton(
                  label: mine == null
                      ? 'Ask for more (up to ${money(j.maxCounterAmount)})'
                      : 'Change my price',
                  outlined: true,
                  onPressed: () => _counter(j, reload),
                ),
              ],
            ]);
          },
        ),
      );
}
