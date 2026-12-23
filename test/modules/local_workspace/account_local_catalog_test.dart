import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/local_workspace/local_workspace_view.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

PropertyDraft _draft(
  String name, {
  int? id,
  bool listed = false,
  int available = 2,
}) => PropertyDraft(
  id: id,
  name: name,
  area: 'Jombang',
  address: 'Alamat pengujian',
  type: 'Campur',
  monthlyPrice: 500000,
  totalRooms: 3,
  availableRooms: available,
  facilities: const ['Wi-Fi', 'Parkir'],
  rules: '',
  photos: [
    Uint8List.fromList([1, 2, 3]),
  ],
  listedLocally: listed,
);

void main() {
  sqfliteFfiInit();

  test('account local catalogue shares listed properties, not private or guest drafts', () async {
    final dir = await Directory.systemTemp.createTemp(
      'kostku_account_catalog_',
    );
    addTearDown(() async => dir.delete(recursive: true));
    final database = '${dir.path}/account.db';
    SqlitePropertyDraftRepository open(String owner) =>
        SqlitePropertyDraftRepository(
          ownerId: owner,
          databaseName: database,
          factory: databaseFactoryFfi,
        );
    Future<T> using<T>(
      String owner,
      Future<T> Function(SqlitePropertyDraftRepository) work,
    ) async {
      final repository = open(owner);
      try {
        return await work(repository);
      } finally {
        await repository.close();
      }
    }

    final id = await using('account:owner-a', (r) async {
      await r.save(_draft('Private draft'));
      return r.save(_draft('Published kost', listed: true));
    });
    await using(
      'local-device-owner',
      (r) => r.save(_draft('Guest kost', listed: true)),
    );
    await using('account:tenant-b', (r) async {
      expect(await r.list(), isEmpty);
      final catalogue = localCatalog(await r.listAccountCatalog());
      expect(catalogue.single.name, 'Published kost');
      expect(catalogue.single.facilities, ['Wi-Fi', 'Parkir']);
      expect(catalogue.single.photo, [1, 2, 3]);
      expect(catalogue.single.availableRooms, 2);
      await expectLater(
        r.save(_draft('Cannot edit', id: id)),
        throwsStateError,
      );
      await r.delete(id);
      expect(
        localCatalog(await r.listAccountCatalog()).single.name,
        'Published kost',
      );
    });
    await using('account:owner-a', (r) async {
      await r.save(
        _draft('Published kost', id: id, listed: true, available: 1),
      );
    });
    await using('account:tenant-b', (r) async {
      expect(
        localCatalog(await r.listAccountCatalog()).single.availableRooms,
        1,
      );
    });
    await using('account:owner-a', (r) async {
      await r.save(_draft('Published kost', id: id));
    });
    await using('account:tenant-b', (r) async {
      expect(await r.listAccountCatalog(), isEmpty);
    });
    await using('account:owner-a', (r) async {
      await r.save(_draft('Published kost', id: id, listed: true));
      await r.delete(id);
    });
    await using('account:tenant-b', (r) async {
      expect(await r.listAccountCatalog(), isEmpty);
    });
  });
}
