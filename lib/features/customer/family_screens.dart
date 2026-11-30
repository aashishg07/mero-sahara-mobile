import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../src/core/api_client.dart';
import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../common/emergency_screen.dart';
import 'request_screens.dart';

class ParentsTab extends StatelessWidget {
  const ParentsTab({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Parents')),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Add parent',
          backgroundColor: C.primary,
          foregroundColor: Colors.white,
          onPressed: () => context.push(const AddParentScreen()),
          child: const Icon(Icons.add),
        ),
        body: _ParentList(),
      );
}

class _ParentList extends StatefulWidget {
  @override
  State<_ParentList> createState() => _ParentListState();
}

class _ParentListState extends State<_ParentList> {
  int _n = 0;
  @override
  Widget build(BuildContext context) => AsyncView(
        key: ValueKey(_n),
        load: () => context.app.families.parents(),
        builder: (c, page, reload) => Pad(children: [
          if (page.items.isEmpty) const Empty('No parents yet'),
          for (final p in page.items)
            Row2(
              title: p.name,
              subtitle: p.address,
              onTap: () async {
                await c.push(ParentDetailScreen(parentId: p.id));
                setState(() => _n++);
              },
            ),
          const SizedBox(height: 72),
        ]),
      );
}

class ParentDetailScreen extends StatelessWidget {
  const ParentDetailScreen({super.key, required this.parentId});
  final String parentId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: AsyncView<Parent>(
          load: () => context.app.families.parent(parentId),
          builder: (c, p, reload) => Pad(children: [
            Text(p.name, style: Theme.of(c).textTheme.headlineSmall),
            const SizedBox(height: 8),
            KV('Phone', p.phone),
            KV('Address', p.address),
            const SizedBox(height: 16),
            if (p.canRequest)
              FilledButton(
                  onPressed: () => c.push(NewRequestScreen(parentId: p.id)),
                  child: const Text('Request help')),
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: () => c.push(_TimelineScreen(parentId: p.id)),
                child: const Text('Care timeline')),
            const SizedBox(height: 8),
            if (p.can(P.manageParentAccess))
              OutlinedButton(
                  onPressed: () => c.push(_GrantAccessScreen(parentId: p.id)),
                  child: const Text('App access')),
            const SectionTitle('Emergency contacts'),
            _Contacts(parentId: p.id, editable: p.can(P.editParent)),
            const SizedBox(height: 24),
            TextButton(
                onPressed: () => c.push(EmergencyScreen(parentId: p.id)),
                child: const Text('Report emergency', style: TextStyle(color: C.danger))),
          ]),
        ),
      );
}

class _Contacts extends StatefulWidget {
  const _Contacts({required this.parentId, required this.editable});
  final String parentId;
  final bool editable;
  @override
  State<_Contacts> createState() => _ContactsState();
}

class _ContactsState extends State<_Contacts> {
  int _n = 0;
  @override
  Widget build(BuildContext context) => FutureBuilder<List<J>>(
        key: ValueKey(_n),
        future: context.app.families.emergencyContacts(widget.parentId),
        builder: (c, s) {
          final items = s.data ?? [];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in items)
              Row2(
                  title: '${e['name'] ?? e['full_name'] ?? ''}',
                  subtitle: '${e['relationship'] ?? ''}',
                  trailing: IconButton(
                      tooltip: 'Call',
                      icon: const Icon(Icons.phone, color: C.primary),
                      onPressed: () => callPhone('${e['phone_number'] ?? e['phone'] ?? ''}'))),
            if (widget.editable)
              TextButton.icon(
                onPressed: () async {
                  final name = TextEditingController(), rel = TextEditingController();
                  final phone = TextEditingController();
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Add contact'),
                      content: Column(mainAxisSize: MainAxisSize.min, children: [
                        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
                        const SizedBox(height: 8),
                        TextField(controller: rel, decoration: const InputDecoration(labelText: 'Relationship')),
                        const SizedBox(height: 8),
                        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (+977…)')),
                      ]),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    final r = await guard(context, () => context.app.families.addEmergencyContact(widget.parentId, {
                          'name': name.text.trim(),
                          'relationship': rel.text.trim(),
                          'phone_number': phone.text.trim(),
                        }));
                    if (r != null) setState(() => _n++);
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
          ]);
        },
      );
}

class _TimelineScreen extends StatelessWidget {
  const _TimelineScreen({required this.parentId});
  final String parentId;
  static const _icons = {
    'task': Icons.check_circle_outline,
    'report': Icons.description_outlined,
    'expense': Icons.receipt_long_outlined,
    'family_confirmation': Icons.verified_outlined,
    'document': Icons.attach_file,
  };
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Care timeline')),
        body: AsyncView(
          load: () => context.app.families.timeline(parentId),
          builder: (c, items, _) => Pad(children: [
            if (items.isEmpty) const Empty('Nothing yet'),
            for (final e in items)
              ListTile(
                leading: Icon(_icons['${e['type']}'] ?? Icons.circle_outlined, color: C.primary),
                title: Text('${e['title'] ?? e['summary'] ?? e['type'] ?? ''}'),
                subtitle: Text(fmtDate(DateTime.tryParse('${e['at'] ?? ''}'))),
              ),
          ]),
        ),
      );
}

class _GrantAccessScreen extends StatefulWidget {
  const _GrantAccessScreen({required this.parentId});
  final String parentId;
  @override
  State<_GrantAccessScreen> createState() => _GrantAccessScreenState();
}

class _GrantAccessScreenState extends State<_GrantAccessScreen> {
  final phone = TextEditingController(), pname = TextEditingController();
  bool req = false, approve = false, pay = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('App access')),
        body: Pad(children: [
          TextField(controller: pname, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Parent name')),
          const SizedBox(height: 16),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Parent phone (+977…)')),
          const SizedBox(height: 8),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Can request help'), value: req, onChanged: (v) => setState(() => req = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Can approve quotes'), value: approve, onChanged: (v) => setState(() => approve = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Can pay'), value: pay, onChanged: (v) => setState(() => pay = v)),
          if (approve || pay)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Spending rights let your parent commit money.', style: TextStyle(color: C.warn)),
            ),
          const SizedBox(height: 8),
          BusyButton(
            label: 'Grant access',
            onPressed: () async {
              final r = await guard(context, () => context.app.families.grantParentAccess(
                  widget.parentId, phone.text.trim(), fullName: pname.text.trim(), canRequest: req, canApprove: approve, canPay: pay));
              if (r != null && context.mounted) {
                context.toast('Access granted');
                Navigator.pop(context);
              }
            },
          ),
        ]),
      );
}

class AddParentScreen extends StatefulWidget {
  const AddParentScreen({super.key});
  @override
  State<AddParentScreen> createState() => _AddParentScreenState();
}

class _AddParentScreenState extends State<AddParentScreen> {
  final name = TextEditingController(), phone = TextEditingController();
  final address = TextEditingController(), needs = TextEditingController(), notes = TextEditingController();
  DateTime? dob;
  String gender = 'female', lang = 'ne';
  Family? family;
  Map<String, List<String>> errs = {};

  String? _e(String k) => errs[k]?.join(' ');

  Future<void> _save() async {
    try {
      // A new account has no family yet; create one on the first parent.
      if (family == null) {
        final me = context.app.account?.fullName.trim() ?? '';
        family = await context.app.families.createFamily(me.isEmpty ? 'My family' : "$me's family");
        if (!mounted) return;
      }
      await context.app.families.registerParent({
        'family_id': family?.id,
        'full_name': name.text.trim(),
        if (dob != null) 'date_of_birth': DateFormat('yyyy-MM-dd').format(dob!),
        'gender': gender,
        'phone_number': phone.text.trim(),
        'address': address.text.trim(),
        'preferred_language': lang,
        'accessibility_needs': needs.text.trim(),
        'assistance_notes': notes.text.trim(),
      });
      if (mounted) Navigator.pop(context);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => errs = e.fieldErrors);
      if (e.fieldErrors.isEmpty) context.toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Add parent')),
        body: AsyncView<List<Family>>(
          load: context.app.families.families,
          builder: (c, fams, _) {
            final allowed = fams.where((f) => f.can(P.editParent) || f.myPermissions.isEmpty).toList();
            family ??= allowed.isNotEmpty ? allowed.first : null;
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
              if (allowed.length > 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: family?.id,
                  decoration: const InputDecoration(labelText: 'Family'),
                  items: [for (final f in allowed) DropdownMenuItem(value: f.id, child: Text(f.name))],
                  onChanged: (v) => setState(() => family = allowed.firstWhere((f) => f.id == v)),
                ),
                const SizedBox(height: 16),
              ],
              TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Full name', errorText: _e('full_name'))),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () async {
                  final x = await showDatePicker(
                      context: c,
                      initialDate: dob ?? DateTime(1955),
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now());
                  if (x != null) setState(() => dob = x);
                },
                child: Text(dob == null ? 'Date of birth' : DateFormat.yMMMd().format(dob!)),
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'female', label: Text('Female')),
                  ButtonSegment(value: 'male', label: Text('Male')),
                  ButtonSegment(value: 'other', label: Text('Other')),
                ],
                selected: {gender},
                onSelectionChanged: (s) => setState(() => gender = s.first),
              ),
              const SizedBox(height: 16),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone (+977…)', errorText: _e('phone_number'))),
              const SizedBox(height: 16),
              TextField(controller: address, decoration: InputDecoration(labelText: 'Address', errorText: _e('address'))),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ne', label: Text('नेपाली')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {lang},
                onSelectionChanged: (s) => setState(() => lang = s.first),
              ),
              const SizedBox(height: 16),
              TextField(controller: needs, maxLines: 2, decoration: const InputDecoration(labelText: 'Accessibility needs')),
              const SizedBox(height: 16),
              TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes for assistants')),
              const SizedBox(height: 24),
              BusyButton(label: 'Save', onPressed: _save),
            ]);
          },
        ),
      );
}

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key, required this.family});
  final Family family;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(family.name)),
        body: AsyncView(
          load: () => context.app.families.members(family.id),
          builder: (c, members, reload) => Pad(children: [
            for (final m in members)
              Row2(
                title: '${m['full_name'] ?? m['user_name'] ?? m['email'] ?? ''}',
                subtitle: '${m['role'] ?? ''}'.replaceAll('_', ' '),
              ),
            if (family.can(P.inviteMembers))
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: OutlinedButton(onPressed: () => _invite(c), child: const Text('Invite')),
              ),
          ]),
        ),
      );

  Future<void> _invite(BuildContext c) async {
    final email = TextEditingController();
    String role = 'viewer';
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Invite'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: role,
              items: const [
                DropdownMenuItem(value: 'administrator', child: Text('Administrator')),
                DropdownMenuItem(value: 'request_manager', child: Text('Request manager')),
                DropdownMenuItem(value: 'viewer', child: Text('Viewer')),
              ],
              onChanged: (v) => set(() => role = v!),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
          ],
        ),
      ),
    );
    if (ok == true && c.mounted) {
      final r = await guard(c, () => c.app.families.invite(family.id, email: email.text.trim(), role: role));
      if (r != null && c.mounted) {
        final link = r['link']?.toString();
        c.toast(link == null ? 'Invitation sent' : 'Invitation sent: $link');
      }
    }
  }
}
