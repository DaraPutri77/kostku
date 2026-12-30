import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/place_search_service.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/modules/tenant/explore/tenant_explore_view.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';
import 'package:kostku/modules/tenant/explore/tenant_property_detail_view.dart';

ExploreListing sample(int price, {bool coordinates = true}) => ExploreListing(
  id: 1,
  name: 'Kost uji',
  area: 'Area uji',
  address: 'Alamat uji',
  monthlyPrice: price,
  type: 'Campur',
  availableRooms: 2,
  totalRooms: 5,
  facilities: const ['Wi-Fi'],
  rules: 'Aturan uji',
  latitude: coordinates ? -7.0 : null,
  longitude: coordinates ? 112.0 : null,
);

class _Location implements LocationReader {
  @override
  Future<DeviceLocation> locate() async =>
      throw const DeviceLocationException(DeviceLocationFailure.denied);
}

void main() {
  const point = PlaceSelection(
    name: 'Tujuan uji',
    label: 'Tujuan uji',
    latitude: -7.01,
    longitude: 112,
    manualPoint: true,
    isArea: false,
  );
  test('manual destination computes distance without device GPS', () {
    final distance = sample(500000).distanceKm(null, place: point);
    expect(distance, closeTo(1.112, .02));
    expect(
      sample(500000, coordinates: false).distanceKm(null, place: point),
      isNull,
    );
  });

  testWidgets('detail refreshes price and handles unpublished listing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1300);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var rows = [sample(750000)];
    await tester.pumpWidget(
      MaterialApp(
        home: TenantPropertyDetailView(
          property: sample(500000),
          place: point,
          loader: () async => rows,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rp500.000/bulan'), findsOneWidget);
    expect(find.text('Aturan uji'), findsOneWidget);
    await tester.tap(find.byTooltip('Muat ulang detail'));
    await tester.pumpAndSettle();
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    rows = [];
    await tester.tap(find.byTooltip('Muat ulang detail'));
    await tester.pumpAndSettle();
    expect(
      find.text('Kost ini tidak lagi tersedia di katalog.'),
      findsOneWidget,
    );
    expect(find.text('Rp750.000/bulan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'favorite filters the actual catalog and persists on this device',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final other = ExploreListing(
        id: 2,
        name: 'Kost lain',
        area: 'Area uji',
        address: 'Alamat uji',
        monthlyPrice: 550000,
        type: 'Campur',
        availableRooms: 1,
        facilities: const [],
      );
      Widget catalog() => MaterialApp(
        home: TenantExploreView(
          locationReader: _Location(),
          loader: () async => [sample(500000), other],
        ),
      );
      await tester.pumpWidget(catalog());
      await tester.pumpAndSettle();
      final favorite = find.byTooltip('Simpan ke favorit').first;
      await tester.ensureVisible(favorite);
      await tester.tap(favorite);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Favorit'));
      await tester.tap(find.text('Favorit'));
      await tester.pumpAndSettle();
      expect(find.text('Kost uji'), findsOneWidget);
      expect(find.text('Kost lain'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(catalog());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hapus dari favorit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
