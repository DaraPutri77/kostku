import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';
import 'package:kostku/modules/tenant/explore/tenant_result_map_view.dart';
import 'package:kostku/modules/tenant/location/kostku_location_map.dart';

void main() {
  testWidgets('only listings with real coordinates are mapped', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const listings = [
      ExploreListing(
        id: 1,
        name: 'Kost uji A',
        area: 'Area uji',
        address: 'Alamat uji A',
        monthlyPrice: 1000000,
        type: 'Putri',
        availableRooms: 1,
        facilities: [],
        latitude: -7.54,
        longitude: 112.23,
      ),
      ExploreListing(
        id: 2,
        name: 'Kost uji B',
        area: 'Area uji',
        address: 'Alamat uji B',
        monthlyPrice: 1000000,
        type: 'Putra',
        availableRooms: 1,
        facilities: [],
      ),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: TenantResultMapView(listings: listings, loadTiles: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('1 dari 2 kost memiliki titik peta'), findsOneWidget);
    final map = tester.widget<KostKuLocationMap>(
      find.byType(KostKuLocationMap),
    );
    expect(map.pins.single.label, 'Kost uji A');
  });
}
