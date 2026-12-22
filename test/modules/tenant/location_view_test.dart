import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/modules/tenant/location/location_view.dart';

class _DeniedReader implements LocationReader {
  const _DeniedReader();
  @override
  Future<DeviceLocation> locate() async =>
      throw const DeviceLocationException(DeviceLocationFailure.denied);
}

class _SuccessReader implements LocationReader {
  const _SuccessReader();
  @override
  Future<DeviceLocation> locate() async => const DeviceLocation(
    latitude: 0,
    longitude: 0,
    accuracy: 25,
    address: 'Alamat pengujian',
    area: 'Jombang',
  );
}

class _InaccurateReader implements LocationReader {
  const _InaccurateReader();
  @override
  Future<DeviceLocation> locate() async => const DeviceLocation(
    latitude: -6.2,
    longitude: 106.8,
    accuracy: 200000,
    address: 'Alamat perkiraan pengujian',
    area: 'Area perkiraan',
  );
}

Future<void> _mount(WidgetTester tester, LocationReader reader) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(home: TenantLocationView(reader: reader, loadMapTiles: false)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('permission denied leaves manual input available', (
    tester,
  ) async {
    await _mount(tester, const _DeniedReader());
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Izin lokasi ditolak'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Diwek');
    await tester.pump();
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Terapkan area'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('successful reader fills area with resolved place and marker', (
    tester,
  ) async {
    await _mount(tester, const _SuccessReader());
    await tester.tap(find.text('Gunakan lokasi saya'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(
      tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(1),
    );
    expect(find.text('Alamat pengujian'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Jombang',
    );
  });

  testWidgets(
    'inaccurate location is displayed but cannot be used for nearest',
    (tester) async {
      await _mount(tester, const _InaccurateReader());
      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();
      expect(find.text('Lokasi perkiraan kurang akurat'), findsOneWidget);
      expect(find.text('Akurasi perkiraan: 200.0 km'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      final gpsOnly = tester.widget<OutlinedButton>(
        find.widgetWithText(
          OutlinedButton,
          'Gunakan titik GPS tanpa filter area',
        ),
      );
      expect(gpsOnly.onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Peterongan');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Terapkan area'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );
}
