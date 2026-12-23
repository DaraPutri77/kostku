import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';

const first = ExploreListing(
  id: 1,
  name: 'Melati',
  area: 'Jombang',
  address: 'Alamat uji A',
  monthlyPrice: 1250000,
  type: 'Putri',
  availableRooms: 3,
  facilities: ['Wi-Fi'],
  latitude: 0,
  longitude: 0,
);
const second = ExploreListing(
  id: 2,
  name: 'Anggrek',
  area: 'Diwek, Jombang',
  address: 'Alamat uji B',
  monthlyPrice: 1400000,
  type: 'Campur',
  availableRooms: 0,
  facilities: ['Parkir'],
  latitude: 0,
  longitude: 1,
);
const third = ExploreListing(
  id: 3,
  name: 'Mawar',
  area: 'Jombang',
  address: 'Alamat uji C',
  monthlyPrice: 1500000,
  type: 'Putra',
  availableRooms: 1,
  facilities: [],
);
const listings = [first, second, third];

void main() {
  test('query and area filters', () {
    expect(filterListings(listings, query: 'parkir').single.id, 2);
    expect(filterListings(listings, area: 'Diwek').single.id, 2);
    expect(filterListings(listings, query: ' MELATI ').single.id, 1);
  });
  test('price, type, availability and empty results', () {
    expect(
      filterListings(listings, type: 'Putri', maxPrice: 1300000).single.id,
      1,
    );
    expect(
      filterListings(listings, area: 'Diwek', availableOnly: true),
      isEmpty,
    );
    expect(
      filterListings(listings, sort: ExploreSort.highestPrice).first.id,
      3,
    );
  });
  test('distance order is actual coordinate distance; unknown is last', () {
    const device = DeviceLocation(latitude: 0, longitude: 0, accuracy: 20);
    expect(
      filterListings(
        [third, second, first],
        sort: ExploreSort.nearest,
        location: device,
      ).map((p) => p.id),
      [1, 2, 3],
    );
    expect(first.distanceKm(device), closeTo(0, 0.001));
    expect(second.distanceKm(device), closeTo(111.2, 0.3));
    expect(third.distanceKm(device), isNull);
  });
  test(
    'confirmed broad estimate can serve as an approximate distance reference',
    () {
      const device = DeviceLocation(
        latitude: 0,
        longitude: 0,
        accuracy: 200000,
      );
      expect(first.distanceKm(device), closeTo(0, 0.001));
      expect(
        filterListings(
          [second, first],
          sort: ExploreSort.nearest,
          location: device,
        ).map((p) => p.id),
        [1, 2],
      );
    },
  );
  test('shake threshold and price format', () {
    expect(isStrongShake(0, 0, 9.8), isFalse);
    expect(isStrongShake(20, 0, 0), isTrue);
    expect(listingPrice(1250000), 'Rp1.250.000');
  });
}
