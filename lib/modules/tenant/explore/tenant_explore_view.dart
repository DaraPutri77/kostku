import 'dart:async';

import '../../../core/services/favorite_store.dart';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/constants/app_colors.dart';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../../../widgets/dashboard_components.dart';
import '../../../widgets/kostku_welcome_banner.dart';
import '../location/location_view.dart';
import '../location/location_accuracy.dart';
import 'explore_filter.dart';
import 'tenant_result_map_view.dart';
import 'tenant_property_detail_view.dart';

class TenantExploreView extends StatefulWidget {
  const TenantExploreView({
    super.key,
    required this.locationReader,
    required this.loader,
    this.placeReader,
    this.testCatalog = false,
    this.catalogLabel,
    this.catalogUpdates,
    this.favoriteRepository,
    this.favoritesPage = false,
    this.onOpenFavorites,
    this.onOpenBrowse,
  });
  final LocationReader locationReader;
  final ExploreLoader loader;
  final PlaceSearchReader? placeReader;
  final bool testCatalog;
  final String? catalogLabel;
  final Stream<int>? catalogUpdates;
  final FavoriteRepository? favoriteRepository;
  final bool favoritesPage;
  final VoidCallback? onOpenFavorites;
  final VoidCallback? onOpenBrowse;

  @override
  State<TenantExploreView> createState() => _TenantExploreViewState();
}

class _TenantExploreViewState extends State<TenantExploreView>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  String _query = '', _area = '', _type = 'Semua';
  int? _maxPrice;
  bool _onlyAvailable = false;
  bool _favoritesOnly = false;
  late final FavoriteStore _favorites;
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
    _onlyAvailable = widget.catalogUpdates != null;
    _favorites = FavoriteStore(
      widget.favoriteRepository ?? _defaultFavoriteRepository(),
    );
    _favorites.addListener(_favoriteChanged);
    unawaited(_favorites.reload());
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

  FavoriteRepository _defaultFavoriteRepository() {
    if (widget.testCatalog) {
      return MemoryFavoriteRepository();
    }
    if (widget.catalogUpdates != null) {
      try {
        final client = sb.Supabase.instance.client;
        final user = client.auth.currentUser;
        if (user != null) {
          return CloudFavoriteRepository(client, user.id);
        }
      } catch (_) {
        // Unconfigured preview only; authenticated AccountHome always injects.
      }
      return MemoryFavoriteRepository();
    }
    return DeviceFavoriteRepository();
  }

  void _favoriteChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant TenantExploreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.favoritesPage && widget.favoritesPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_favorites.reload());
        }
      });
    }
  }

  void _openDetail(ExploreListing property) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FavoriteScope(
          notifier: _favorites,
          child: TenantPropertyDetailView(
            property: property,
            device: _device,
            place: _place,
            loader: widget.loader,
          ),
        ),
      ),
    );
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
      if (!mounted) {
        return;
      }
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
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    unawaited(_catalogSubscription?.cancel() ?? Future<void>.value());
    _catalogPoll?.cancel();
    _favorites.removeListener(_favoriteChanged);
    _favorites.dispose();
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
    if (!mounted) {
      return;
    }
    unawaited(_favorites.reload());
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
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    if (mounted) {
      setState(() {
        _event = null;
        _sensorMessage = message;
      });
    }
  }

  void _startSensor() {
    if (!_sensorSupported || _sensor != null) {
      return;
    }
    try {
      final subscription =
          accelerometerEventStream(
            samplingPeriod: const Duration(milliseconds: 100),
          ).listen(
            (event) {
              if (!mounted || _sensor == null) {
                return;
              }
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
    if (_sensor != null) {
      _stopSensor();
    }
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
    if (!mounted || result == null) {
      return;
    }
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
    if (_sensor != null) {
      _stopSensor();
    }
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
    _onlyAvailable = widget.catalogUpdates != null;
    _favoritesOnly = false;
    _sort = ExploreSort.recommended;
    _device = null;
    _place = null;
  });

  Widget _favoriteError() => Card(
    child: ListTile(
      leading: const Icon(Icons.info_outline),
      title: Text(_favorites.error!),
      trailing: TextButton(
        onPressed: _favorites.busy ? null : _favorites.reload,
        child: const Text('Coba lagi'),
      ),
    ),
  );

  Widget _favoritePage(
    AsyncSnapshot<List<ExploreListing>> snapshot,
    List<ExploreListing> list,
  ) {
    final loading = snapshot.connectionState != ConnectionState.done;
    final saved = list.where((p) => _favorites.contains(p.id)).toList();
    final hidden = _favorites.ids.length - saved.length;
    return ListView(
      key: const PageStorageKey('kostku-favorites-scroll'),
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Kost tersimpan',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          _favorites.ready &&
                  !snapshot.hasError &&
                  (!loading || snapshot.hasData)
              ? '${saved.length} kost di katalog'
              : (_favorites.error != null || snapshot.hasError
                    ? 'Daftar belum dapat dimuat.'
                    : 'Memuat daftar favorit...'),
        ),
        const SizedBox(height: 16),
        if (_favorites.error != null) _favoriteError(),
        if (_favorites.busy || loading) const LinearProgressIndicator(),
        if (snapshot.hasError)
          Card(
            child: ListTile(
              title: const Text('Katalog belum dapat dimuat.'),
              trailing: TextButton(
                onPressed: _reload,
                child: const Text('Coba lagi'),
              ),
            ),
          )
        else if (_favorites.ready && (!loading || snapshot.hasData)) ...[
          if (hidden > 0 && !loading)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '$hidden favorit tidak tampil di katalog saat ini. Daftar tersimpan tetap dipertahankan.',
                ),
              ),
            ),
          if (saved.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 30,
                      child: Icon(Icons.favorite_border, size: 30),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _favorites.ids.isEmpty
                          ? 'Belum ada favorit'
                          : 'Belum ada favorit yang tampil',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tekan ikon hati di katalog untuk menyimpan kost.',
                      textAlign: TextAlign.center,
                    ),
                    if (widget.onOpenBrowse != null) ...[
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: widget.onOpenBrowse,
                        icon: const Icon(Icons.search),
                        label: const Text('Jelajah kost'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            DashboardGrid(
              minWidth: 280,
              children: [
                for (final p in saved)
                  _ListingCard(
                    property: p,
                    device: _device,
                    place: _place,
                    isFavorite: true,
                    onFavorite: _favorites.canToggle
                        ? () => unawaited(_favorites.toggle(p.id))
                        : null,
                    onOpen: () => _openDetail(p),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.favoritesPage ? 'Favorit' : 'Jelajah kost'),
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
            if (widget.favoritesPage) {
              return _favoritePage(snapshot, list);
            }
            final filtered = filterListings(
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
            final results = _favoritesOnly
                ? filtered.where((p) => _favorites.contains(p.id)).toList()
                : filtered;
            return ListView(
              key: const PageStorageKey('kostku-explore-scroll'),
              padding: const EdgeInsets.all(20),
              children: [
                KostKuWelcomeBanner(
                  title: 'Cari kost',
                  subtitle:
                      'Pilih lokasi, harga, dan fasilitas yang kamu butuhkan.',
                  contextLabel:
                      widget.catalogLabel ??
                      (widget.testCatalog ? 'Katalog uji' : 'Katalog lokal'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Cari nama kost, area, fasilitas',
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian kost',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _search.clear();
                              _query = '';
                            }),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _selectLocation,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    _place?.name ??
                        (_device == null
                            ? 'Pilih lokasi'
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
                    if (widget.onOpenFavorites != null)
                      ActionChip(
                        avatar: const Icon(Icons.favorite_border, size: 18),
                        label: const Text('Favorit'),
                        onPressed: widget.onOpenFavorites,
                      )
                    else
                      FilterChip(
                        avatar: Icon(
                          _favoritesOnly
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 18,
                        ),
                        label: const Text('Favorit'),
                        selected: _favoritesOnly,
                        onSelected: _favorites.ready
                            ? (v) => setState(() => _favoritesOnly = v)
                            : null,
                      ),
                    for (final type in ['Semua', 'Putra', 'Putri', 'Campur'])
                      ChoiceChip(
                        label: Text(type),
                        selected: _type == type,
                        onSelected: (_) => setState(() => _type = type),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_favorites.error != null) _favoriteError(),
                if (!_favorites.ready && _favorites.busy)
                  const LinearProgressIndicator(),
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    leading: const Icon(Icons.tune),
                    title: const Text('Filter harga & urutan'),
                    subtitle: Text(
                      _maxPrice == null
                          ? 'Semua anggaran'
                          : 'Maksimum ${listingPrice(_maxPrice!)}',
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Anggaran maksimum',
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: _maxPrice ?? 0,
                            items: const [
                              DropdownMenuItem(
                                value: 0,
                                child: Text('Tanpa batas'),
                              ),
                              DropdownMenuItem(
                                value: 500000,
                                child: Text('Rp500.000'),
                              ),
                              DropdownMenuItem(
                                value: 750000,
                                child: Text('Rp750.000'),
                              ),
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
                                  child: Text(
                                    'Jarak dari titik pilihan (perkiraan)',
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(
                              () => _sort = v ?? ExploreSort.recommended,
                            ),
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Hanya kamar tersedia'),
                        value: _onlyAvailable,
                        onChanged: (v) => setState(() => _onlyAvailable = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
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
                          isFavorite: _favorites.contains(p.id),
                          onFavorite: _favorites.canToggle
                              ? () => unawaited(_favorites.toggle(p.id))
                              : null,
                          onOpen: () => _openDetail(p),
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
    required this.isFavorite,
    required this.onFavorite,
    required this.onOpen,
  });
  final ExploreListing property;
  final DeviceLocation? device;
  final PlaceSelection? place;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final km = property.distanceKm(device, place: place);
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              InkWell(
                onTap: onOpen,
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: property.photo == null
                      ? const ColoredBox(
                          color: AppColors.primaryContainer,
                          child: Center(
                            child: Icon(Icons.home_work_outlined, size: 48),
                          ),
                        )
                      : Image.memory(
                          property.photo!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(Icons.broken_image_outlined),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Text(
                      property.type,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                  ),
                  onPressed: onFavorite,
                  tooltip: isFavorite
                      ? 'Hapus dari favorit'
                      : 'Simpan ke favorit',
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${property.area} · ${property.address}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final facility in property.facilities.take(3))
                      Chip(
                        label: Text(facility),
                        visualDensity: VisualDensity.compact,
                      ),
                    if (property.facilities.length > 3)
                      Text('+${property.facilities.length - 3} lainnya'),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${listingPrice(property.monthlyPrice)}/bulan',
                  style: text.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  property.availableRooms > 0
                      ? '${property.availableRooms} kamar tersedia'
                      : 'Kamar penuh',
                  style: text.bodySmall?.copyWith(
                    color: property.availableRooms > 0
                        ? AppColors.success
                        : AppColors.muted,
                  ),
                ),
                if (km != null)
                  Text(
                    'Sekitar ${km.toStringAsFixed(1)} km garis lurus',
                    style: text.bodySmall,
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onOpen,
                    child: const Text('Lihat detail'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
