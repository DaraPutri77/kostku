import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../location/location_accuracy.dart';

enum ExploreSort { recommended, lowestPrice, highestPrice, nearest }

class ExploreListing {
  const ExploreListing({
    required this.id,
    required this.name,
    required this.area,
    required this.address,
    required this.monthlyPrice,
    required this.type,
    required this.availableRooms,
    required this.facilities,
    this.photo,
    this.latitude,
    this.longitude,
    this.totalRooms,
    this.rules,
    this.galleryLoader,
  });

  final int id;
  final String name, area, address, type;
  final int monthlyPrice, availableRooms;
  final int? totalRooms;
  final String? rules;
  final Future<List<Uint8List>> Function()? galleryLoader;
  final List<String> facilities;
  final Uint8List? photo;
  final double? latitude, longitude;

  double? distanceKm(DeviceLocation? device, {PlaceSelection? place}) {
    final lat = latitude;
    final lng = longitude;
    final referenceLat = place?.isValid == true
        ? place!.latitude
        : isNearbyLocationUsable(device)
        ? device!.latitude
        : null;
    final referenceLng = place?.isValid == true
        ? place!.longitude
        : isNearbyLocationUsable(device)
        ? device!.longitude
        : null;
    if (referenceLat == null ||
        referenceLng == null ||
        lat == null ||
        lng == null ||
        !isMapCoordinate(lat, lng)) {
      return null;
    }
    double radians(double deg) => deg * math.pi / 180;
    final a =
        math.pow(math.sin(radians(lat - referenceLat) / 2), 2) +
        math.cos(radians(referenceLat)) *
            math.cos(radians(lat)) *
            math.pow(math.sin(radians(lng - referenceLng) / 2), 2);
    return 6371 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
  }
}

typedef ExploreLoader = Future<List<ExploreListing>> Function();

List<ExploreListing> filterListings(
  Iterable<ExploreListing> properties, {
  String query = '',
  String area = '',
  String type = 'Semua',
  int? maxPrice,
  bool availableOnly = false,
  ExploreSort sort = ExploreSort.recommended,
  DeviceLocation? location,
  PlaceSelection? place,
}) {
  final q = query.trim().toLowerCase();
  final a = area.trim().toLowerCase();
  final filtered = properties.where((p) {
    final searchable = [
      p.name,
      p.area,
      p.address,
      p.type,
      ...p.facilities,
    ].join(' ').toLowerCase();
    final bounds = place?.bounds;
    final hasCoordinates = isMapCoordinate(p.latitude, p.longitude);
    final matchesArea =
        place != null &&
            place.isArea &&
            !place.manualPoint &&
            bounds != null &&
            bounds.isValid &&
            hasCoordinates
        ? bounds.contains(p.latitude!, p.longitude!)
        : '${p.area} ${p.address}'.toLowerCase().contains(a);
    return searchable.contains(q) &&
        matchesArea &&
        (type == 'Semua' || p.type == type) &&
        (maxPrice == null || p.monthlyPrice <= maxPrice) &&
        (!availableOnly || p.availableRooms > 0);
  }).toList();
  switch (sort) {
    case ExploreSort.recommended:
      break;
    case ExploreSort.lowestPrice:
      filtered.sort((a, b) => a.monthlyPrice.compareTo(b.monthlyPrice));
    case ExploreSort.highestPrice:
      filtered.sort((a, b) => b.monthlyPrice.compareTo(a.monthlyPrice));
    case ExploreSort.nearest:
      if (isNearbyLocationUsable(location) || place?.isValid == true) {
        filtered.sort(
          (a, b) => (a.distanceKm(location, place: place) ?? double.infinity)
              .compareTo(
                b.distanceKm(location, place: place) ?? double.infinity,
              ),
        );
      }
  }
  return filtered;
}

String listingPrice(int price) {
  final source = price.toString();
  return 'Rp${source.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
}

bool isStrongShake(double x, double y, double z) =>
    x * x + y * y + z * z >= 18 * 18;
