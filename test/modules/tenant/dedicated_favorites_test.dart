import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/core/services/favorite_store.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';
import 'package:kostku/modules/tenant/explore/tenant_explore_view.dart';

class _Location implements LocationReader {
  @override
  Future<DeviceLocation> locate() async =>
      throw const DeviceLocationException(DeviceLocationFailure.denied);
}

class _ServerFake implements FavoriteRepository {
  final Set<int> saved = {};
  bool fail = false;

  @override
  Future<Set<int>> load() async => Set<int>.of(saved);

  @override
  Future<void> setSaved(int id, bool value) async {
    if (fail) {
      throw StateError('network failure');
    }
    if (value) {
      saved.add(id);
    } else {
      saved.remove(id);
    }
  }
}

const _available = ExploreListing(
  id: 1,
  name: 'Kost A',
  area: 'A',
  address: 'Alamat A',
  type: 'Putri',
  monthlyPrice: 500000,
  availableRooms: 1,
  facilities: [],
);
const _full = ExploreListing(
  id: 2,
  name: 'Kost B',
  area: 'B',
  address: 'Alamat B',
  type: 'Putra',
  monthlyPrice: 900000,
  availableRooms: 0,
  facilities: [],
);

void main() {
  test('confirmed write persists across controller instances', () async {
    final repo = _ServerFake();
    final first = FavoriteStore(repo);
    await first.reload();
    await first.toggle(2);
    expect(first.contains(2), isTrue);
    first.dispose();
    final next = FavoriteStore(repo);
    await next.reload();
    expect(next.ids, {2});
    await next.toggle(2);
    expect(repo.saved, isEmpty);
    next.dispose();
  });

  test(
    'failed favorite write does not show success and reload recovers',
    () async {
      final repo = _ServerFake()..fail = true;
      final store = FavoriteStore(repo);
      await store.reload();
      await store.toggle(1);
      expect(store.contains(1), isFalse);
      expect(store.error, isNotNull);
      expect(store.canToggle, isFalse);
      repo.fail = false;
      await store.reload();
      await store.toggle(1);
      expect(store.contains(1), isTrue);
      store.dispose();
    },
  );

  testWidgets('favorite page ignores explore filter and detail removes it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 1700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repo = _ServerFake()..saved.add(2);
    var favoritePage = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => TenantExploreView(
            locationReader: _Location(),
            loader: () async => [_available, _full],
            favoriteRepository: repo,
            favoritesPage: favoritePage,
            onOpenFavorites: () => setState(() => favoritePage = true),
            onOpenBrowse: () => setState(() => favoritePage = false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Putri'));
    await tester.pumpAndSettle();
    expect(find.text('Kost A'), findsOneWidget);
    expect(find.text('Kost B'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, 'Favorit'));
    await tester.pumpAndSettle();
    expect(find.text('Kost B'), findsOneWidget);
    expect(find.text('Kost A'), findsNothing);
    expect(find.text('Kamar penuh'), findsOneWidget);
    await tester.tap(find.text('Lihat detail'));
    await tester.pumpAndSettle();
    expect(find.text('Detail kost'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus dari favorit').last);
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Belum ada favorit'), findsOneWidget);
    await tester.tap(find.text('Jelajah kost'));
    await tester.pumpAndSettle();
    expect(find.text('Kost A'), findsOneWidget);
    expect(find.text('Kost B'), findsNothing);
    await tester.tap(find.byTooltip('Simpan ke favorit').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Favorit'));
    await tester.pumpAndSettle();
    expect(find.text('Kost A'), findsOneWidget);
    expect(repo.saved, {1});
    expect(tester.takeException(), isNull);
  });
}
