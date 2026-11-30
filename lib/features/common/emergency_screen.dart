import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';

/// Confirm the number with operations before release.
const emergencyNumber = String.fromEnvironment('EMERGENCY_NUMBER', defaultValue: '100');

const _cats = {
  'medical_emergency': 'Medical emergency',
  'parent_unreachable': 'Parent unreachable',
  'accident_injury': 'Accident or injury',
  'hospital_admission': 'Hospital admission',
  'assistant_safety': 'Assistant safety',
  'other_urgent': 'Other urgent',
};

class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key, this.parentId, this.taskId});
  final String? parentId, taskId;
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  String cat = 'medical_emergency';
  final desc = TextEditingController();
  bool shareLoc = false;
  String? sentDisclaimer;

  Future<void> _send() async {
    double? lat, lng;
    if (shareLoc) {
      try {
        var p = await Geolocator.checkPermission();
        if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
        final pos = await Geolocator.getCurrentPosition(timeLimit: const Duration(seconds: 8));
        lat = pos.latitude;
        lng = pos.longitude;
      } catch (_) {}
    }
    if (!mounted) return;
    final r = await guard(context, () => context.app.common.reportEmergency(
        parent: widget.parentId, task: widget.taskId,
        category: cat, description: desc.text.trim(), lat: lat, lng: lng));
    if (r != null && mounted) {
      setState(() => sentDisclaimer = '${r['disclaimer'] ?? ''}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Emergency')),
        body: sentDisclaimer != null
            ? Pad(children: [
                const SizedBox(height: 24),
                const Icon(Icons.check_circle, color: C.ok, size: 56),
                const SizedBox(height: 16),
                const Text('Report sent', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 24),
                EmergencyDisclaimer(text: sentDisclaimer!, number: emergencyNumber),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
              ])
            : AsyncView<String>(
                load: context.app.common.emergencyDisclaimer,
                builder: (c, text, _) => Pad(children: [
                  EmergencyDisclaimer(text: text, number: emergencyNumber),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: cat,
                    items: [
                      for (final e in _cats.entries
                          .where((e) => widget.taskId != null || e.key != 'assistant_safety'))
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => cat = v!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                      controller: desc,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'What happened?')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: shareLoc,
                    onChanged: (v) => setState(() => shareLoc = v),
                    title: const Text('Share my location'),
                  ),
                  const SizedBox(height: 8),
                  BusyButton(label: 'Send report', onPressed: _send),
                ]),
              ),
      );
}
