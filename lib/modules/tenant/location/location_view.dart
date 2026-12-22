import 'package:flutter/material.dart';

import '../../../core/services/device_location_service.dart';
import 'kostku_location_map.dart';
import 'location_accuracy.dart';

class TenantSearchLocation {
  const TenantSearchLocation({required this.area, this.device});
  final String area;
  final DeviceLocation? device;
}

class TenantLocationView extends StatefulWidget {
  const TenantLocationView({
    super.key,
    required this.reader,
    this.initialArea = '',
    this.initialDevice,
    this.loadMapTiles = true,
  });

  final LocationReader reader;
  final String initialArea;
  final DeviceLocation? initialDevice;
  final bool loadMapTiles;

  @override
  State<TenantLocationView> createState() => _TenantLocationViewState();
}

class _TenantLocationViewState extends State<TenantLocationView> {
  late final TextEditingController _area;
  DeviceLocation? _device;
  bool _busy = false;
  String? _error;
  int _mapRevision = 0;

  DeviceLocation? get _usableDevice =>
      isNearbyLocationUsable(_device) ? _device : null;

  @override
  void initState() {
    super.initState();
    _area = TextEditingController(text: widget.initialArea);
    _device = widget.initialDevice;
  }

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _detect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _device = null;
      _mapRevision++;
    });
    try {
      final result = await widget.reader.locate();
      if (!mounted) return;
      if (!hasMapLocation(result)) {
        setState(
          () => _error =
              'Titik lokasi tidak valid. Coba lagi atau isi area manual.',
        );
        return;
      }
      setState(() {
        _device = result;
        _mapRevision++;
        if (isNearbyLocationUsable(result) &&
            result.area != null &&
            result.area!.trim().isNotEmpty) {
          _area.text = result.area!;
        }
      });
    } on DeviceLocationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Lokasi gagal dideteksi. Gunakan pencarian manual.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = _device;
    final good = _usableDevice != null;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Tentukan lokasi')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Cari kost di area pilihan',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Lihat peta dan gunakan lokasi perangkat atau isi area secara manual.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _detect,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: Text(
                  _busy ? 'Mendeteksi lokasi...' : 'Gunakan lokasi saya',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: colors.error)),
              ],
              const SizedBox(height: 16),
              KostKuLocationMap(
                key: ValueKey(_mapRevision),
                device: device,
                loadTiles: widget.loadMapTiles,
              ),
              const SizedBox(height: 8),
              const Text(
                'Peta online memuat wilayah yang ditampilkan dari penyedia peta.',
              ),
              if (device != null) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          good
                              ? 'Lokasi perangkat terdeteksi'
                              : 'Lokasi perkiraan kurang akurat',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          device.address ?? 'Alamat belum tersedia di perangkat ini. Isi kota/kecamatan di bawah.',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Akurasi perkiraan: ${formatLocationAccuracy(device.accuracy)}',
                        ),
                        if (!good) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Akurasi melebihi 1 km. Titik ini tidak dipakai untuk pengurutan kost terdekat. Coba lagi atau gunakan area manual.',
                            style: TextStyle(color: colors.error),
                          ),
                        ],
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('Detail koordinat'),
                          children: [
                            Text(
                              'Lintang: ${device.latitude.toStringAsFixed(6)}',
                            ),
                            Text(
                              'Bujur: ${device.longitude.toStringAsFixed(6)}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _area,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Kota atau kecamatan',
                  hintText: 'Contoh: Jombang',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy || _area.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(
                        context,
                        TenantSearchLocation(
                          area: _area.text.trim(),
                          device: _usableDevice,
                        ),
                      ),
                child: const Text('Terapkan area'),
              ),
              if (device != null) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy || !good
                      ? null
                      : () => Navigator.pop(
                          context,
                          TenantSearchLocation(area: '', device: _usableDevice),
                        ),
                  child: const Text('Gunakan titik GPS tanpa filter area'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.pop(
                        context,
                        const TenantSearchLocation(area: ''),
                      ),
                child: const Text('Semua area'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
