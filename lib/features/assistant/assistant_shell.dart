import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../src/core/api_client.dart';
import '../../src/models/models.dart';
import '../../src/ui/assistant_work_fields.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../auth/auth_screens.dart' show PhoneField, PhoneController;
import '../common/common_screens.dart';
import '../common/task_detail.dart';
import 'open_jobs.dart';

const _activeStatuses = 'assigned,accepted,scheduled,in_progress,paused';

class AssistantShell extends StatefulWidget {
  const AssistantShell({super.key});
  @override
  State<AssistantShell> createState() => _AssistantShellState();
}

class _AssistantShellState extends State<AssistantShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _i, children: [
          const _Home(),
          const _Jobs(),
          const _Earnings(),
          const NotificationsTab(),
          ProfileTab(extra: [
            const SectionTitle('More'),
            Row2(
                title: 'Qualifications & specialties',
                onTap: () => context.push(const AssistantWorkScreen())),
            Row2(
                title: 'Support',
                onTap: () => context.push(const SupportScreen())),
          ]),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (v) => setState(() => _i = v),
          destinations: [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.work_outline),
                selectedIcon: Icon(Icons.work),
                label: 'Jobs'),
            NavigationDestination(
                icon: Icon(Icons.payments_outlined),
                selectedIcon: Icon(Icons.payments),
                label: 'Earnings'),
            alertsDestination(context),
            NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile'),
          ],
        ),
      );
}

class _Home extends StatelessWidget {
  const _Home();

  Future<J?> _profile(BuildContext c) async {
    try {
      return await c.app.assistant.profile();
    } on ApiError catch (e) {
      if (e.status == 404) return null; // not registered yet
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mero Sahara')),
        body: AsyncView<J?>(
          load: () => _profile(context),
          builder: (c, p, reload) {
            if (p == null) {
              return Pad(children: [
                const SizedBox(height: 24),
                BusyButton(
                  label: 'Start verification',
                  onPressed: () async {
                    await guard(c, c.app.assistant.register);
                    await reload();
                  },
                ),
              ]);
            }
            final status = '${p['verification_status'] ?? ''}';
            if (status != 'verified')
              return _Verification(profile: p, reload: reload);
            return _VerifiedHome(profile: p, reload: reload);
          },
        ),
      );
}

bool _isWorkItem(String m) => m == 'qualifications' || m.contains('specialty');
String _todoLabel(String m) {
  final t = m.replaceAll('_', ' ');
  return t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
}

bool _isIdItem(String m) => m.contains('identity');

/// Edit qualifications, experience and specialty tags (PATCH /assistants/profile/).
class AssistantWorkScreen extends StatefulWidget {
  const AssistantWorkScreen({super.key, this.profile});
  final J? profile;
  @override
  State<AssistantWorkScreen> createState() => _AssistantWorkScreenState();
}

class _AssistantWorkScreenState extends State<AssistantWorkScreen> {
  final qualifications = TextEditingController(),
      years = TextEditingController();
  List<String> tags = const [];
  List<String> initialTags = const [];
  List<String> suggestions = const [];
  Map<String, List<String>> errors = const {};
  bool loading = true, showLocalErrors = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // context.app is an inherited lookup: not allowed in initState.
    if (!_started) {
      _started = true;
      _load();
    }
  }

  void _fill(J p) {
    qualifications.text = '${p['qualifications'] ?? ''}';
    final y = p['years_of_experience'];
    years.text = y == null ? '' : '$y';
    initialTags = tags = tagsOf(p);
  }

  Future<void> _load() async {
    try {
      final p = widget.profile ?? await context.app.assistant.profile();
      _fill(p);
      suggestions = await context.app.assistant.specialtySuggestions();
    } on ApiError catch (e) {
      if (mounted) context.toast(e.message);
    } catch (_) {
      if (mounted) context.toast('Could not load your profile.');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _save() async {
    if (qualifications.text.trim().isEmpty || tags.isEmpty) {
      setState(() => showLocalErrors = true);
      return;
    }
    try {
      final p = await context.app.assistant.updateWork(
        qualifications: qualifications.text.trim(),
        yearsOfExperience: parseYears(years.text),
        specialties: tags,
      );
      if (!mounted) return;
      context.toast('Saved');
      Navigator.of(context).pop(p);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) context.toast(e.message);
    }
  }

  @override
  void dispose() {
    qualifications.dispose();
    years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Qualifications & specialties')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(24), children: [
                AssistantWorkFields(
                  qualifications: qualifications,
                  years: years,
                  initialTags: initialTags,
                  tags: tags,
                  suggestions: suggestions,
                  errors: errors,
                  showLocalErrors: showLocalErrors,
                  onTags: (t) => setState(() => tags = t),
                ),
                const SizedBox(height: 24),
                BusyButton(label: 'Save', onPressed: _save),
              ]),
      );
}

/// Photo, address, emergency contact, service areas and skills — the rest of
/// what the server needs before an application can be submitted.
class AssistantSetupScreen extends StatefulWidget {
  const AssistantSetupScreen({super.key, this.profile});
  final J? profile;
  @override
  State<AssistantSetupScreen> createState() => _AssistantSetupScreenState();
}

class _AssistantSetupScreenState extends State<AssistantSetupScreen> {
  final address = TextEditingController(),
      ecName = TextEditingController(),
      ecPhone = PhoneController(),
      ecRel = TextEditingController();
  List<J> areas = const [], categories = const [];
  final Set<String> areaIds = {}, skillIds = {};
  String? photoUrl;
  File? localPhoto; // just-picked file, shown immediately
  Map<String, List<String>> errors = const {};
  bool loading = true, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  void _fill(J p) {
    address.text = '${p['address'] ?? ''}';
    ecName.text = '${p['emergency_contact_name'] ?? ''}';
    final ph = '${p['emergency_contact_phone'] ?? ''}';
    ecPhone.code = '+977';
    ecPhone.text = ph;
    for (final c in const [
      '+977',
      '+91',
      '+971',
      '+974',
      '+966',
      '+60',
      '+81',
      '+61',
      '+44',
      '+1'
    ]) {
      if (ph.startsWith(c)) {
        ecPhone.code = c;
        ecPhone.text = ph.substring(c.length);
        break;
      }
    }
    ecRel.text = '${p['emergency_contact_relationship'] ?? ''}';
    photoUrl = p['profile_photo']?.toString();
    areaIds
      ..clear()
      ..addAll(((p['service_areas'] ?? []) as List).map((e) => '$e'));
    skillIds
      ..clear()
      ..addAll(((p['skills'] ?? []) as List)
          .whereType<Map>()
          .map((e) => '${e['category']}'));
  }

  Future<void> _load() async {
    try {
      final a = context.app.assistant;
      _fill(widget.profile ?? await a.profile());
      areas = (await a.areas())
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      categories = (await a.categories())
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on ApiError catch (e) {
      if (mounted) context.toast(e.message);
    } catch (_) {
      if (mounted) context.toast('Could not load your profile.');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 1200);
    if (x == null || !mounted) return;
    final p =
        await guard(context, () => context.app.assistant.uploadPhoto(x.path));
    if (p != null && mounted) {
      setState(() {
        localPhoto = File(x.path);
        photoUrl = p['profile_photo']?.toString();
      });
      context.toast('Photo updated');
    }
  }

  ImageProvider? get _photoImage {
    if (localPhoto != null) return FileImage(localPhoto!);
    final u = photoUrl;
    if (u == null || u.isEmpty) return null;
    if (u.startsWith('http')) return NetworkImage(u);
    final base = context.app.api.dio.options.baseUrl
        .replaceFirst(RegExp(r'/api/v1/?$'), '');
    return NetworkImage('$base${u.startsWith('/') ? '' : '/'}$u');
  }

  Widget _chips(List<J> items, Set<String> selected, String emptyText) {
    if (items.isEmpty) {
      return Row(children: [
        Expanded(child: Text(emptyText)),
        TextButton(
            onPressed: () {
              setState(() => loading = true);
              _load();
            },
            child: const Text('Retry')),
      ]);
    }
    return Wrap(spacing: 8, runSpacing: 4, children: [
      for (final a in items)
        FilterChip(
          label: Text(_name(a)),
          selected: selected.contains('${a['id']}'),
          onSelected: (v) => setState(() =>
              v ? selected.add('${a['id']}') : selected.remove('${a['id']}')),
        ),
    ]);
  }

  Future<void> _save() async {
    final phone = ecPhone.text.trim().isEmpty ? '' : ecPhone.e164;
    try {
      final p = await context.app.assistant.updateProfile({
        'address': address.text.trim(),
        'emergency_contact_name': ecName.text.trim(),
        'emergency_contact_phone': phone,
        'emergency_contact_relationship': ecRel.text.trim(),
        'service_areas': [for (final id in areaIds) int.tryParse(id) ?? id],
        'skills': [
          for (final id in skillIds)
            {'category': int.tryParse(id) ?? id, 'proficiency_level': 3}
        ],
      });
      if (!mounted) return;
      context.toast('Saved');
      Navigator.of(context).pop(p);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => errors = e.fieldErrors);
      context.toast(e.message);
    }
  }

  @override
  void dispose() {
    for (final c in [address, ecName, ecPhone, ecRel]) {
      c.dispose();
    }
    super.dispose();
  }

  String _name(J m) => '${m['name'] ?? m['id']}';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile details')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(24), children: [
                Row(children: [
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundImage: _photoImage,
                      onBackgroundImageError:
                          _photoImage == null ? null : (_, __) {},
                      child: _photoImage == null
                          ? const Icon(Icons.add_a_photo_outlined, size: 32)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            _photoImage == null
                                ? 'Add a clear photo of your face'
                                : 'Looks good?',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        OutlinedButton(
                            style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44)),
                            onPressed: _pickPhoto,
                            child: Text(_photoImage == null
                                ? 'Choose photo'
                                : 'Change photo')),
                      ])),
                ]),
                const SizedBox(height: 16),
                TextField(
                    controller: address,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                        labelText: 'Address',
                        errorText: errors['address']?.first)),
                const SectionTitle('Emergency contact'),
                TextField(
                    controller: ecName,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                        labelText: 'Name',
                        errorText: errors['emergency_contact_name']?.first)),
                const SizedBox(height: 16),
                PhoneField(controller: ecPhone, label: 'Phone'),
                if (errors['emergency_contact_phone'] != null)
                  Text(errors['emergency_contact_phone']!.first,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                const SizedBox(height: 16),
                TextField(
                    controller: ecRel,
                    decoration: const InputDecoration(
                        labelText: 'Relationship (optional)')),
                SectionTitle('Service areas',
                    trailing: Text('${areaIds.length} selected')),
                const Text('Where can you work? Pick at least one.'),
                const SizedBox(height: 8),
                _chips(areas, areaIds, 'No service areas available yet.'),
                if (errors['service_areas'] != null)
                  Text(errors['service_areas']!.first,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                SectionTitle('Skills',
                    trailing: Text('${skillIds.length} selected')),
                const Text('What can you help with? Pick at least one.'),
                const SizedBox(height: 8),
                _chips(categories, skillIds, 'No skills available yet.'),
                if (errors['skills'] != null)
                  Text(errors['skills']!.first,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                const SizedBox(height: 24),
                BusyButton(label: 'Save', onPressed: _save),
              ]),
      );
}

class _Verification extends StatefulWidget {
  const _Verification({required this.profile, required this.reload});
  final J profile;
  final Future<void> Function() reload;
  static bool _prompted =
      false; // send existing assistants to the new section once per launch

  @override
  State<_Verification> createState() => _VerificationState();
}

class _VerificationState extends State<_Verification> {
  J get profile => widget.profile;
  Future<void> Function() get reload => widget.reload;

  @override
  void initState() {
    super.initState();
    final status = '${profile['verification_status'] ?? ''}';
    final missing =
        ((profile['missing_for_submission'] ?? []) as List).map((e) => '$e');
    if (!_Verification._prompted &&
        const {'draft', 'additional_info_required'}.contains(status) &&
        missing.any(_isWorkItem)) {
      _Verification._prompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await context.push(AssistantWorkScreen(profile: profile));
        if (mounted) await reload();
      });
    }
  }

  Future<void> _uploadId(BuildContext context) async {
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final t in const {
            'citizenship': 'Citizenship',
            'passport': 'Passport',
            'driving_license': 'Driving licence',
            'police_clearance': 'Police clearance',
            'certificate': 'Certificate (training, qualification)'
          }.entries)
            ListTile(
                title: Text(t.value), onTap: () => Navigator.pop(ctx, t.key)),
        ]),
      ),
    );
    if (type == null || !context.mounted) return;
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 2000);
    if (x == null || !context.mounted) return;
    final r = await guard(
        context, () => context.app.assistant.uploadDocument(type, x.path));
    if (r != null && context.mounted) context.toast('Uploaded');
  }

  // Mirrors the server's readiness_problems() checklist.
  static const _totalItems = 8;

  Future<void> _open(Widget screen) async {
    await context.push(screen);
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final status = '${profile['verification_status'] ?? ''}';
    final missing = ((profile['missing_for_submission'] ?? []) as List)
        .map((e) => '$e')
        .toList();
    final note = profile['status_note']?.toString();
    final name = '${profile['full_name'] ?? ''}'.trim().split(' ').first;
    final inReview = const {'submitted', 'under_review'}.contains(status);
    final closed = const {'rejected', 'suspended'}.contains(status);
    final editable = !inReview && !closed;
    final done = (_totalItems - missing.length).clamp(0, _totalItems);

    return RefreshIndicator(
      onRefresh: reload,
      child: Pad(children: [
        Text(name.isEmpty ? 'Welcome' : 'Hi, $name',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Row(children: [
          const Expanded(
              child: Text('Assistant verification',
                  style: TextStyle(color: C.muted))),
          StatusChip(status),
        ]),
        const SizedBox(height: 16),
        if (inReview)
          _ReviewCard(
              status: status,
              submittedAt:
                  DateTime.tryParse('${profile['submitted_at'] ?? ''}'))
        else if (closed)
          _StatusCard(
            icon: status == 'rejected'
                ? Icons.cancel_outlined
                : Icons.pause_circle_outline,
            color: C.danger,
            title: status == 'rejected'
                ? 'Application not approved'
                : 'Account suspended',
            body: 'Contact support if you have questions or want to appeal.',
          )
        else if (status == 'additional_info_required')
          const _StatusCard(
            icon: Icons.info_outline,
            color: C.warn,
            title: 'We need a bit more information',
            body:
                'Update the details our team asked for below, then submit again.',
          )
        else
          _StatusCard(
            icon: Icons.assignment_ind_outlined,
            color: C.primary,
            title:
                missing.isEmpty ? 'Ready to submit' : 'Complete your profile',
            body: missing.isEmpty
                ? 'Everything is filled in. Submit your application for review.'
                : 'Finish these steps so our team can verify you and you can start taking tasks.',
            progress: done / _totalItems,
            progressLabel: '$done of $_totalItems done',
          ),
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Soft(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Note from our team',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(note),
              ])),
        ],
        if (editable) ...[
          if (missing.isNotEmpty) ...[
            const SectionTitle('To do'),
            for (final m in missing)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.radio_button_unchecked,
                      color: C.primary),
                  title: Text(_todoLabel(m)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (_isIdItem(m)) {
                      await _uploadId(context);
                      await reload();
                    } else if (_isWorkItem(m)) {
                      await _open(AssistantWorkScreen(profile: profile));
                    } else {
                      await _open(AssistantSetupScreen(profile: profile));
                    }
                  }),
          ],
          const SizedBox(height: 16),
          BusyButton(
            label: 'Submit for review',
            onPressed: missing.isNotEmpty
                ? null
                : () async {
                    final r = await guard(
                        context, context.app.assistant.submitForVerification);
                    if (r != null) await reload();
                  },
          ),
          if (missing.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'Finish ${missing.length} more ${missing.length == 1 ? 'step' : 'steps'} to submit.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: C.muted))),
          const SectionTitle('Your details'),
        ] else
          const SectionTitle('More'),
        if (editable) ...[
          Row2(
              title: 'Profile details',
              subtitle: 'Photo, address, emergency contact, areas, skills',
              onTap: () => _open(AssistantSetupScreen(profile: profile))),
          Row2(
              title: 'Qualifications & specialties',
              onTap: () => _open(AssistantWorkScreen(profile: profile))),
          Row2(
              title: 'Upload ID / certificate',
              onTap: () async {
                await _uploadId(context);
                await reload();
              }),
        ],
        Row2(
            title: 'Contact support',
            onTap: () => context.push(const SupportScreen())),
      ]),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.progress,
    this.progressLabel,
  });
  final IconData icon;
  final Color color;
  final String title, body;
  final double? progress;
  final String? progressLabel;

  @override
  Widget build(BuildContext context) => Soft(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 8),
          Text(body),
          if (progress != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  color: color,
                  backgroundColor: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(progressLabel ?? '',
                style: const TextStyle(color: C.muted, fontSize: 12)),
          ],
        ]),
      );
}

/// Shown while the application is submitted / under review.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.status, this.submittedAt});
  final String status;
  final DateTime? submittedAt;

  @override
  Widget build(BuildContext context) {
    final reviewing = status == 'under_review';
    return Soft(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.hourglass_top_rounded, color: C.primary, size: 28),
          SizedBox(width: 12),
          Expanded(
              child: Text('Your application is under review',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 8),
        const Text('Our team is checking your details and documents. '
            'We\'ll notify you in Alerts as soon as there\'s a decision. '
            'You don\'t need to do anything right now.'),
        const SizedBox(height: 16),
        _Step(
            label: 'Application submitted',
            detail: submittedAt == null ? null : fmtDate(submittedAt),
            state: _StepState.done),
        _Step(
            label: 'Review by our team',
            state: reviewing ? _StepState.active : _StepState.next),
        const _Step(
            label: 'Verified — start taking tasks',
            state: _StepState.next,
            last: true),
        const SizedBox(height: 8),
        const Text('Pull down to check for updates.',
            style: TextStyle(color: C.muted, fontSize: 12)),
      ]),
    );
  }
}

enum _StepState { done, active, next }

class _Step extends StatelessWidget {
  const _Step(
      {required this.label,
      required this.state,
      this.detail,
      this.last = false});
  final String label;
  final String? detail;
  final _StepState state;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (state) {
      _StepState.done => (Icons.check_circle, C.ok),
      _StepState.active => (Icons.radio_button_checked, C.primary),
      _StepState.next => (Icons.radio_button_unchecked, C.muted),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Icon(icon, color: color, size: 22),
          if (!last) Expanded(child: Container(width: 2, color: C.line)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontWeight: state == _StepState.next
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: state == _StepState.next ? C.muted : C.ink)),
              if (detail != null)
                Text(detail!,
                    style: const TextStyle(color: C.muted, fontSize: 12)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _VerifiedHome extends StatefulWidget {
  const _VerifiedHome({required this.profile, required this.reload});
  final J profile;
  final Future<void> Function() reload;
  @override
  State<_VerifiedHome> createState() => _VerifiedHomeState();
}

class _VerifiedHomeState extends State<_VerifiedHome> {
  late String avail =
      '${widget.profile['availability_status'] ?? 'unavailable'}';

  @override
  Widget build(BuildContext context) {
    const opts = ['available', 'busy', 'on_break', 'unavailable'];
    return AsyncView(
      load: () => context.app.tasks.list(status: _activeStatuses),
      builder: (c, page, reload) => Pad(children: [
        if (((widget.profile['missing_for_submission'] ?? []) as List)
            .any((m) => _isWorkItem('$m')))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Soft(
              child: Row(children: [
                const Expanded(
                    child: Text(
                        'Complete your profile: add your qualifications and specialties to get matched more often.')),
                TextButton(
                    onPressed: () async {
                      await c
                          .push(AssistantWorkScreen(profile: widget.profile));
                      await widget.reload();
                    },
                    child: const Text('Add')),
              ]),
            ),
          ),
        DropdownButtonFormField<String>(
          initialValue: opts.contains(avail) ? avail : null,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            for (final o in opts)
              DropdownMenuItem(
                  value: o,
                  child: Text(o[0].toUpperCase() +
                      o.substring(1).replaceAll('_', ' '))),
          ],
          onChanged: (v) async {
            if (v == null) return;
            final r = await guard(c, () => c.app.assistant.setAvailability(v));
            if (r != null) setState(() => avail = v);
          },
        ),
        const SectionTitle('Active'),
        if (page.items.isEmpty) const Empty('No tasks'),
        for (final t in page.items)
          Row2(
            title: t.title,
            subtitle: [t.parentName, fmtDate(t.scheduledAt)]
                .where((e) => e != null && e.isNotEmpty)
                .join(' · '),
            trailing: StatusChip(t.status),
            onTap: () async {
              await c.push(TaskDetailScreen(taskId: t.id));
              reload();
            },
          ),
      ]),
    );
  }
}

/// Jobs: the open board and the assistant's own jobs (formerly the Tasks tab).
class _Jobs extends StatelessWidget {
  const _Jobs();
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Jobs'),
            bottom: const TabBar(
                tabs: [Tab(text: 'Open jobs'), Tab(text: 'My jobs')]),
          ),
          body: const TabBarView(children: [OpenJobsList(), _MyTasks()]),
        ),
      );
}

class _MyTasks extends StatelessWidget {
  const _MyTasks();
  @override
  Widget build(BuildContext context) => AsyncView(
        load: () => context.app.tasks.list(),
        builder: (c, page, reload) => RefreshIndicator(
          onRefresh: reload,
          child: Pad(children: [
            if (page.items.isEmpty)
              const Empty('No jobs yet. Accept one from Open jobs.'),
            for (final t in page.items)
              Row2(
                title: t.title,
                subtitle: [t.parentName, fmtDate(t.scheduledAt)]
                    .where((e) => e != null && e.isNotEmpty)
                    .join(' · '),
                trailing: StatusChip(t.status),
                onTap: () async {
                  await c.push(TaskDetailScreen(taskId: t.id));
                  reload();
                },
              ),
          ]),
        ),
      );
}

class _Earnings extends StatelessWidget {
  const _Earnings();
  static const _titles = {
    'payable': 'Ready for payout',
    'paid': 'Paid',
    'partially_paid': 'Partly paid',
  };
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Earnings')),
        body: AsyncView<List<Object>>(
          load: () async => [
            await context.app.assistant.earnings(),
            await context.app.assistant.compensations(),
          ],
          builder: (c, d, _) {
            final e = d[0] as J;
            final comps = d[1] as List;
            return Pad(children: [
              KV('Total', money('${e['total_earned'] ?? ''}'), bold: true),
              KV('Paid', money('${e['total_paid'] ?? ''}')),
              KV('In progress', money('${e['payout_in_progress'] ?? ''}')),
              KV('Outstanding', money('${e['outstanding'] ?? ''}')),
              if (comps.isNotEmpty) const SectionTitle('Compensation'),
              for (final m in comps.whereType<Map>())
                Row2(
                  title: money(
                      '${m['effective_amount'] ?? m['total_amount'] ?? ''}'),
                  subtitle: '${m['service_name'] ?? ''}',
                  trailing:
                      Text(_titles['${m['status']}'] ?? '${m['status'] ?? ''}'),
                ),
            ]);
          },
        ),
      );
}
