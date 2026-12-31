import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../location/location_accuracy.dart';
import 'explore_filter.dart';
import 'tenant_result_map_view.dart';
import '../../../core/services/favorite_store.dart';

class TenantPropertyDetailView extends StatefulWidget {
  const TenantPropertyDetailView({
    super.key,
    required this.property,
    required this.loader,
    this.device,
    this.place,
  });
  final ExploreListing property;
  final ExploreLoader loader;
  final DeviceLocation? device;
  final PlaceSelection? place;

  @override
  State<TenantPropertyDetailView> createState() =>
      _TenantPropertyDetailViewState();
}

class _TenantPropertyDetailViewState extends State<TenantPropertyDetailView> {
  late ExploreListing _property;
  late Future<List<Uint8List>> _photos;
  bool _loading = false;
  bool _removed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _property = widget.property;
    _photos = _gallery(_property);
  }

  Future<List<Uint8List>> _gallery(ExploreListing property) async {
    final loader = property.galleryLoader;
    if (loader != null) {
      return loader().timeout(const Duration(seconds: 30));
    }
    return [if (property.photo != null) property.photo!];
  }

  Future<void> _refresh() async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await Future<List<ExploreListing>>.sync(widget.loader)
          .timeout(const Duration(seconds: 45));
      if (!mounted) {
        return;
      }
      final matches = rows.where((row) => row.id == _property.id);
      setState(() {
        _removed = matches.isEmpty;
        if (!_removed) {
          _property = matches.first;
          _photos = _gallery(_property);
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Detail belum dapat diperbarui. Data berikut mungkin sudah berubah.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _image(Uint8List? bytes) => AspectRatio(
    aspectRatio: 16 / 10,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: bytes == null
          ? const ColoredBox(
              color: AppColors.primaryContainer,
              child: Center(
                child: Icon(Icons.image_not_supported_outlined, size: 42),
              ),
            )
          : Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Center(child: Icon(Icons.broken_image_outlined)),
            ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = _property;
    final favorites = FavoriteScope.maybeOf(context);
    final km = p.distanceKm(widget.device, place: widget.place);
    final hasPoint = isMapCoordinate(p.latitude, p.longitude);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail kost'),
        actions: [
          if (favorites != null && !_removed)
            IconButton(
              tooltip: favorites.contains(p.id)
                  ? 'Hapus dari favorit'
                  : 'Simpan ke favorit',
              onPressed: favorites.canToggle
                  ? () => favorites.toggle(p.id)
                  : null,
              icon: Icon(
                favorites.contains(p.id)
                    ? Icons.favorite
                    : Icons.favorite_border,
              ),
            ),
          IconButton(
            onPressed: _loading ? null : _refresh,
            tooltip: 'Muat ulang detail',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_loading || favorites?.busy == true)
                const LinearProgressIndicator(),
              if (favorites != null && favorites.error != null)
                Card(
                  child: ListTile(
                    title: Text(favorites.error!),
                    trailing: TextButton(
                      onPressed: favorites.busy ? null : favorites.reload,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_error!),
                ),
              if (_removed)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Kost ini tidak lagi tersedia di katalog.'),
                )
              else ...[
                FutureBuilder<List<Uint8List>>(
                  future: _photos,
                  builder: (context, snapshot) {
                    final images =
                        snapshot.data ?? [if (p.photo != null) p.photo!];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _image(images.isEmpty ? null : images.first),
                        if (snapshot.connectionState != ConnectionState.done)
                          const LinearProgressIndicator(),
                        if (snapshot.hasError)
                          const Text(
                            'Beberapa foto tidak dapat dimuat. Muat ulang detail untuk mencoba lagi.',
                          ),
                        if (images.length > 1) ...[
                          const SizedBox(height: 12),
                          Text(
                            '${images.length} foto properti',
                            style: text.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 104,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: images.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) => InkWell(
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (_) => Dialog(
                                    child: InteractiveViewer(
                                      child: Image.memory(
                                        images[index],
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                                child: SizedBox(
                                  width: 140,
                                  child: _image(images[index]),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(label: Text(p.type)),
                    Chip(
                      label: Text(
                        p.availableRooms > 0
                            ? '${p.availableRooms} kamar tersedia'
                            : 'Kamar penuh',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(p.name, style: text.headlineLarge),
                const SizedBox(height: 6),
                Text('${p.area} · ${p.address}'),
                const SizedBox(height: 12),
                Text(
                  '${listingPrice(p.monthlyPrice)}/bulan',
                  style: text.headlineMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (p.totalRooms != null)
                  Text(
                    '${p.availableRooms} dari ${p.totalRooms} kamar tersedia',
                  ),
                const SizedBox(height: 24),
                Text('Fasilitas', style: text.titleLarge),
                const SizedBox(height: 8),
                if (p.facilities.isEmpty)
                  const Text('Informasi fasilitas belum ditambahkan.')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final f in p.facilities) Chip(label: Text(f)),
                    ],
                  ),
                const SizedBox(height: 24),
                Text('Peraturan kost', style: text.titleLarge),
                const SizedBox(height: 8),
                Text(
                  p.rules?.trim().isNotEmpty == true
                      ? p.rules!
                      : 'Peraturan belum ditambahkan.',
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Lokasi dan jarak', style: text.titleLarge),
                        const SizedBox(height: 8),
                        Text(
                          !hasPoint
                              ? 'Pemilik belum menentukan titik kost. Jarak belum dapat dihitung.'
                              : km == null
                              ? 'Pilih tempat tujuan atau lokasi perangkat pada katalog untuk menghitung jarak.'
                              : 'Sekitar ${km.toStringAsFixed(1)} km garis lurus dari ${widget.place?.name ?? "lokasi perangkat"}. Bukan jarak tempuh jalan.',
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: !hasPoint
                              ? null
                              : () => Navigator.of(context).push<void>(
                                  MaterialPageRoute(
                                    builder: (_) => TenantResultMapView(
                                      listings: [p],
                                      device: widget.device,
                                      place: widget.place,
                                    ),
                                  ),
                                ),
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Lihat lokasi di peta'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Muat ulang detail untuk memeriksa harga dan ketersediaan terbaru.',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
