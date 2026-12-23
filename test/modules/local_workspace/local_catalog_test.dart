import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/local_workspace/local_workspace_view.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';

PropertyDraft property(int id, bool listed) => PropertyDraft(
  id: id,
  name: 'Kost $id',
  area: 'Jombang',
  address: 'Alamat uji',
  type: 'Putri',
  monthlyPrice: 1200000,
  totalRooms: 5,
  availableRooms: 2,
  facilities: const ['Wi-Fi'],
  rules: '',
  photos: [
    Uint8List.fromList([1, 2, 3]),
  ],
  listedLocally: listed,
  latitude: -7,
  longitude: 112,
);

class _Repository implements PropertyDraftRepository {
  _Repository(this.rows);
  final List<PropertyDraft> rows;
  @override
  Future<List<PropertyDraft>> list() async => rows;
  @override
  Future<int> save(PropertyDraft draft) async => throw UnimplementedError();
  @override
  Future<void> delete(int id) async => throw UnimplementedError();
}

class _Location implements LocationReader {
  const _Location();
  @override
  Future<DeviceLocation> locate() async =>
      throw const DeviceLocationException(DeviceLocationFailure.denied);
}

void main() {
  test(
    'only listed local properties enter catalogue, with photo and coordinates',
    () {
      final catalogue = localCatalog([property(1, false), property(2, true)]);
      expect(catalogue.single.id, 2);
      expect(catalogue.single.photo, [1, 2, 3]);
      expect(catalogue.single.latitude, -7);
    },
  );

  testWidgets('empty local workspace uses zero metrics, not fixture data', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: LocalWorkspaceView(
          repository: _Repository([]),
          locationReader: const _Location(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(4));
    expect(find.text('Kelola kost'), findsOneWidget);
    expect(find.text('Jelajah kost'), findsOneWidget);
    expect(find.text('Preview · Data contoh'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
