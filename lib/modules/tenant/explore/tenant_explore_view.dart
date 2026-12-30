import 'dart:async';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../../../widgets/dashboard_components.dart';
import '../location/location_view.dart';
import '../location/location_accuracy.dart';
import 'explore_filter.dart';
import 'tenant_result_map_view.dart';

class TenantExploreView extends StatefulWidget {
  const TenantExploreView({
    super.key,
    required this.locationReader,
    required this.loader,
    this.placeReader,
    this.testCatalog = false,
    this.catalogLabel,
    this.catalogUpdates,
  });
  final LocationReader locationReader;
  final ExploreLoader loader;
  final PlaceSearchReader? placeReader;
  final bool testCatalog;
  final String? catalogLabel;
  final Stream<int>? catalogUpdates;

  @override
  State<TenantExploreView> createState() => _TenantExploreViewState();
}

class _TenantExploreViewState extends State<TenantExploreView>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  String _query = '', _area = '', _type = 'Semua';
  int? _maxPrice;
  bool _onlyAvailable = false;
  ExploreSort _sort = ExploreSort.recommended;
  DeviceLocation? _device;
  PlaceSelection? _place;
  late Future<List<ExploreListing>> _listings;
  StreamSubscription<AccelerometerEvent>? _sensor;
  StreamSubscription<int>? _catalogSubscription;
  Timer? _catalogPoll;
  bool _catalogLoading = false;
  bool _catalogQueued = false;
  AccelerometerEvent? _event;
  DateTime? _lastSample, _lastShake;
  String? _sensorMessage;

  bool get _sensorSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listings = _loadCatalog();
    _watchLoad(_listings);
    if (widget.catalogUpdates != null) {
      _catalogSubscription = widget.catalogUpdates!.listen(
        (_) => _reload(),
        onError: (Object _) {
          // Polling and manual refresh still work if Realtime disconnects.
        },
      );
      _catalogPoll = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _reload(),
      );
    }
  }

  // Catch synchronous loader failures too. A hung request must never leave
  // the screen permanently locked. FutureBuilder cannot cancel network I/O,
  // but a response arriving after this timeout is ignored by the wrapper.
  Future<List<ExploreListing>> _loadCatalog() =>
      Future<List<ExploreListing>>.sync(widget.loader)
          .timeout(const Duration(seconds: 45));

  void _watchLoad(Future<List<ExploreListing>> request) {
    _catalogLoading = true;
    void finish() {
      _catalogLoading = false;
      if (!mounted) return;
      if (_catalogQueued) {
        _catalogQueued = false;
        _reload();
      }
    }

    unawaited(
      request.then<void>(
        (_) => finish(),
        onError: (Object _, StackTrace _) => finish(),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final subscription = _sensor;
    _sensor = null;
    if (subscription != null) unawaited(subscription.cancel());
    unawaited(_catalogSubscription?.cancel() ?? Future<void>.value());
    _catalogPoll?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _sensor != null) {
      _stopSensor();
    }
    if (state == AppLifecycleState.resumed && widget.catalogUpdates != null) {
      _reload();
    }
  }

  void _reload() {
    if (!mounted) return;
    if (_catalogLoading) {
      _catalogQueued = true;
      return;
    }
    final next = _loadCatalog();
    // Register completion BEFORE updating the widget. Do not use an arrow
    // assignment here: returning a Future from setState throws in debug mode.
    _watchLoad(next);
    setState(() {
      _listings = next;
    });
  }

  void _stopSensor([String? message]) {
    final subscription = _sensor;
    _sensor = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (mounted) {
      setState(() {
        _event = null;
        _sensorMessage = message;
      });
    }
  }

  void _startSensor() {
    if (!_sensorSupported || _sensor != null) return;
    try {
      final subscription =
          accelerometerEventStream(
            samplingPeriod: const Duration(milliseconds: 100),
          ).listen(
            (event) {
              if (!mounted || _sensor == null) return;
              final now = DateTime.now();
              if (_lastSample == null ||
                  now.difference(_lastSample!) >=
                      const Duration(milliseconds: 250)) {
                _lastSample = now;
                setState(() => _event = event);
              }
              if (isStrongShake(event.x, event.y, event.z) &&
                  (_lastShake == null ||
                      now.difference(_lastShake!) >=
                          const Duration(seconds: 3))) {
                _lastShake = now;
                _reload();
              }
            },
            onError: (Object error) => _stopSensor(
              'Sensor tidak tersedia. Gunakan tombol muat ulang.',
            ),
            onDone: () => _stopSensor('Sensor berhenti.'),
            cancelOnError: true,
          );
      setState(() {
        _sensor = subscription;
        _sensorMessage = null;
      });
    } catch (_) {
      _stopSensor('Sensor tidak tersedia di perangkat ini.');
    }
  }

  Future<void> _selectLocation() async {
    if (_sensor != null) _stopSensor();
    final result = await Navigator.of(context).push<TenantSearchLocation>(
      MaterialPageRoute(
        builder: (_) => TenantLocationView(
          reader: widget.locationReader,
          placeReader: widget.placeReader,
          initialArea: _place?.label ?? _area,
          initialDevice: _device,
          initialPlace: _place,
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _area = result.area;
      _device = result.device;
      _place = result.place;
      if (_device != null || _place != null) {
        _sort = ExploreSort.nearest;
      } else if (_sort == ExploreSort.nearest) {
        _sort = ExploreSort.recommended;
      }
    });
  }

  Future<void> _showMap(List<ExploreListing> results) async {
    if (_sensor != null) _stopSensor();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TenantResultMapView(
          listings: results,
          device: _device,
          place: _place,
        ),
      ),
    );
  }

  void _reset() => setState(() {
    _search.clear();
    _query = '';
    _area = '';
    _type = 'Semua';
    _maxPrice = null;
    _onlyAvailable = false;
    _sort = ExploreSort.recommended;
    _device = null;
    _place = null;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Jelajah kost'),
      actions: [
        IconButton(
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
          tooltip: 'Muat ulang katalog',
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: FutureBuilder<List<ExploreListing>>(
          future: _listings,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState != ConnectionState.done;
            final hasError = snapshot.hasError;
            final list = snapshot.data ?? const <ExploreListing>[];
            final results = filterListings(
              list,
              query: _query,
              area: _area,
              type: _type,
              maxPrice: _maxPrice,
              availableOnly: _onlyAvailable,
              sort: _sort,
              location: _device,
              place: _place,
            );
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.catalogLabel ??
                      (widget.testCatalog
                          ? 'Data contoh untuk uji modul'
                          : 'Katalog lokal · Properti tersimpan di perangkat ini'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Temukan hunian sesuai kebutuhan',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Cari nama, area atau fasilitas',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _selectLocation,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    _place?.name ??
                        (_device == null
                            ? 'Pilih area / lokasi perangkat'
                            : 'Titik GPS dipilih'),
                  ),
                ),
                if (_place != null) Text(_place!.label),
                if (_device != null)
                  Text(
                    '${isPreciseDeviceLocation(_device) ? "Lokasi perangkat" : "Lokasi perkiraan perangkat"} · akurasi sekitar ${formatLocationAccuracy(_device!.accuracy)}',
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in ['Semua', 'Putra', 'Putri', 'Campur'])
                      ChoiceChip(
                        label: Text(type),
                        selected: _type == type,
                        onSelected: (_) => setState(() => _type = type),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Anggaran maksimum',
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: _maxPrice ?? 0,
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Tanpa batas')),
                        DropdownMenuItem(
                          value: 1000000,
                          child: Text('Rp1.000.000'),
                        ),
                        DropdownMenuItem(
                          value: 1300000,
                          child: Text('Rp1.300.000'),
                        ),
                        DropdownMenuItem(
                          value: 1500000,
                          child: Text('Rp1.500.000'),
                        ),
                        DropdownMenuItem(
                          value: 3000000,
                          child: Text('Rp3.000.000'),
                        ),
                      ],
                      onChanged: (v) =>
                          setState(() => _maxPrice = v == 0 ? null : v),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Urutkan'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<ExploreSort>(
                      isExpanded: true,
                      value: _sort,
                      items: [
                        const DropdownMenuItem(
                          value: ExploreSort.recommended,
                          child: Text('Terbaru'),
                        ),
                        const DropdownMenuItem(
                          value: ExploreSort.lowestPrice,
                          child: Text('Harga terendah'),
                        ),
                        const DropdownMenuItem(
                          value: ExploreSort.highestPrice,
                          child: Text('Harga tertinggi'),
                        ),
                        if (_device != null || _place != null)
                          const DropdownMenuItem(
                            value: ExploreSort.nearest,
                            child: Text('Jarak dari titik pilihan (perkiraan)'),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _sort = v ?? ExploreSort.recommended),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hanya kamar tersedia'),
                  value: _onlyAvailable,
                  onChanged: (v) => setState(() => _onlyAvailable = v),
                ),
                if (_sensorSupported) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Aktifkan sensor guncang untuk muat ulang',
                    ),
                    subtitle: Text(
                      _event == null
                          ? (_sensorMessage ??
                                'Opsional • dapat dimatikan kapan saja')
                          : 'X ${_event!.x.toStringAsFixed(1)} · Y ${_event!.y.toStringAsFixed(1)} · Z ${_event!.z.toStringAsFixed(1)} m/s²',
                    ),
                    value: _sensor != null,
                    onChanged: (v) {
                      if (v) {
                        _startSensor();
                      } else {
                        _stopSensor();
                      }
                    },
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        loading
                            ? (snapshot.hasData
                                  ? '${results.length} hasil · Memperbarui...'
                                  : 'Memuat...')
                            : hasError
                            ? 'Katalog belum tersedia'
                            : '${results.length} hasil',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: _reset,
                      child: const Text('Reset filter'),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: !loading && !hasError
                      ? () => _showMap(results)
                      : null,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Lihat peta hasil pencarian'),
                ),
                const SizedBox(height: 8),
                if (loading && snapshot.hasData)
                  const LinearProgressIndicator(),
                if (loading && !snapshot.hasData)
                  const Center(child: CircularProgressIndicator())
                else if (hasError)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text(
                            widget.catalogUpdates != null
                                ? 'Katalog online belum dapat dimuat. Periksa koneksi internet.'
                                : 'Data lokal gagal dimuat.',
                          ),
                          FilledButton(
                            onPressed: _reload,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (results.isEmpty && !loading)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.catalogUpdates != null
                            ? 'Belum ada kost yang cocok. Ubah filter atau tunggu publikasi baru.'
                            : 'Belum ada kost yang cocok. Tambahkan kost pada Katalog Lokal atau ubah filter.',
                      ),
                    ),
                  )
                else
                  DashboardGrid(
                    minWidth: 280,
                    children: [
                      for (final p in results)
                        _ListingCard(
                          property: p,
                          device: _device,
                          place: _place,
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.property,
    required this.device,
    this.place,
  });
  final ExploreListing property;
  final DeviceLocation? device;
  final PlaceSelection? place;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: property.photo == null
              ? ColoredBox(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: const Center(
                    child: Icon(Icons.home_work_outlined, size: 48),
                  ),
                )
              : Image.memory(
                  property.photo!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Icon(Icons.broken_image_outlined)),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                property.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('${property.area} · ${property.type}'),
              Text(property.address),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final facility in property.facilities)
                    Chip(label: Text(facility)),
                ],
              ),
              Text(
                '${listingPrice(property.monthlyPrice)}/bulan',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('${property.availableRooms} kamar tersedia'),
              if (property.distanceKm(device, place: place) case final km?)
                Text('Sekitar ${km.toStringAsFixed(1)} km garis lurus'),
            ],
          ),
        ),
      ],
    ),
  );
}
