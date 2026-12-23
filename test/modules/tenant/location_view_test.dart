import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/core/services/place_search_service.dart';
import 'package:kostku/core/services/reverse_address_service.dart';
import 'package:kostku/modules/tenant/location/kostku_location_map.dart';
import 'package:kostku/modules/tenant/location/location_view.dart';

class _Reader implements LocationReader {
  const _Reader(this.fix);
  final DeviceLocation? fix;
  @override
  Future<DeviceLocation> locate() async {
    final result = fix;
    if (result == null) {
      throw const DeviceLocationException(DeviceLocationFailure.denied);
    }
    return result;
  }
}

const _good = DeviceLocation(
  latitude: -7.54,
  longitude: 112.23,
  accuracy: 25,
  address: 'Alamat pengujian',
  area: 'Jombang',
);
const _bad = DeviceLocation(latitude: -6.2, longitude: 106.8, accuracy: 200000);
const _place = PlaceSelection(
  name: 'Peterongan Uji',
  label: 'Peterongan Uji, Jombang, Jawa Timur',
  latitude: -7.53,
  longitude: 112.28,
  bounds: PlaceBounds(-7.55, -7.51, 112.26, 112.30),
);

class _Places implements PlaceSearchReader {
  const _Places();
  @override
  Future<List<PlaceSelection>> search(String query) async => [_place];
}

class _Addresses implements ReverseAddressReader {
  _Addresses({this.online = false});
  final bool online;
  @override
  bool get available => true;
  @override
  bool get requiresOnlineConsent => online;
  double? latitude, longitude;
  @override
  Future<ResolvedAddress?> reverse(double lat, double lng) async {
    latitude = lat;
    longitude = lng;
    return const ResolvedAddress(
      'Alamat hasil reverse uji',
      source: 'Pengujian',
    );
  }
}

Future<void> _mount(
  WidgetTester tester,
  LocationReader reader, {
  ReverseAddressReader? addressReader,
}) async {
  tester.view.physicalSize = const Size(1000, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: TenantLocationView(
        reader: reader,
        placeReader: const _Places(),
        addressReader: addressReader,
        loadMapTiles: false,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

KostKuLocationMap _map(WidgetTester tester) =>
    tester.widget<KostKuLocationMap>(find.byType(KostKuLocationMap));

FlutterMap _flutterMap(WidgetTester tester) =>
    tester.widget<FlutterMap>(find.byType(FlutterMap));

void main() {
  testWidgets('denial does not block explicit place search', (tester) async {
    await _mount(tester, const _Reader(null));
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Izin lokasi ditolak'), findsOneWidget);
    expect(_map(tester).device, isNull);
    await tester.enterText(find.byType(TextField), 'Peterongan');
    await tester.tap(find.text('Cari lokasi di peta'));
    await tester.pumpAndSettle();
    expect(find.text(_place.label), findsOneWidget);
  });

  testWidgets('accepted GPS updates camera and retains resolved address', (
    tester,
  ) async {
    await _mount(tester, const _Reader(_good));
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(_map(tester).device, same(_good));
    expect(_flutterMap(tester).options.initialCenter.latitude, _good.latitude);
    expect(
      _flutterMap(tester).options.initialCenter.longitude,
      _good.longitude,
    );
    expect(find.text('Alamat pengujian'), findsOneWidget);
    expect(find.text('Lintang (latitude): -7.540000'), findsOneWidget);
    expect(find.text('Bujur (longitude): 112.230000'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Terapkan lokasi terpilih'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('160 m estimate appears and is selectable', (tester) async {
    const medium = DeviceLocation(
      latitude: -7.54,
      longitude: 112.23,
      accuracy: 160,
    );
    await _mount(tester, const _Reader(medium));
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(_map(tester).device, same(medium));
    expect(find.text('Akurasi perkiraan: 160 m'), findsOneWidget);
    expect(find.text('Lokasi perkiraan perangkat'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Gunakan perkiraan lokasi ini'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('200 km estimate is available after explicit preview', (
    tester,
  ) async {
    await _mount(tester, const _Reader(_bad));
    final initial = _flutterMap(tester).options.initialCenter;
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('200.0 km'), findsOneWidget);
    expect(_map(tester).device, isNull);
    expect(_flutterMap(tester).options.initialCenter, initial);
    await tester.tap(find.text('Tampilkan perkiraan pada peta'));
    await tester.pumpAndSettle();
    expect(_map(tester).device, same(_bad));
    expect(_flutterMap(tester).options.initialCenter.latitude, _bad.latitude);
    expect(_flutterMap(tester).options.initialCenter.longitude, _bad.longitude);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Gunakan perkiraan lokasi ini'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('name search centers only on explicitly chosen result', (
    tester,
  ) async {
    await _mount(tester, const _Reader(_bad));
    await tester.enterText(find.byType(TextField), 'Peterongan, Jombang');
    await tester.tap(find.text('Cari lokasi di peta'));
    await tester.pumpAndSettle();
    expect(_map(tester).place, isNull);
    await tester.tap(find.text(_place.label));
    await tester.pumpAndSettle();
    expect(_map(tester).place, same(_place));
    expect(_map(tester).device, isNull);
    expect(_flutterMap(tester).options.initialCenter.latitude, _place.latitude);
    expect(
      _flutterMap(tester).options.initialCenter.longitude,
      _place.longitude,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Terapkan lokasi terpilih'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.enterText(find.byType(TextField), 'Wilayah lain');
    await tester.pumpAndSettle();
    expect(_map(tester).place, isNull);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Terapkan lokasi terpilih'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'applying a geocoded name returns the chosen coordinates, not GPS',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TenantSearchLocation? returned;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  returned = await Navigator.of(context)
                      .push<TenantSearchLocation>(
                        MaterialPageRoute(
                          builder: (_) => const TenantLocationView(
                            reader: _Reader(_bad),
                            placeReader: _Places(),
                            loadMapTiles: false,
                          ),
                        ),
                      );
                },
                child: const Text('Open location'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open location'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Peterongan');
      await tester.tap(find.text('Cari lokasi di peta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_place.label));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terapkan lokasi terpilih'));
      await tester.pumpAndSettle();
      expect(returned?.place, same(_place));
      expect(returned?.area, _place.filterName);
      expect(returned?.device, isNull);
    },
  );

  testWidgets('manual map point has separate provenance from GPS', (
    tester,
  ) async {
    await _mount(tester, const _Reader(null));
    await tester.tap(find.text('Pilih titik pada peta'));
    await tester.pumpAndSettle();
    _map(tester).onPointTap!(const LatLng(-7.5, 112.2));
    await tester.pumpAndSettle();
    expect(_map(tester).place!.manualPoint, isTrue);
    expect(_map(tester).place!.latitude, -7.5);
    expect(_map(tester).place!.longitude, 112.2);
    expect(_map(tester).device, isNull);
    expect(find.text('Titik pilihan manual (bukan GPS)'), findsOneWidget);
    expect(find.text('Lintang (latitude): -7.500000'), findsOneWidget);
    expect(find.text('Bujur (longitude): 112.200000'), findsOneWidget);
  });

  testWidgets(
    'reverse lookup enriches GPS address without moving original coordinates',
    (tester) async {
      final addresses = _Addresses();
      const point = DeviceLocation(
        latitude: -7.54,
        longitude: 112.23,
        accuracy: 139,
      );
      await _mount(tester, const _Reader(point), addressReader: addresses);
      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cari alamat lengkap'));
      await tester.tap(find.text('Cari alamat lengkap'));
      await tester.pumpAndSettle();
      expect(addresses.latitude, point.latitude);
      expect(addresses.longitude, point.longitude);
      expect(_map(tester).device!.latitude, point.latitude);
      expect(_map(tester).device!.longitude, point.longitude);
      expect(_map(tester).device!.accuracy, point.accuracy);
      expect(find.text('Alamat hasil reverse uji'), findsOneWidget);
    },
  );

  testWidgets(
    'online reverse requires explicit consent and keeps the GPS point',
    (tester) async {
      final addresses = _Addresses(online: true);
      const point = DeviceLocation(
        latitude: -7.54,
        longitude: 112.23,
        accuracy: 139,
      );
      await _mount(tester, const _Reader(point), addressReader: addresses);
      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();
      expect(find.text('Cari alamat dari koordinat?'), findsOneWidget);
      expect(addresses.latitude, isNull);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(addresses.latitude, isNull);
      expect(_map(tester).device, same(point));
      await tester.ensureVisible(find.text('Cari alamat lengkap'));
      await tester.tap(find.text('Cari alamat lengkap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cari alamat'));
      await tester.pumpAndSettle();
      expect(addresses.latitude, point.latitude);
      expect(addresses.longitude, point.longitude);
      expect(_map(tester).device!.latitude, point.latitude);
      expect(_map(tester).device!.longitude, point.longitude);
      expect(find.text('Alamat hasil reverse uji'), findsOneWidget);
    },
  );
}
