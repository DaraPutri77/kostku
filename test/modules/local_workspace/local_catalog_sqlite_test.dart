import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/local_workspace/local_workspace_view.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

PropertyDraft record({int? id, bool listed = false, int available = 2}) =>
    PropertyDraft(
      id: id,
      name: 'Kost Uji Integrasi',
      area: 'Jombang',
      address: 'Alamat uji',
      type: 'Campur',
      monthlyPrice: 1200000,
      totalRooms: 5,
      availableRooms: available,
      facilities: const ['Wi-Fi'],
      rules: '',
      photos: [
        Uint8List.fromList([1, 2, 3]),
      ],
      listedLocally: listed,
      latitude: -7,
      longitude: 112,
      accuracy: 25,
    );

void main() {
  sqfliteFfiInit();
  test(
    'owner CRUD becomes real local search data across SQLite reopen',
    () async {
      final dir = await Directory.systemTemp.createTemp('kostku_integrated_');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });
      final path = '${dir.path}/local.db';
      SqlitePropertyDraftRepository open() => SqlitePropertyDraftRepository(
        ownerId: 'local-device-owner',
        databaseName: path,
        factory: databaseFactoryFfi,
      );
      final first = open();
      late final int id;
      try {
        expect(localCatalog(await first.list()), isEmpty);
        id = await first.save(record());
        expect(localCatalog(await first.list()), isEmpty);
        await first.save(record(id: id, listed: true));
        expect(
          localCatalog(await first.list()).single.name,
          'Kost Uji Integrasi',
        );
      } finally {
        await first.close();
      }
      final restarted = open();
      try {
        expect(localCatalog(await restarted.list()).single.photo, [1, 2, 3]);
        await restarted.save(record(id: id, listed: true, available: 1));
        expect(localCatalog(await restarted.list()).single.availableRooms, 1);
        await restarted.save(record(id: id, listed: false));
        expect(localCatalog(await restarted.list()), isEmpty);
        await restarted.delete(id);
        expect(await restarted.list(), isEmpty);
      } finally {
        await restarted.close();
      }
    },
  );
}
