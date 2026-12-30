import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/modules/tenant/explore/explore_filter.dart';
import 'package:kostku/modules/tenant/explore/tenant_explore_view.dart';

class _Location implements LocationReader {
  const _Location();

  @override
  Future<DeviceLocation> locate() async =>
      throw const DeviceLocationException(DeviceLocationFailure.denied);
}

ExploreListing _listing(
  int price, {
  int id = 1,
  String name = 'Rebahan Kost',
}) => ExploreListing(
  id: id,
  name: name,
  area: 'Diwek',
  address: 'Alamat uji',
  monthlyPrice: price,
  type: 'Putra',
  availableRooms: 2,
  facilities: const ['Wi-Fi'],
);

Future<void> _open(
  WidgetTester tester,
  ExploreLoader loader, {
  Stream<int>? updates,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 1600);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: TenantExploreView(
        locationReader: const _Location(),
        loader: loader,
        catalogUpdates: updates,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _refresh(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Muat ulang katalog'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('manual refresh replaces stale price and adds new cloud row', (
    tester,
  ) async {
    final updates = StreamController<int>.broadcast();
    var rows = [_listing(600000)];
    var calls = 0;
    await _open(tester, () async {
      calls++;
      return List.of(rows);
    }, updates: updates.stream);
    expect(find.text('Rp600.000/bulan'), findsOneWidget);
    rows = [
      _listing(750000),
      _listing(550000, id: 2, name: 'Kost Testing Offline'),
    ];
    await _refresh(tester);
    expect(calls, 2);
    expect(find.text('Rp600.000/bulan'), findsNothing);
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    expect(find.text('Kost Testing Offline'), findsOneWidget);
    // A second refresh must also work: the loading guard is released.
    rows = [_listing(800000)];
    await _refresh(tester);
    expect(calls, 3);
    expect(find.text('Rp800.000/bulan'), findsOneWidget);
    expect(find.text('Kost Testing Offline'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await updates.close();
  });

  testWidgets('realtime invalidates twice; poll also works without events', (
    tester,
  ) async {
    final updates = StreamController<int>.broadcast();
    var rows = [_listing(600000)];
    await _open(tester, () async => List.of(rows), updates: updates.stream);
    rows = [_listing(750000)];
    updates.add(2);
    await tester.pumpAndSettle();
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    rows = [];
    updates.add(3);
    await tester.pumpAndSettle();
    expect(find.text('Rebahan Kost'), findsNothing);
    expect(find.text('0 hasil'), findsOneWidget);
    rows = [_listing(900000)];
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Rp900.000/bulan'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await updates.close();
  });

  testWidgets('event during refresh is queued and fetches the latest rows', (
    tester,
  ) async {
    final updates = StreamController<int>.broadcast();
    final pending = Completer<List<ExploreListing>>();
    var calls = 0;
    await _open(tester, () {
      calls++;
      if (calls == 1) return Future.value([_listing(600000)]);
      if (calls == 2) return pending.future;
      return Future.value([_listing(800000)]);
    }, updates: updates.stream);
    await tester.tap(find.byTooltip('Muat ulang katalog'));
    await tester.pump();
    updates.add(2);
    updates.add(3);
    await tester.pump();
    expect(calls, 2);
    pending.complete([_listing(750000)]);
    await tester.pumpAndSettle();
    expect(calls, 3);
    expect(find.text('Rp800.000/bulan'), findsOneWidget);
    expect(find.text('Rp750.000/bulan'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await updates.close();
  });

  testWidgets('local catalogue recovers after timeout and ignores late data', (
    tester,
  ) async {
    final pending = Completer<List<ExploreListing>>();
    var calls = 0;
    await _open(tester, () {
      calls++;
      if (calls == 1) return Future.value([_listing(600000)]);
      if (calls == 2) return pending.future;
      return Future.value([_listing(750000)]);
    });
    await tester.tap(find.byTooltip('Muat ulang katalog'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 45));
    await tester.pumpAndSettle();
    expect(find.text('Katalog belum tersedia'), findsOneWidget);
    expect(find.text('Rp600.000/bulan'), findsNothing);
    await _refresh(tester);
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    pending.complete([_listing(600000)]);
    await tester.pumpAndSettle();
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    expect(find.text('Rp600.000/bulan'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('synchronous loader error does not block another refresh', (
    tester,
  ) async {
    var calls = 0;
    await _open(tester, () {
      calls++;
      if (calls == 1) throw StateError('uji kegagalan');
      return Future.value([_listing(750000)]);
    });
    expect(find.text('Katalog belum tersedia'), findsOneWidget);
    await _refresh(tester);
    expect(find.text('Rp750.000/bulan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
