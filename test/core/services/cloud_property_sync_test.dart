import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/cloud_property_repository.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

PropertyDraft sample({
  int? id,
  int revision = 0,
  int price = 500000,
  bool listed = true,
  String name = 'Kost uji T14',
}) => PropertyDraft(
  id: id,
  cloudRevision: revision,
  name: name,
  area: 'Jombang',
  address: 'Alamat pengujian',
  type: 'Campur',
  monthlyPrice: price,
  totalRooms: 3,
  availableRooms: 2,
  facilities: ['Wi-Fi'],
  rules: '',
  photos: [
    Uint8List.fromList([1, 2, 3]),
  ],
  listedLocally: listed,
);

class FakeCloud implements PropertyCloudGateway {
  bool online = false;
  bool loseResponse = false;
  final records = <String, Map<String, dynamic>>{};
  final drafts = <String, PropertyDraft>{};
  int commits = 0;

  @override
  Future<CloudApplyResult> apply(PendingProperty item) async {
    if (!online) throw StateError('offline');
    final previous = records[item.cloudId];
    final revision = previous?['revision'] as int? ?? 0;
    if (previous?['operation'] == item.operation) {
      return CloudApplyResult(revision);
    }
    if (revision != item.revision || previous?['deleted'] == true) {
      return CloudApplyResult(revision, conflict: true);
    }
    records[item.cloudId] = {
      'id': item.cloudId,
      'revision': revision + 1,
      'deleted': item.deleted,
      'operation': item.operation,
    };
    drafts[item.cloudId] = item.draft;
    commits++;
    if (loseResponse) {
      loseResponse = false;
      throw StateError('Response lost after server commit');
    }
    return CloudApplyResult(revision + 1);
  }

  @override
  Future<List<Map<String, dynamic>>> ownerRows() async {
    if (!online) throw StateError('offline');
    return records.values.toList();
  }

  @override
  Future<PropertyDraft> downloadDraft(Map<String, dynamic> row) async =>
      drafts[row['id']]!;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late FakeCloud cloud;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('kostku_cloud_');
    cloud = FakeCloud();
    addTearDown(() async {
      await dir.delete(recursive: true);
    });
  });

  SqlitePropertyDraftRepository local(
    String name, {
    bool enabled = true,
    String owner = 'account:owner-a',
  }) => SqlitePropertyDraftRepository(
    ownerId: owner,
    factory: databaseFactoryFfi,
    databaseName: '${dir.path}/$name.db',
    cloudEnabled: enabled,
  );

  test('offline save persists, retry is idempotent, second device imports update and deletion', () async {
    final first = CloudPropertyRepository(
      local('first'),
      cloud,
      autoSync: false,
    );
    final second = CloudPropertyRepository(
      local('second'),
      cloud,
      autoSync: false,
    );
    addTearDown(first.close);
    addTearDown(second.close);
    final id = await first.save(sample());
    await first.sync();
    expect((await first.list()).single.isSynced, isFalse);
    expect(cloud.records, isEmpty);
    cloud.online = true;
    cloud.loseResponse = true;
    await first.sync();
    expect((await first.list()).single.isSynced, isFalse);
    expect(cloud.commits, 1);
    await first.sync();
    final synced = (await first.list()).single;
    expect(synced.isSynced, isTrue);
    expect(cloud.records.length, 1);
    expect(cloud.commits, 1);
    await second.sync();
    expect((await second.list()).single.facilities, ['Wi-Fi']);
    expect((await second.list()).single.photos.single, [1, 2, 3]);
    await first.save(
      sample(id: id, revision: synced.cloudRevision, price: 650000),
    );
    await first.sync();
    await second.sync();
    expect((await second.list()).single.monthlyPrice, 650000);
    cloud.online = false;
    await first.delete(id);
    await first.sync();
    expect(await first.list(), isEmpty);
    expect(cloud.records.values.single['deleted'], isFalse);
    cloud.online = true;
    await first.sync();
    await second.sync();
    expect(cloud.records.values.single['deleted'], isTrue);
    expect(await second.list(), isEmpty);
  });

  test(
    'legacy account data is preserved privately and guest records stay local',
    () async {
      final old = local('legacy', enabled: false);
      await old.save(sample(name: 'Kost lama'));
      await old.close();
      final guest = local(
        'legacy',
        enabled: false,
        owner: 'local-device-owner',
      );
      await guest.save(sample(name: 'Tamu'));
      await guest.close();
      final repo = local('legacy');
      addTearDown(repo.close);
      final pending = await repo.pending();
      expect(pending.single.draft.name, 'Kost lama');
      expect(pending.single.draft.listedLocally, isFalse);
      expect(pending.single.draft.photos.single, [1, 2, 3]);
      expect((await repo.pending()).single.cloudId, pending.single.cloudId);
    },
  );

  test(
    'offline edits on two devices do not silently overwrite server',
    () async {
      final first = CloudPropertyRepository(local('a'), cloud, autoSync: false);
      final second = CloudPropertyRepository(
        local('b'),
        cloud,
        autoSync: false,
      );
      addTearDown(first.close);
      addTearDown(second.close);
      cloud.online = true;
      await first.save(sample());
      await first.sync();
      await second.sync();
      final a = (await first.list()).single;
      final b = (await second.list()).single;
      await first.save(
        sample(id: a.id, revision: a.cloudRevision, price: 600000),
      );
      await first.sync();
      await second.save(
        sample(id: b.id, revision: b.cloudRevision, price: 700000),
      );
      await second.sync();
      expect((await second.list()).single.syncConflict, isTrue);
      expect((await second.list()).single.monthlyPrice, 700000);
      expect(cloud.drafts.values.single.monthlyPrice, 600000);
      await second.sync(useServerForConflicts: true);
      expect((await second.list()).single.monthlyPrice, 600000);
      expect((await second.list()).single.syncConflict, isFalse);
    },
  );
}
