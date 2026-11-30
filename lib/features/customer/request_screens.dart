import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../src/core/api_client.dart';
import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/location_picker.dart';
import '../../src/ui/theme.dart';
import '../common/task_detail.dart';
import 'family_screens.dart' show AddParentScreen;

class RequestsTab extends StatelessWidget {
  const RequestsTab({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Requests')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.primary,
          foregroundColor: Colors.white,
          onPressed: () => context.push(const NewRequestScreen()),
          icon: const Icon(Icons.add),
          label: const Text('Request help'),
        ),
        body: AsyncView(
          load: () => context.app.requests.list(),
          builder: (c, page, reload) => Pad(children: [
            if (page.items.isEmpty) const Empty('No requests'),
            for (final r in page.items)
              Row2(
                title: r.title,
                subtitle: [
                  r.parentName,
                  fmtDay(r.requestedDate),
                  if (r.agreedAmount != null || r.offeredAmount != null)
                    money(r.agreedAmount ?? r.offeredAmount),
                ]
                    .where((e) => e != null && e.isNotEmpty)
                    .join(' · '),
                trailing: StatusChip(r.status),
                onTap: () async {
                  await c.push(RequestDetailScreen(requestId: r.id));
                  reload();
                },
              ),
            const SizedBox(height: 72),
          ]),
        ),
      );
}

class RequestDetailScreen extends StatelessWidget {
  const RequestDetailScreen({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: AsyncView<List<Object?>>(
          load: () async {
            final r = await context.app.requests.get(requestId);
            Parent? p;
            if (r.parentId != null) {
              try {
                p = await context.app.families.parent(r.parentId!);
              } on ApiError {
                p = null;
              }
            }
            return [r, p];
          },
          builder: (c, d, reload) {
            final r = d[0] as ServiceRequest;
            final p = d[1] as Parent?;
            final q = r.quotation;
            Future<void> run(Future<Object?> Function() f) async {
              await guard(c, f);
              await reload();
            }

            return Pad(children: [
              Row(children: [
                Expanded(child: Text(r.title, style: Theme.of(c).textTheme.headlineSmall)),
                StatusChip(r.status),
              ]),
              const SizedBox(height: 12),
              KV('For', r.parentName ?? p?.name),
              KV('Date', fmtDay(r.requestedDate)),
              if (r.statusNote != null) ...[
                const SizedBox(height: 12),
                Soft(child: Text(r.statusNote!)),
              ],
              if (r.isOpen || r.agreedAmount != null) ..._openJob(c, r, p, run),
              if (q != null && r.agreedAmount == null) ..._quote(c, q),
              const SizedBox(height: 16),
              if (r.needsClarification)
                BusyButton(
                  label: 'Reply',
                  onPressed: () async {
                    final t = await askText(c, r.statusNote ?? 'Add details');
                    if (t == null) return;
                    await run(() async {
                      await c.app.requests.update(r.id, {'description': t});
                      return c.app.requests.submit(r.id);
                    });
                  },
                ),
              if (p != null && r.canDecideQuotation(p)) ...[
                BusyButton(label: 'Approve', onPressed: () => run(() => c.app.requests.approveQuotation(r.id))),
                const SizedBox(height: 8),
                BusyButton(
                  label: 'Decline',
                  outlined: true,
                  onPressed: () async {
                    final t = await askText(c, 'Reason', action: 'Decline');
                    if (t != null) await run(() => c.app.requests.rejectQuotation(r.id, t));
                  },
                ),
              ],
              if (r.isCancellable && r.status != 'converted_to_task')
                TextButton(
                  onPressed: () async {
                    if (await confirm(c, 'Cancel this request?')) {
                      await run(() => c.app.requests.cancel(r.id));
                    }
                  },
                  child: const Text('Cancel request', style: TextStyle(color: C.danger)),
                ),
              if (r.events.isNotEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  title: const Text('Activity'),
                  children: [
                    for (final e in r.events)
                      Row2(
                        title: '${e['to_status'] ?? ''}'.replaceAll('_', ' '),
                        subtitle: [fmtDate(DateTime.tryParse('${e['created_at'] ?? ''}')), '${e['note'] ?? ''}'].where((x) => x.isNotEmpty).join(' · '),
                      ),
                  ],
                ),
            ]);
          },
        ),
      );

  /// Open job board: the family's price, assistants' price requests, the deal.
  List<Widget> _openJob(BuildContext c, ServiceRequest r, Parent? p,
      Future<void> Function(Future<Object?> Function()) run) {
    final canDecide = p?.canApproveQuotes ?? false;
    final pending = r.pendingOffers;
    return [
      const SectionTitle('Price'),
      if (r.agreedAmount != null)
        Soft(
          child: Row(children: [
            const Icon(Icons.verified_outlined, color: C.ok),
            const SizedBox(width: 12),
            Expanded(
                child: Text('Agreed price: ${money(r.agreedAmount)}',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            if (r.taskId != null)
              TextButton(
                onPressed: () => c.push(TaskDetailScreen(taskId: r.taskId!)),
                child: const Text('Open task'),
              ),
          ]),
        )
      else ...[
        Soft(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.campaign_outlined, color: C.primary),
              const SizedBox(width: 12),
              Expanded(
                  child: Text('Open to assistants at ${money(r.offeredAmount)}',
                      style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 6),
            Text(
                'The first matching assistant to accept gets the job. '
                '${r.suggestedAmount != null ? 'Suggested price: ${money(r.suggestedAmount)}.' : ''}',
                style: const TextStyle(color: C.muted)),
          ]),
        ),
        if (canDecide)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Change price'),
              onPressed: () async {
                final t = await askText(c, 'New price (NPR)', action: 'Update');
                if (t == null || t.trim().isEmpty) return;
                await run(() => c.app.requests.changeOffer(r.id, t.trim()));
              },
            ),
          ),
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('${pending.length} ${pending.length == 1 ? 'assistant asks' : 'assistants ask'} for a different price',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          for (final o in pending)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text('${o['assistant_name'] ?? 'Assistant'}',
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text(money('${o['amount']}'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ]),
                  if (o['assistant_experience'] != null)
                    Text('${o['assistant_experience']} years experience',
                        style: const TextStyle(color: C.muted, fontSize: 12)),
                  if ('${o['note'] ?? ''}'.isNotEmpty) Text('“${o['note']}”'),
                  if (canDecide) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final t = await askText(c, 'Reason (optional)', action: 'Decline', required: false);
                            if (t == null) return;
                            await run(() => c.app.requests.declineOffer(r.id, '${o['id']}', t));
                          },
                          child: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            if (await confirm(c,
                                'Accept ${money('${o['amount']}')} from ${o['assistant_name']}? They get the job.')) {
                              await run(() => c.app.requests.acceptOffer(r.id, '${o['id']}'));
                            }
                          },
                          child: const Text('Accept'),
                        ),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
        ],
      ],
    ];
  }

  /// Show what the server computed; never recompute.
  List<Widget> _quote(BuildContext c, J q) => [
        const SectionTitle('Quotation'),
        KV('Hours', '${q['estimated_hours'] ?? ''}'),
        KV('Rate', q['hourly_service_rate'] == null ? null : money('${q['hourly_service_rate']}')),
        KV('Service', q['estimated_service_amount'] == null ? null : money('${q['estimated_service_amount']}')),
        KV('Expenses', q['estimated_expenses'] == null ? null : money('${q['estimated_expenses']}')),
        if ('${q['additional_charges'] ?? '0'}' != '0.00' && q['additional_charges'] != null)
          KV('${q['additional_charges_note'] ?? 'Additional'}', money('${q['additional_charges']}')),
        KV('Tax', q['estimated_tax'] == null ? null : money('${q['estimated_tax']}')),
        KV('Total', money('${q['estimated_total'] ?? ''}'), bold: true),
        KV('Conditions', q['conditions']?.toString()),
        KV('Valid until', fmtDate(DateTime.tryParse('${q['valid_until'] ?? ''}'))),
        if (q['notes'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${q['notes']}')),
      ];
}

class NewRequestScreen extends StatefulWidget {
  const NewRequestScreen({super.key, this.parentId});
  final String? parentId;
  @override
  State<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends State<NewRequestScreen> {
  Parent? parent;
  ServiceItem? service;
  DateTime? date;
  TimeOfDay? time;
  LatLng? point;
  bool showCoords = false;
  final desc = TextEditingController(),
      duration = TextEditingController(),
      address = TextEditingController(),
      lat = TextEditingController(),
      lng = TextEditingController(),
      offer = TextEditingController();
  Map<String, List<String>> errs = {};
  J? estimate; // suggested price for the chosen service + duration
  bool offerEdited = false;
  Timer? _estimateDebounce;

  @override
  void dispose() {
    _estimateDebounce?.cancel();
    for (final c in [desc, duration, address, lat, lng, offer]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setPoint(LatLng? p, {bool syncFields = true}) {
    point = p;
    if (syncFields) {
      lat.text = p == null ? '' : p.latitude.toStringAsFixed(6);
      lng.text = p == null ? '' : p.longitude.toStringAsFixed(6);
    }
  }

  /// Prefill location from the parent's saved address/pin when still empty.
  void _choose(Parent p) {
    parent = p;
    if (address.text.trim().isEmpty && (p.address ?? '').isNotEmpty) address.text = p.address!;
    final la = double.tryParse('${p.j['latitude'] ?? ''}'), lo = double.tryParse('${p.j['longitude'] ?? ''}');
    if (point == null && la != null && lo != null) _setPoint(LatLng(la, lo));
  }

  void _coordsTyped() {
    final la = double.tryParse(lat.text.trim()), lo = double.tryParse(lng.text.trim());
    final ok = la != null && lo != null && la.abs() <= 90 && lo.abs() <= 180;
    setState(() => _setPoint(ok ? LatLng(la, lo) : null, syncFields: false));
  }

  /// Refresh the suggested price; prefill the offer until the user edits it.
  void _refreshEstimate() {
    _estimateDebounce?.cancel();
    final svc = service;
    if (svc == null) return;
    _estimateDebounce = Timer(const Duration(milliseconds: 400), () async {
      final mins = int.tryParse(duration.text.trim()) ?? int.tryParse(svc.minDuration ?? '') ?? 60;
      try {
        final e = await context.app.requests.estimate(svc.id, mins);
        if (!mounted || service?.id != svc.id) return;
        setState(() {
          estimate = e;
          final s = e['suggested_amount']?.toString();
          if (!offerEdited) offer.text = s == null ? '' : s.replaceFirst(RegExp(r'\.00$'), '');
        });
      } on ApiError {
        if (mounted) setState(() => estimate = null);
      }
    });
  }

  Widget _priceSection(BuildContext c) {
    final suggested = estimate?['suggested_amount']?.toString();
    final pct = estimate?['max_counter_offer_percent']?.toString().replaceFirst(RegExp(r'\.0+$'), '') ?? '10';
    final tax = estimate?['tax_rate_percent']?.toString() ?? '0';
    final hasTax = (double.tryParse(tax) ?? 0) > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Price'),
      if (service == null)
        const Text('Choose a service to see the suggested price.', style: TextStyle(color: C.muted))
      else ...[
        if (suggested != null)
          Soft(
            child: Row(children: [
              const Icon(Icons.sell_outlined, color: C.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Suggested: ${money(suggested)} for ${duration.text.trim().isEmpty ? service!.minDuration : duration.text.trim()} minutes',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: offer,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {
            offerEdited = true;
            errs.remove('offered_amount');
          }),
          decoration: InputDecoration(
            labelText: 'Your offer (NPR)',
            prefixText: 'NPR ',
            errorText: _e('offered_amount'),
            helperMaxLines: 3,
            helperText: suggested == null && offer.text.trim().isEmpty
                ? 'Leave empty and our team will send you a quote instead.'
                : 'Matching assistants see this price. One may ask up to $pct% more — you decide.'
                    '${hasTax ? ' Plus $tax% tax.' : ''} Approved expenses are added after the visit.',
          ),
        ),
        if (suggested != null && offerEdited && offer.text.trim() != suggested.replaceFirst(RegExp(r'\.00$'), ''))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() {
                offerEdited = false;
                offer.text = suggested.replaceFirst(RegExp(r'\.00$'), '');
              }),
              child: const Text('Use suggested price'),
            ),
          ),
      ],
    ]);
  }

  Future<void> _pickOnMap() async {
    final r = await context.push<PickedLocation>(LocationPickerScreen(initial: point));
    if (r == null || !mounted) return;
    setState(() {
      _setPoint(r.point);
      if (r.address != null && r.address!.isNotEmpty) address.text = r.address!;
      errs.remove('location_address');
    });
  }

  /// Today's requests need a time later than now (server checks too).
  String? _timeError() {
    final d = date;
    if (d == null) return null;
    final now = DateTime.now();
    final isToday = d.year == now.year && d.month == now.month && d.day == now.day;
    if (!isToday) return null;
    if (time == null) return 'Choose a time for today';
    final at = DateTime(d.year, d.month, d.day, time!.hour, time!.minute);
    if (!at.isAfter(now)) {
      return 'Choose a time later than ${TimeOfDay.fromDateTime(now).format(context)}';
    }
    return null;
  }

  Future<void> _submit() async {
    final timeErr = _timeError();
    final local = <String, List<String>>{
      if (timeErr != null) 'preferred_time': [timeErr],
      if (parent == null) 'parent': ['Choose who this is for'],
      if (service == null) 'service': ['Choose a service'],
      if (date == null) 'preferred_date': ['Choose a date'],
      if (lat.text.trim().isNotEmpty || lng.text.trim().isNotEmpty)
        if (point == null) 'coords': ['Enter a valid latitude and longitude, or clear both'],
      if (offer.text.trim().isNotEmpty && !((double.tryParse(offer.text.trim()) ?? 0) > 0))
        'offered_amount': ['Enter a price in NPR, e.g. 800'],
    };
    if (local.isNotEmpty) {
      setState(() => errs = local);
      context.toast('Please fill in the highlighted fields');
      return;
    }
    try {
      final r = await context.app.requests.create(
        parent: parent!.id,
        service: service!.id,
        description: desc.text.trim(),
        date: DateFormat('yyyy-MM-dd').format(date!),
        time: time == null
            ? null
            : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}:00',
        duration: duration.text.trim(),
        address: address.text.trim(),
        latitude: point?.latitude,
        longitude: point?.longitude,
        offeredAmount: offer.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      context.push(RequestDetailScreen(requestId: r.id));
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => errs = e.fieldErrors);
      context.toast(e.fieldErrors.isEmpty ? e.message : 'Please check the highlighted fields');
    }
  }

  String? _e(String k) => errs[k]?.join(' ');

  Widget _err(String k) => _e(k) == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_e(k)!, style: const TextStyle(color: C.danger, fontSize: 12)));

  Widget _noParent(BuildContext c, Future<void> Function() reload, {required bool none}) => Pad(children: [
        const SizedBox(height: 24),
        Soft(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.elderly, color: C.primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(none ? 'Add a parent first' : 'No parent you can request for',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            Text(none
                ? 'Requests are made for a parent. Add the person who needs help, then come back here.'
                : 'Ask the family owner to give you permission to request services.'),
          ]),
        ),
        if (none) ...[
          const SizedBox(height: 16),
          BusyButton(
            label: 'Add parent',
            onPressed: () async {
              await c.push(const AddParentScreen());
              await reload();
            },
          ),
        ],
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Request help')),
        body: AsyncView<List<Object>>(
          load: () async => [
            (await context.app.families.parents()).items,
            await context.app.requests.services(),
          ],
          builder: (c, d, reload) {
            final parents = d[0] as List<Parent>;
            final services = d[1] as List<ServiceItem>;
            final requestable = parents.where((p) => p.canRequest).toList();
            if (requestable.isEmpty) return _noParent(c, reload, none: parents.isEmpty);
            if (parent == null || !requestable.any((p) => p.id == parent!.id)) {
              final pick = requestable.where((p) => p.id == widget.parentId).firstOrNull ??
                  (requestable.length == 1 ? requestable.first : null);
              parent = null;
              if (pick != null) _choose(pick);
            }
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
              DropdownButtonFormField<String>(
                initialValue: parent?.id,
                decoration: InputDecoration(labelText: 'Who is this for?', errorText: _e('parent')),
                items: [for (final p in requestable) DropdownMenuItem(value: p.id, child: Text(p.name))],
                onChanged: (v) => setState(() {
                  _choose(requestable.firstWhere((p) => p.id == v));
                  errs.remove('parent');
                }),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: service?.id,
                isExpanded: true,
                decoration: InputDecoration(labelText: 'Service', errorText: _e('service')),
                items: [
                  for (final s in services)
                    DropdownMenuItem(value: s.id, child: Text(s.localizedName(c.app.lang), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() {
                  service = services.firstWhere((s) => s.id == v);
                  duration.text = service?.minDuration ?? '';
                  errs.remove('service');
                  estimate = null;
                  _refreshEstimate();
                }),
              ),
              if (service?.rate != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${money(service!.rate)} / hour', style: Theme.of(c).textTheme.bodySmall),
                ),
              const SectionTitle('When'),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event),
                    onPressed: () async {
                      final x = await showDatePicker(
                          context: c,
                          initialDate: date ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)));
                      if (x != null) {
                        setState(() {
                          date = x;
                          errs.remove('preferred_date');
                          final e = _timeError();
                          if (e == null || time == null) {
                            errs.remove('preferred_time');
                          } else {
                            errs['preferred_time'] = [e];
                          }
                        });
                      }
                    },
                    label: Text(date == null ? 'Date' : DateFormat.yMMMd().format(date!)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    onPressed: () async {
                      final x = await showTimePicker(context: c, initialTime: time ?? TimeOfDay.now());
                      if (x != null) {
                        setState(() {
                          time = x;
                          final e = _timeError();
                          if (e == null) {
                            errs.remove('preferred_time');
                          } else {
                            errs['preferred_time'] = [e];
                          }
                        });
                      }
                    },
                    label: Text(time == null ? 'Time' : time!.format(c)),
                  ),
                ),
              ]),
              _err('preferred_date'),
              _err('preferred_time'),
              const SizedBox(height: 16),
              TextField(
                  controller: duration,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _refreshEstimate(),
                  decoration: InputDecoration(
                      labelText: 'Duration (minutes)',
                      hintText: service?.minDuration,
                      errorText: _e('expected_duration_minutes'))),
              _priceSection(c),
              const SectionTitle('Where'),
              if (point != null) ...[
                MapPreview(point: point!),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                icon: Icon(point == null ? Icons.add_location_alt_outlined : Icons.edit_location_alt_outlined),
                onPressed: _pickOnMap,
                label: Text(point == null ? 'Pick location on map' : 'Change location on map'),
              ),
              const SizedBox(height: 12),
              TextField(
                  controller: address,
                  maxLines: 2,
                  minLines: 1,
                  decoration: InputDecoration(
                      labelText: 'Address / landmark',
                      hintText: 'e.g. House no., street, near a temple',
                      errorText: _e('location_address'))),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => showCoords = !showCoords),
                  child: Text(showCoords ? 'Hide coordinates' : 'Enter coordinates (optional)'),
                ),
              ),
              if (showCoords) ...[
                Row(children: [
                  Expanded(
                    child: TextField(
                        controller: lat,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        decoration: const InputDecoration(labelText: 'Latitude', hintText: '27.7172'),
                        onChanged: (_) => _coordsTyped()),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                        controller: lng,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        decoration: const InputDecoration(labelText: 'Longitude', hintText: '85.3240'),
                        onChanged: (_) => _coordsTyped()),
                  ),
                ]),
                _err('coords'),
                _err('latitude'),
                _err('longitude'),
              ],
              const SectionTitle('Details'),
              TextField(
                  controller: desc,
                  maxLines: 3,
                  decoration: InputDecoration(
                      labelText: 'What do you need help with?', errorText: _e('description'))),
              _err('family'),
              const SizedBox(height: 24),
              BusyButton(label: 'Submit request', onPressed: _submit),
            ]);
          },
        ),
      );
}
