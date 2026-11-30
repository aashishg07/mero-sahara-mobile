import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'kit.dart';
import 'theme.dart';

/// Kathmandu — where the map opens when nothing better is known.
const kDefaultMapCenter = LatLng(27.7172, 85.3240);

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'np.com.merosahara.mero_sahara_app';

class PickedLocation {
  const PickedLocation(this.point, {this.address});
  final LatLng point;
  final String? address;
}

/// Best-effort reverse geocoding via OSM Nominatim (no key; max ~1 req/s).
Future<String?> reverseGeocode(LatLng p) async {
  try {
    final r = await Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
      headers: {'User-Agent': _userAgent},
    )).get('https://nominatim.openstreetmap.org/reverse', queryParameters: {
      'lat': p.latitude,
      'lon': p.longitude,
      'format': 'jsonv2',
      'zoom': 18,
    });
    final name = (r.data is Map) ? r.data['display_name']?.toString() : null;
    return (name == null || name.isEmpty) ? null : name;
  } catch (_) {
    return null;
  }
}

Future<LatLng?> currentLocation(BuildContext context) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (context.mounted) context.toast('Turn on location to use your current position.');
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (context.mounted) context.toast('Location permission is needed for this.');
      return null;
    }
    final pos = await Geolocator.getCurrentPosition(timeLimit: const Duration(seconds: 10));
    return LatLng(pos.latitude, pos.longitude);
  } catch (_) {
    if (context.mounted) context.toast('Could not get your location.');
    return null;
  }
}

/// Full-screen map: drag the map under the fixed pin, then confirm.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial});
  final LatLng? initial;
  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _map = MapController();
  late LatLng _center = widget.initial ?? kDefaultMapCenter;
  String? _address;
  bool _looking = false;
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _lookup();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _lookup() {
    _debounce?.cancel();
    setState(() => _looking = true);
    _debounce = Timer(const Duration(milliseconds: 900), () async {
      final mine = ++_seq;
      final a = await reverseGeocode(_center);
      if (!mounted || mine != _seq) return;
      setState(() {
        _address = a;
        _looking = false;
      });
    });
  }

  Future<void> _gotoMe() async {
    final p = await currentLocation(context);
    if (p == null || !mounted) return;
    _map.move(p, 17);
    setState(() => _center = p);
    _lookup();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose location')),
        body: Stack(children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: widget.initial == null ? 13 : 17,
              onPositionChanged: (camera, hasGesture) {
                _center = camera.center;
                if (hasGesture) _lookup();
              },
            ),
            children: [
              TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
              const RichAttributionWidget(attributions: [
                TextSourceAttribution('OpenStreetMap contributors'),
              ]),
            ],
          ),
          // Pin tip sits on the map centre.
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 48),
                child: Icon(Icons.location_pin, size: 48, color: C.primary),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: FloatingActionButton.small(
              heroTag: 'me',
              backgroundColor: Colors.white,
              foregroundColor: C.primary,
              tooltip: 'Use my location',
              onPressed: _gotoMe,
              child: const Icon(Icons.my_location),
            ),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Move the map to place the pin on the exact spot.',
                  style: TextStyle(color: C.muted, fontSize: 12)),
              const SizedBox(height: 6),
              Text(
                _looking ? 'Finding address…' : (_address ?? 'Address not found — you can type it after.'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              BusyButton(
                label: 'Use this location',
                onPressed: () async =>
                    Navigator.pop(context, PickedLocation(_center, address: _looking ? null : _address)),
              ),
            ]),
          ),
        ),
      );
}

/// Small non-interactive map preview with a pin.
class MapPreview extends StatelessWidget {
  const MapPreview({super.key, required this.point, this.height = 140});
  final LatLng point;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            key: ValueKey(point),
            options: MapOptions(
              initialCenter: point,
              initialZoom: 16,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
              MarkerLayer(markers: [
                Marker(
                  point: point,
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter,
                  child: const Icon(Icons.location_pin, size: 40, color: C.primary),
                ),
              ]),
            ],
          ),
        ),
      );
}
