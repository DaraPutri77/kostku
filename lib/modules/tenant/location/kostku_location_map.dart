import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/device_location_service.dart';
import 'location_accuracy.dart';

/// A geographic property marker. Never infer coordinates from a listing name.
class KostKuMapPin {
  const KostKuMapPin({required this.point, required this.label, this.onTap});

  final LatLng point;
  final String label;
  final VoidCallback? onTap;
}

/// Shared map surface, also reusable in the future owner property form.
/// Panning the map does not change the device location or create a property.
class KostKuLocationMap extends StatefulWidget {
  const KostKuLocationMap({
    super.key,
    this.device,
    this.pins = const [],
    this.height = 330,
    this.loadTiles = true,
  });

  final DeviceLocation? device;
  final List<KostKuMapPin> pins;
  final double height;

  /// False only in automated tests; no external tile requests in widget tests.
  final bool loadTiles;

  @override
  State<KostKuLocationMap> createState() => _KostKuLocationMapState();
}

class _KostKuLocationMapState extends State<KostKuLocationMap> {
  // Initial viewport only. It is not a property or user marker.
  static const _jombangViewport = LatLng(-7.545, 112.233);
  static const _tileUrl = String.fromEnvironment(
    'KOSTKU_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  static const _attribution = String.fromEnvironment(
    'KOSTKU_TILE_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors',
  );
  static const _attributionUrl = String.fromEnvironment(
    'KOSTKU_TILE_ATTRIBUTION_URL',
    defaultValue: 'https://www.openstreetmap.org/copyright',
  );

  final MapController _controller = MapController();
  bool _ready = false;
  bool _tileError = false;
  bool _errorScheduled = false;

  LatLng? get _devicePoint {
    final location = widget.device;
    if (location == null || !hasMapLocation(location)) return null;
    return LatLng(location.latitude, location.longitude);
  }

  List<KostKuMapPin> get _pins => widget.pins
      .where((pin) => isMapCoordinate(pin.point.latitude, pin.point.longitude))
      .toList(growable: false);

  List<LatLng> get _points {
    final position = _devicePoint;
    return [if (position != null) position, for (final pin in _pins) pin.point];
  }

  LatLng get _center =>
      _devicePoint ?? (_pins.isNotEmpty ? _pins.first.point : _jombangViewport);
  double get _zoom => _devicePoint != null
      ? locationMapZoom(widget.device)
      : _pins.isNotEmpty
      ? 15
      : 12;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onReady() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  void _zoomBy(double delta) {
    if (!_ready) return;
    final camera = _controller.camera;
    _controller.move(
      camera.center,
      (camera.zoom + delta).clamp(3.0, 18.0).toDouble(),
    );
  }

  void _recenter() {
    if (!_ready) return;
    final points = _points;
    if (_devicePoint == null && points.length > 1) {
      _controller.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(36),
          maxZoom: 16,
          minZoom: 3,
        ),
      );
      return;
    }
    _controller.move(_center, _zoom);
  }

  void _onTileError() {
    if (_tileError || _errorScheduled) return;
    _errorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _errorScheduled = false;
      if (mounted) setState(() => _tileError = true);
    });
  }

  Future<void> _openAttribution() async {
    try {
      final opened = await launchUrl(
        Uri.parse(_attributionUrl),
        mode: LaunchMode.externalApplication,
      );
      if (opened || !mounted) return;
    } catch (_) {
      if (!mounted) return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Lisensi peta: $_attributionUrl')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final point = _devicePoint;
    final good = isNearbyLocationUsable(widget.device);
    final accuracy = widget.device?.accuracy;
    final tone = good ? const Color(0xFF1674D1) : const Color(0xFFD29317);
    final points = _points;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: colors.surfaceContainerHighest,
                    child: FlutterMap(
                      mapController: _controller,
                      options: MapOptions(
                        initialCenter: _center,
                        initialZoom: _zoom,
                        initialCameraFit: points.length > 1
                            ? CameraFit.coordinates(
                                coordinates: points,
                                padding: const EdgeInsets.all(36),
                                maxZoom: 16,
                                minZoom: 3,
                              )
                            : null,
                        minZoom: 3,
                        maxZoom: 18,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                        onMapReady: _onReady,
                      ),
                      children: [
                        if (widget.loadTiles)
                          TileLayer(
                            urlTemplate: _tileUrl,
                            userAgentPackageName: 'com.example.kostku',
                            panBuffer: 0,
                            keepBuffer: 1,
                            maxNativeZoom: 19,
                            errorTileCallback: (_, _, _) => _onTileError(),
                          ),
                        if (point != null && accuracy != null && accuracy > 0)
                          CircleLayer(
                            circles: [
                              CircleMarker(
                                point: point,
                                radius: accuracy,
                                useRadiusInMeter: true,
                                color: tone.withValues(alpha: 0.13),
                                borderColor: tone.withValues(alpha: 0.75),
                                borderStrokeWidth: 2,
                              ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            if (point != null)
                              Marker(
                                point: point,
                                width: 38,
                                height: 38,
                                child: Tooltip(
                                  message: good
                                      ? 'Perkiraan lokasi Anda'
                                      : 'Lokasi perkiraan, akurasi rendah',
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                      border: Border.all(color: tone, width: 3),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x30000000),
                                          blurRadius: 5,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      good
                                          ? Icons.my_location
                                          : Icons.location_searching,
                                      color: tone,
                                      size: 21,
                                    ),
                                  ),
                                ),
                              ),
                            for (final pin in _pins)
                              Marker(
                                point: pin.point,
                                width: 42,
                                height: 46,
                                alignment: Alignment.topCenter,
                                child: Tooltip(
                                  message: pin.label,
                                  child: GestureDetector(
                                    onTap: pin.onTap,
                                    child: Icon(
                                      Icons.location_on,
                                      size: 42,
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: Material(
                    color: colors.surface,
                    elevation: 2,
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Perbesar peta',
                          onPressed: _ready ? () => _zoomBy(1) : null,
                          icon: const Icon(Icons.add),
                        ),
                        IconButton(
                          tooltip: 'Perkecil peta',
                          onPressed: _ready ? () => _zoomBy(-1) : null,
                          icon: const Icon(Icons.remove),
                        ),
                        IconButton(
                          tooltip: 'Pusatkan peta',
                          onPressed: _ready ? _recenter : null,
                          icon: const Icon(Icons.center_focus_strong),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Material(
                    color: colors.surface.withValues(alpha: 0.94),
                    child: InkWell(
                      onTap: () => unawaited(_openAttribution()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          _attribution,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 11,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_tileError)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Sebagian ubin peta gagal dimuat. Periksa internet; pencarian manual tetap tersedia.',
            ),
          ),
        if (point == null && _pins.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Peta area awal Jombang. Belum ada titik lokasi yang dipilih.',
            ),
          ),
      ],
    );
  }
}
