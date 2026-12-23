import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../../../core/services/reverse_address_service.dart';
import 'kostku_location_map.dart';
import 'location_accuracy.dart';

class TenantSearchLocation {
  const TenantSearchLocation({required this.area, this.device, this.place});
  final String area;
  final DeviceLocation? device;
  final PlaceSelection? place;
}

class TenantLocationView extends StatefulWidget {
  const TenantLocationView({
    super.key,
    required this.reader,
    this.placeReader,
    this.addressReader,
    this.initialArea = '',
    this.initialDevice,
    this.initialPlace,
    this.loadMapTiles = true,
  });

  final LocationReader reader;
  final PlaceSearchReader? placeReader;
  final ReverseAddressReader? addressReader;
  final String initialArea;
  final DeviceLocation? initialDevice;
  final PlaceSelection? initialPlace;
  final bool loadMapTiles;

  @override
  State<TenantLocationView> createState() => _TenantLocationViewState();
}

class _TenantLocationViewState extends State<TenantLocationView> {
  late final TextEditingController _query;
  final GlobalKey _mapSection = GlobalKey();
  DeviceLocation? _device;
  DeviceLocation? _broadCandidate;
  PlaceSelection? _place;
  List<PlaceSelection> _matches = const [];
  bool _busy = false;
  bool _gpsBusy = false;
  bool _pickOnMap = false;
  String? _message;
  int _mapRevision = 0;
  bool _addressBusy = false;
  String? _addressMessage;
  String? _addressSource;

  ReverseAddressReader get _addressReader =>
      widget.addressReader ?? ReverseAddressService.shared;

  void _clearAddressStatus() {
    _addressMessage = null;
    _addressSource = null;
    _addressBusy = false;
  }

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialArea);
    _place = widget.initialPlace?.isValid == true ? widget.initialPlace : null;
    _device = _place == null && isNearbyLocationUsable(widget.initialDevice)
        ? widget.initialDevice
        : null;
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _detect() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _gpsBusy = true;
      _message = null;
      _clearAddressStatus();
      _place = null;
      _device = null; // Do not retain an older fix as the current GPS.
      _broadCandidate = null;
      _matches = const [];
      _pickOnMap = false;
    });
    try {
      final result = await widget.reader.locate();
      if (!mounted) {
        return;
      }
      if (!hasMapLocation(result)) {
        setState(
          () => _message = 'Koordinat perangkat tidak valid. Cari tempat atau pilih titik pada peta.',
        );
        return;
      }
      if (needsBroadPreview(result)) {
        // No rejection: give the user an explicit preview so a 200 km
        // estimate cannot silently jump the map to another city.
        setState(() {
          _broadCandidate = result;
          _place = null;
        });
      } else {
        _showDevice(result);
      }
    } on DeviceLocationException catch (e) {
      if (mounted) {
        setState(() => _message = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Lokasi gagal diperoleh. Peta tidak dipindahkan. Cari tempat atau pilih titik pada peta.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _gpsBusy = false;
        });
      }
    }
  }

  void _showDevice(DeviceLocation result) {
    setState(() {
      _clearAddressStatus();
      _device = result;
      _broadCandidate = null;
      _place = null;
      _mapRevision++;
      _query.text = result.area ?? '';
    });
    _revealMap();
    if (result.address == null &&
        _addressReader.available &&
        _addressReader.requiresOnlineConsent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_device, result) && !_busy && !_addressBusy) {
          _lookupAddress();
        }
      });
    }
  }

  Future<void> _search() async {
    if (_busy) {
      return;
    }
    final input = _query.text.trim();
    if (input.length < 3) {
      setState(() => _message = 'Masukkan nama wilayah minimal 3 karakter.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
      _matches = const [];
      _pickOnMap = false;
      _clearAddressStatus();
      _device = null;
      _broadCandidate = null;
      _place = null;
    });
    try {
      final service = widget.placeReader ?? PlaceSearchService.shared;
      final found = await service.search(input);
      if (!mounted) {
        return;
      }
      setState(() {
        _matches = found.where((p) => p.isValid).toList(growable: false);
        if (_matches.isEmpty) {
          _message = 'Belum ada hasil dengan wilayah yang terverifikasi. Coba nama desa dan kode pos, atau cari kecamatan lalu pilih titik pada peta.';
        }
      });
    } on PlaceSearchException catch (e) {
      if (mounted) {
        setState(() => _message = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Pencarian gagal. Pilih titik pada peta.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _revealMap() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _mapSection.currentContext;
      if (mounted && target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 200),
          alignment: 0.08,
        );
      }
    });
  }

  void _choose(PlaceSelection place) {
    if (_busy || !place.isValid) {
      return;
    }
    setState(() {
      _clearAddressStatus();
      _place = place;
      _device = null;
      _broadCandidate = null;
      _matches = const [];
      _message = null;
      _pickOnMap = false;
      _query.text = place.manualPoint ? '' : place.label;
      _mapRevision++;
    });
    _revealMap();
  }

  void _choosePoint(LatLng point) {
    _choose(
      PlaceSelection(
        name: 'Titik pilihan',
        label: 'Titik yang Anda pilih pada peta',
        latitude: point.latitude,
        longitude: point.longitude,
        manualPoint: true,
      ),
    );
  }

  Future<void> _lookupAddress() async {
    if (_busy || _addressBusy) {
      return;
    }
    final device = _device;
    final place = _place;
    final latitude = device?.latitude ?? place?.latitude;
    final longitude = device?.longitude ?? place?.longitude;
    if (latitude == null || longitude == null || !_addressReader.available) {
      return;
    }
    if (_addressReader.requiresOnlineConsent) {
      final allowed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cari alamat dari koordinat?'),
          content: const Text(
            'Koordinat terpilih akan dikirim ke layanan alamat Photon (Komoot) atau Geoapify jika dikonfigurasi. Lanjutkan hanya jika Anda setuju membagikan titik ini. Untuk titik pribadi, Anda dapat membatalkan dan tetap menggunakan koordinat.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cari alamat'),
            ),
          ],
        ),
      );
      if (!mounted ||
          allowed != true ||
          !identical(_device, device) ||
          !identical(_place, place)) {
        return;
      }
    }
    setState(() {
      _addressBusy = true;
      _addressMessage = null;
    });
    try {
      final result = await _addressReader.reverse(latitude, longitude);
      if (!mounted ||
          !identical(_device, device) ||
          !identical(_place, place)) {
        return;
      }
      setState(() {
        _addressBusy = false;
        if (result == null) {
          _addressMessage = 'Alamat belum ditemukan. Koordinat tetap tersedia.';
          return;
        }
        _addressSource = result.source;
        if (device != null) {
          _device = DeviceLocation(
            latitude: device.latitude,
            longitude: device.longitude,
            accuracy: device.accuracy,
            address: result.address,
            area: result.area ?? device.area,
            approximatePermission: device.approximatePermission,
          );
        } else if (place != null) {
          _place = PlaceSelection(
            name: place.name,
            label: result.address,
            latitude: place.latitude,
            longitude: place.longitude,
            bounds: place.bounds,
            manualPoint: place.manualPoint,
            isArea: place.isArea,
            matchNote: place.matchNote,
            administrativeNames: place.administrativeNames,
            administrativeReference: place.administrativeReference,
          );
        }
      });
    } catch (_) {
      if (!mounted ||
          !identical(_device, device) ||
          !identical(_place, place)) {
        return;
      }
      setState(() {
        _addressBusy = false;
        _addressMessage = 'Layanan alamat belum berhasil merespons. Titik tidak berubah; coba lagi nanti atau gunakan koordinat ini.';
      });
    }
  }

  Future<void> _copyCoordinates(double latitude, double longitude) async {
    try {
      await Clipboard.setData(
        ClipboardData(
          text:
              '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Koordinat disalin.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Koordinat tidak dapat disalin otomatis.'),
          ),
        );
      }
    }
  }

  Widget _locationDetails(double latitude, double longitude, String? address) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detail lokasi',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Text('Lintang (latitude): ${latitude.toStringAsFixed(6)}'),
            Text('Bujur (longitude): ${longitude.toStringAsFixed(6)}'),
            const SizedBox(height: 8),
            Text(
              'Titik koordinat',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            SelectableText(
              '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
            ),
            TextButton.icon(
              onPressed: () => _copyCoordinates(latitude, longitude),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Salin koordinat'),
            ),
            const Divider(),
            Text(
              'Alamat lengkap / terdekat',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(address ?? 'Alamat otomatis belum tersedia.'),
            if (_addressSource != null)
              Text(
                'Sumber alamat: $_addressSource',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else if (_place?.administrativeReference case final reference?)
              Text(
                'Sumber kecamatan: $reference',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (_addressBusy)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (_addressMessage != null)
              Text(_addressMessage!, style: TextStyle(color: colors.error)),
            if (address == null || _place?.manualPoint == true)
              if (_addressReader.available)
                OutlinedButton.icon(
                  onPressed: _busy || _addressBusy ? null : _lookupAddress,
                  icon: const Icon(Icons.place_outlined),
                  label: Text(
                    _addressBusy ? 'Mencari alamat...' : 'Cari alamat lengkap',
                  ),
                )
              else
                const Text(
                  'Layanan alamat belum dikonfigurasi. Titik koordinat tetap dapat digunakan.',
                ),
            const Text(
              'Alamat mengikuti data penyedia dan mungkin tidak mencakup nomor rumah.',
            ),
          ],
        ),
      ),
    );
  }

  void _apply() {
    final place = _place;
    final device = _device;
    if (_busy) {
      return;
    }
    if (place != null && place.isValid) {
      Navigator.pop(
        context,
        TenantSearchLocation(area: place.filterName, place: place),
      );
    } else if (isNearbyLocationUsable(device)) {
      Navigator.pop(context, TenantSearchLocation(area: '', device: device));
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = _device;
    final place = _place;
    final candidate = _broadCandidate;
    final selected = place != null || hasMapLocation(device);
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
                'Pilih lokasi pencarian',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _detect,
                icon: _gpsBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: Text(
                  _gpsBusy
                      ? 'Mencari lokasi terbaik...'
                      : 'Gunakan lokasi saya',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _query,
                enabled: !_busy,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {
                  _matches = const [];
                  _message = null;
                  _clearAddressStatus();
                  // A changed query is not yet a verified selection.
                  if (_place != null ||
                      _device != null ||
                      _broadCandidate != null) {
                    _mapRevision++;
                  }
                  _device = null;
                  _broadCandidate = null;
                  _place = null;
                }),
                onSubmitted: (_) => _search(),
                decoration: const InputDecoration(
                  labelText: 'Cari desa, kecamatan, kota atau tempat umum',
                  hintText: 'Peterongan, Jombang, Jawa Timur',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _search,
                icon: const Icon(Icons.search),
                label: Text(
                  _busy && !_gpsBusy ? 'Mencari...' : 'Cari lokasi di peta',
                ),
              ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_message!, style: TextStyle(color: colors.error)),
                ),
              if (_matches.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Pilih hasil yang benar. Periksa nama wilayah lengkap.',
                ),
                for (final match in _matches)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(match.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(match.label),
                          if (match.administrativeReference != null)
                            Text(
                              match.administrativeReference!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (match.matchNote != null)
                            Text(
                              match.matchNote!,
                              style: TextStyle(color: colors.error),
                            ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy ? null : () => _choose(match),
                    ),
                  ),
              ],
              if (candidate != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Perangkat menemukan perkiraan yang sangat luas: sekitar ${formatLocationAccuracy(candidate.accuracy)}. Lokasi ini tersedia, tetapi mungkin jauh dari posisi sebenarnya.',
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _showDevice(candidate),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Tampilkan perkiraan pada peta'),
                ),
              ],
              const SizedBox(height: 16),
              KeyedSubtree(
                key: _mapSection,
                child: KostKuLocationMap(
                  key: ValueKey(_mapRevision),
                  device: device,
                  place: place,
                  onPointTap: _pickOnMap && !_busy ? _choosePoint : null,
                  loadTiles: widget.loadMapTiles,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _pickOnMap = !_pickOnMap),
                icon: const Icon(Icons.pin_drop_outlined),
                label: Text(
                  _pickOnMap ? 'Batalkan pilih titik' : 'Pilih titik pada peta',
                ),
              ),
              if (!selected && candidate == null)
                const Text(
                  'Peta awal/terakhir; belum ada lokasi pencarian yang dipilih.',
                ),
              if (_pickOnMap)
                const Text(
                  'Geser dan perbesar peta, lalu ketuk tempat yang ingin Anda jadikan titik pencarian.',
                ),
              if (device != null && isNearbyLocationUsable(device)) ...[
                const SizedBox(height: 12),
                Text(
                  isPreciseDeviceLocation(device)
                      ? 'Lokasi perangkat diterima'
                      : 'Lokasi perkiraan perangkat',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Akurasi perkiraan: ${formatLocationAccuracy(device.accuracy)}',
                ),
                _locationDetails(
                  device.latitude,
                  device.longitude,
                  device.address,
                ),
                if (!isPreciseDeviceLocation(device))
                  const Text(
                    'Lingkaran menunjukkan ketidakpastian lokasi. Gunakan jika sesuai, atau perbaiki dengan memilih titik pada peta.',
                  ),
              ],
              if (place != null) ...[
                const SizedBox(height: 12),
                Text(
                  place.manualPoint
                      ? 'Titik pilihan manual (bukan GPS)'
                      : 'Tempat pilihan (bukan GPS)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (place.matchNote != null)
                  Text(place.matchNote!, style: TextStyle(color: colors.error)),
                _locationDetails(
                  place.latitude,
                  place.longitude,
                  place.manualPoint &&
                          place.label == 'Titik yang Anda pilih pada peta'
                      ? null
                      : place.label,
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: !_busy && selected ? _apply : null,
                child: Text(
                  device != null && !isPreciseDeviceLocation(device)
                      ? 'Gunakan perkiraan lokasi ini'
                      : 'Terapkan lokasi terpilih',
                ),
              ),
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
              const SizedBox(height: 12),
              const Text(
                'Pencarian nama tempat menggunakan Photon dan data © OpenStreetMap contributors. Gunakan nama wilayah atau tempat umum; jangan masukkan data pribadi. Peta memuat wilayah yang sedang dilihat dari penyedia tile.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
