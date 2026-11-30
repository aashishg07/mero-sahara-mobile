import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../src/core/api_client.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/location_picker.dart';
import '../../src/ui/theme.dart';

/// Family / parent view: where is the assistant, and when will they arrive?
class TrackAssistantScreen extends StatefulWidget {
  const TrackAssistantScreen({super.key, required this.taskId});
  final String taskId;
  @override
  State<TrackAssistantScreen> createState() => _TrackAssistantScreenState();
}

class _TrackAssistantScreenState extends State<TrackAssistantScreen> {
  final _map = MapController();
  J? data;
  String? error;
  Timer? _poll;
  bool _fitted = false;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  LatLng? _pt(dynamic m) {
    if (m is! Map) return null;
    final la = double.tryParse('${m['latitude']}'), lo = double.tryParse('${m['longitude']}');
    return la == null || lo == null ? null : LatLng(la, lo);
  }

  Future<void> _load() async {
    try {
      final d = await context.app.tasks.tracking(widget.taskId);
      if (!mounted) return;
      setState(() {
        data = d;
        error = null;
      });
      if (d['phase'] != 'on_the_way') _poll?.cancel();
      _fit();
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  void _fit() {
    final me = _pt(data?['latest']), dest = _pt(data?['destination']);
    if (_fitted || me == null) return;
    _fitted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (dest == null) {
        _map.move(me, 15);
      } else {
        _map.fitCamera(CameraFit.coordinates(
            coordinates: [me, dest], padding: const EdgeInsets.fromLTRB(48, 48, 48, 220), maxZoom: 16));
      }
    });
  }

  String _phaseText(String phase) => switch (phase) {
        'on_the_way' => 'On the way',
        'arrived' => 'Arrived',
        'not_started' => 'Not left yet',
        _ => 'Tracking closed',
      };

  @override
  Widget build(BuildContext context) {
    final d = data;
    final phase = '${d?['phase'] ?? ''}';
    final me = _pt(d?['latest']);
    final dest = _pt(d?['destination']);
    final a = d?['assistant'] as Map?;
    final eta = d?['eta_minutes'];
    final dist = d?['distance_m'];
    final updated = DateTime.tryParse('${(d?['latest'] as Map?)?['recorded_at'] ?? ''}');
    final center = me ?? dest ?? kDefaultMapCenter;
    return Scaffold(
      appBar: AppBar(title: const Text('Track assistant')),
      body: d == null
          ? (error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
              : const Center(child: CircularProgressIndicator()))
          : Stack(children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(initialCenter: center, initialZoom: 14),
                children: [
                  TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'np.com.merosahara.mero_sahara_app'),
                  if (me != null && dest != null)
                    PolylineLayer(polylines: [
                      Polyline(points: [me, dest], strokeWidth: 3, color: C.primary.withValues(alpha: 0.5)),
                    ]),
                  MarkerLayer(markers: [
                    if (dest != null)
                      Marker(
                        point: dest,
                        width: 40,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: const Icon(Icons.location_pin, size: 40, color: C.primaryDark),
                      ),
                    if (me != null)
                      Marker(
                        point: me,
                        width: 44,
                        height: 44,
                        child: Container(
                          decoration: BoxDecoration(
                            color: C.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
                          ),
                          child: const Icon(Icons.directions_walk, color: Colors.white, size: 22),
                        ),
                      ),
                  ]),
                  const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
                ],
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text('${a?['full_name'] ?? 'Assistant'} · ${_phaseText(phase)}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          if (a?['phone_number'] != null)
                            IconButton.filledTonal(
                              tooltip: 'Call',
                              onPressed: () => callPhone('${a!['phone_number']}'),
                              icon: const Icon(Icons.phone),
                            ),
                        ]),
                        const SizedBox(height: 4),
                        if (phase == 'on_the_way' && eta != null)
                          Text(eta == 0 ? 'Almost there' : 'About $eta min away',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.primary)),
                        if (phase == 'on_the_way' && dist != null)
                          Text('${(dist as num) >= 1000 ? '${(dist / 1000).toStringAsFixed(1)} km' : '$dist m'} in a straight line · time is an estimate',
                              style: const TextStyle(color: C.muted)),
                        if (phase == 'on_the_way' && me == null)
                          const Text('Waiting for the first location…', style: TextStyle(color: C.muted)),
                        if (phase == 'arrived') const Text('The assistant has arrived. Live location is no longer shared.'),
                        if (phase == 'not_started')
                          const Text('You can follow them here once they tap “Start trip”.', style: TextStyle(color: C.muted)),
                        if (updated != null && phase == 'on_the_way')
                          Text('Updated ${TimeOfDay.fromDateTime(updated.toLocal()).format(context)}',
                              style: const TextStyle(color: C.muted, fontSize: 12)),
                        if ((d['destination_address'] ?? '').toString().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('To: ${d['destination_address']}',
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }
}

/// Assistant side, shown while on the way: streams the position to the server
/// (every few seconds while this screen is open) until they report arrival.
class TripSharing extends StatefulWidget {
  const TripSharing({super.key, required this.taskId});
  final String taskId;
  @override
  State<TripSharing> createState() => _TripSharingState();
}

class _TripSharingState extends State<TripSharing> {
  StreamSubscription<Position>? _sub;
  DateTime? _lastSent;
  String _state = 'Starting…';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (mounted) setState(() => _state = 'Location permission is off — the family cannot follow you.');
      return;
    }
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 15),
    ).listen(_send, onError: (_) {
      if (mounted) setState(() => _state = 'Cannot read your location right now.');
    });
    if (mounted) setState(() => _state = 'Sharing your live location with the family.');
  }

  Future<void> _send(Position p) async {
    final now = DateTime.now();
    if (_lastSent != null && now.difference(_lastSent!) < const Duration(seconds: 8)) return;
    _lastSent = now;
    try {
      await context.app.tasks.sendLocation(widget.taskId, p.latitude, p.longitude);
      if (mounted) setState(() => _state = 'Sharing your live location with the family.');
    } on ApiError catch (e) {
      if (e.status == 409) await _sub?.cancel(); // arrived or task changed
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Soft(
          child: Row(children: [
            const Icon(Icons.share_location, color: C.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('On the way', style: TextStyle(fontWeight: FontWeight.w700)),
                Text('$_state Keep this screen open until you tap “I have arrived”.',
                    style: const TextStyle(fontSize: 13)),
              ]),
            ),
          ]),
        ),
      );
}

/// Current position for "Start trip" (asks for permission).
Future<LatLng?> tripPosition(BuildContext c) => currentLocation(c);
