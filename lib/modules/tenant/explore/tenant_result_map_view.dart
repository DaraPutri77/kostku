import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../location/kostku_location_map.dart';
import '../location/location_accuracy.dart';
import 'explore_filter.dart';

/// Displays the same filtered catalog as Jelajah, never synthetic markers.
class TenantResultMapView extends StatelessWidget {
  const TenantResultMapView({
    super.key,
    required this.listings,
    this.device,
    this.place,
    this.loadTiles = true,
  });

  final List<ExploreListing> listings;
  final DeviceLocation? device;
  final PlaceSelection? place;
  final bool loadTiles;

  void _showProperty(BuildContext context, ExploreListing property) {
    showModalBottomSheet<void>(
      context: context,
      builder: (modalContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                property.name,
                style: Theme.of(modalContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(property.address),
              Text('${property.area} · ${property.type}'),
              const SizedBox(height: 8),
              Text('${listingPrice(property.monthlyPrice)}/bulan'),
              Text('${property.availableRooms} kamar tersedia'),
              if (property.distanceKm(device, place: place)
                  case final distance?)
                Text('Sekitar ${distance.toStringAsFixed(1)} km garis lurus'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(modalContext),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final located = listings
        .where(
          (property) => isMapCoordinate(property.latitude, property.longitude),
        )
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Peta kost')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                '${located.length} dari ${listings.length} kost memiliki titik peta',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (place != null) Text(place!.label),
              if (device != null && !isPreciseDeviceLocation(device))
                Text(
                  'Titik perangkat adalah perkiraan ±${formatLocationAccuracy(device!.accuracy)}. Jarak dihitung dari pusat perkiraan, bukan posisi pasti.',
                ),
              const SizedBox(height: 12),
              KostKuLocationMap(
                device: device,
                place: place,
                height: 420,
                loadTiles: loadTiles,
                pins: [
                  for (final property in located)
                    KostKuMapPin(
                      point: LatLng(property.latitude!, property.longitude!),
                      label: property.name,
                      onTap: () => _showProperty(context, property),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (located.isNotEmpty)
                const Text('Ketuk pin kost untuk melihat informasi properti.'),
              if (located.length < listings.length)
                const Text(
                  'Kost yang belum memiliki koordinat tetap tersedia di daftar pencarian, tetapi belum dapat ditampilkan sebagai pin.',
                ),
              if (listings.isEmpty)
                const Text(
                  'Tidak ada hasil yang cocok dengan filter saat ini.',
                ),
              const SizedBox(height: 8),
              const Text(
                'Peta online memerlukan internet. Jarak yang ditampilkan adalah garis lurus, bukan rute perjalanan.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
