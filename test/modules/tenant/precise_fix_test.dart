import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/core/services/place_search_service.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';

void main() {
  test('any fresh valid estimate accepted; old and invalid fixes rejected', () {
    final now = DateTime.utc(2026, 12, 22, 10);
    bool valid(double accuracy, DateTime time) => isValidDeviceFix(
      latitude: -7.54,
      longitude: 112.23,
      accuracy: accuracy,
      measuredAt: time,
      now: now,
    );
    expect(valid(25, now), isTrue);
    expect(valid(100, now), isTrue);
    expect(valid(160, now), isTrue);
    expect(valid(200000, now), isTrue);
    expect(valid(0, now), isFalse);
    expect(valid(25, now.subtract(const Duration(minutes: 2))), isFalse);
  });

  test(
    'place reference drives nearest sort independently from inaccurate GPS',
    () {
      const a = ExploreListing(
        id: 1,
        name: 'A',
        area: 'Uji',
        address: 'Uji',
        monthlyPrice: 1,
        type: 'Putri',
        availableRooms: 1,
        facilities: [],
        latitude: -7.53,
        longitude: 112.28,
      );
      const b = ExploreListing(
        id: 2,
        name: 'B',
        area: 'Uji',
        address: 'Uji',
        monthlyPrice: 1,
        type: 'Putri',
        availableRooms: 1,
        facilities: [],
        latitude: -6.2,
        longitude: 106.8,
      );
      const place = PlaceSelection(
        name: 'Uji',
        label: 'Uji',
        latitude: -7.53,
        longitude: 112.28,
        bounds: PlaceBounds(-7.55, -7.51, 112.26, 112.30),
      );
      const bad = DeviceLocation(
        latitude: -6.2,
        longitude: 106.8,
        accuracy: 200000,
      );
      expect(a.distanceKm(bad), isNotNull);
      expect(a.distanceKm(bad, place: place), closeTo(0, 0.01));
      expect(
        filterListings(
          [b, a],
          sort: ExploreSort.nearest,
          location: bad,
          place: place,
          area: 'Uji',
        ).single.id,
        1,
      );
    },
  );
}
