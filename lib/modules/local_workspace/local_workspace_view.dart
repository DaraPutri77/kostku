import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/device_location_service.dart';
import '../../core/services/property_draft_repository.dart';
import '../../core/services/reverse_address_service.dart';
import '../../widgets/dashboard_components.dart';
import '../../widgets/kostku_components.dart';
import '../owner/properties/owner_properties_view.dart';
import '../owner/properties/property_draft.dart';
import '../tenant/explore/explore_filter.dart';
import '../tenant/explore/tenant_explore_view.dart';
import '../tenant/location/location_accuracy.dart';

/// Local functionality on this device, never an account login or role grant.
/// No remote data, admin operations, or fake auth state is accessed here.
class LocalWorkspaceView extends StatefulWidget {
  const LocalWorkspaceView({super.key, this.repository, this.locationReader});
  final PropertyDraftRepository? repository;
  final LocationReader? locationReader;

  @override
  State<LocalWorkspaceView> createState() => _LocalWorkspaceViewState();
}

/// Map real SQLite records to the search module. Only explicitly listed
/// properties appear. Drafts never enter the searchable catalogue.
List<ExploreListing> localCatalog(Iterable<PropertyDraft> records) => [
  for (final p in records)
    if (p.listedLocally && p.id != null)
      ExploreListing(
        id: p.id!,
        name: p.name,
        area: p.area,
        address: p.address,
        monthlyPrice: p.monthlyPrice,
        type: p.type,
        availableRooms: p.availableRooms,
        facilities: p.facilities,
        photo: p.photos.isEmpty ? null : p.photos.first,
        latitude: p.latitude,
        longitude: p.longitude,
      ),
];

Future<PropertyLocation> readPropertyLocation(BuildContext context, LocationReader location) async {
    try {
      final value = await location.locate();
      if (!context.mounted || !hasMapLocation(value)) {
        throw const PropertyLocationException(
          'Lokasi perangkat tidak valid atau halaman ditutup.',
        );
      }
      if (needsBroadPreview(value)) {
        final use = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Lokasi perangkat masih berupa perkiraan'),
            content: Text(
              'Akurasi sekitar ${formatLocationAccuracy(value.accuracy)}. Gunakan hanya bila Anda yakin berada di lokasi kost. Anda dapat membatalkan dan mengisi alamat manual.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Gunakan perkiraan'),
              ),
            ],
          ),
        );
        if (!context.mounted || use != true) {
          throw const PropertyLocationException(
            'Lokasi tidak dipilih. Alamat manual tetap dapat digunakan.',
          );
        }
      }
      var address = value.address;
      var area = value.area;
      final reverse = ReverseAddressService.shared;
      if ((address == null || address.trim().isEmpty) &&
          reverse.available &&
          reverse.requiresOnlineConsent) {
        final allowed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Cari alamat properti?'),
            content: const Text(
              'Koordinat terpilih akan dikirim ke Photon atau Geoapify jika dikonfigurasi. Anda dapat tetap menggunakan koordinat dan memasukkan alamat manual tanpa mengirimkannya.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Isi manual'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Cari alamat'),
              ),
            ],
          ),
        );
        if (!context.mounted) {
          throw const PropertyLocationException(
            'Halaman lokasi telah ditutup.',
          );
        }
        if (allowed == true) {
          try {
            final resolved = await reverse.reverse(
              value.latitude,
              value.longitude,
            );
            address = resolved?.address ?? address;
            area = resolved?.area ?? area;
          } catch (_) {
            // Keep valid original coordinates and permit a manual address.
          }
        }
      }
      return PropertyLocation(
        latitude: value.latitude,
        longitude: value.longitude,
        accuracy: value.accuracy,
        address: address,
        area: area,
      );
    } on DeviceLocationException catch (e) {
      throw PropertyLocationException(e.message);
    }
  }


class _LocalWorkspaceViewState extends State<LocalWorkspaceView> {
  late final PropertyDraftRepository _repository;
  late final LocationReader _location;
  late Future<List<PropertyDraft>> _records;

  @override
  void initState() {
    super.initState();
    _repository =
        widget.repository ??
        SqlitePropertyDraftRepository(ownerId: 'local-device-owner');
    _location = widget.locationReader ?? DeviceLocationService();
    _records = _repository.list();
  }

  @override
  void dispose() {
    final repo = _repository;
    if (widget.repository == null && repo is SqlitePropertyDraftRepository) {
      unawaited(repo.close().catchError((Object _) {}));
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() => _records = _repository.list());
    }
  }

  Future<PropertyLocation> _propertyLocation() =>
      readPropertyLocation(context, _location);

  Future<void> _owner() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => OwnerPropertiesView(
          repository: _repository,
          locationReader: _propertyLocation,
        ),
      ),
    );
    _refresh();
  }

  Future<void> _tenant() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TenantExploreView(
          locationReader: _location,
          loader: () async => localCatalog(await _repository.list()),
          testCatalog: false,
        ),
      ),
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('KostKu · Lokal'),
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Muat ulang statistik',
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const KostKuBrand(),
            const SizedBox(height: 20),
            Text(
              'Ruang kerja offline',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 8),
            const KostKuNotice(
              message: 'Data hanya ada di perangkat ini dan dapat dilihat oleh pengguna perangkat. Bukan login, izin Admin, atau publikasi ke server. Gunakan data uji yang tidak sensitif.',
            ),
            const SizedBox(height: 20),
            FutureBuilder<List<PropertyDraft>>(
              future: _records,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return KostKuCard(
                    child: Column(
                      children: [
                        const Text(
                          'Data lokal gagal dimuat. Periksa penyimpanan.',
                        ),
                        TextButton(
                          onPressed: _refresh,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  );
                }
                final rows = snapshot.data!;
                final published = rows.where((p) => p.listedLocally).length;
                final rooms = rows.fold<int>(0, (sum, p) => sum + p.totalRooms);
                final available = rows.fold<int>(
                  0,
                  (sum, p) => sum + p.availableRooms,
                );
                return DashboardGrid(
                  minWidth: 145,
                  maxColumns: 4,
                  children: [
                    DashboardMetric(
                      label: 'Properti lokal',
                      value: '${rows.length}',
                      icon: Icons.apartment,
                    ),
                    DashboardMetric(
                      label: 'Di katalog lokal',
                      value: '$published',
                      icon: Icons.storefront_outlined,
                    ),
                    DashboardMetric(
                      label: 'Total kamar',
                      value: '$rooms',
                      icon: Icons.bed_outlined,
                    ),
                    DashboardMetric(
                      label: 'Kamar tersedia',
                      value: '$available',
                      icon: Icons.meeting_room_outlined,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            DashboardActionTile(
              label: 'Kelola kost',
              description: 'Tambah, ubah, hapus properti, foto dan lokasi.',
              icon: Icons.home_work_outlined,
              onTap: _owner,
            ),
            const SizedBox(height: 12),
            DashboardActionTile(
              label: 'Jelajah kost',
              description: 'Cari properti yang ditampilkan di katalog lokal.',
              icon: Icons.search_outlined,
              onTap: _tenant,
            ),
            const SizedBox(height: 20),
            const Text(
              'Untuk mengakses akun online, kembali ke halaman Masuk. Booking, promo, favorit dan Admin online belum terhubung.',
            ),
          ],
        ),
      ),
    ),
  );
}
