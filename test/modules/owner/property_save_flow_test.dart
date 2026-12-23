import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/owner/properties/owner_properties_view.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';

/// UI test double only. Existing repository tests exercise actual SQLite.
class _TestRepository implements PropertyDraftRepository {
  final _records = <PropertyDraft>[];
  bool failSave = false;
  bool omitSavedRow = false;
  int saves = 0;
  int reads = 0;

  @override
  Future<List<PropertyDraft>> list() async {
    reads++;
    return List.of(_records);
  }

  @override
  Future<int> save(PropertyDraft draft) async {
    saves++;
    if (failSave) {
      throw StateError('Simulated storage failure');
    }
    final id = draft.id ?? 1;
    if (!omitSavedRow) {
      _records.removeWhere((row) => row.id == id);
      _records.add(
        PropertyDraft(
          id: id,
          name: draft.name,
          area: draft.area,
          address: draft.address,
          type: draft.type,
          monthlyPrice: draft.monthlyPrice,
          totalRooms: draft.totalRooms,
          availableRooms: draft.availableRooms,
          facilities: draft.facilities,
          rules: draft.rules,
          photos: draft.photos,
          listedLocally: draft.listedLocally,
          latitude: draft.latitude,
          longitude: draft.longitude,
          accuracy: draft.accuracy,
        ),
      );
    }
    return id;
  }

  @override
  Future<void> delete(int id) async {
    _records.removeWhere((row) => row.id == id);
  }
}

Future<void> _openForm(WidgetTester tester, _TestRepository repo) async {
  tester.view.physicalSize = const Size(900, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(home: OwnerPropertiesView(repository: repo)),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tambah kost'));
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, {String available = '3'}) async {
  final values = [
    'Kost Uji Amel',
    'Jombang',
    'Alamat uji',
    '1250000',
    '10',
    available,
  ];
  for (var i = 0; i < values.length; i++) {
    final field = find.byType(TextFormField).at(i);
    await tester.ensureVisible(field);
    await tester.enterText(field, values[i]);
    await tester.pump();
  }
}

Finder get _saveButton => find.byKey(const ValueKey('save-property'));

void main() {
  testWidgets('valid draft saves and dashboard shows read-back data', (
    tester,
  ) async {
    final repo = _TestRepository();
    await _openForm(tester, repo);
    await _fill(tester);
    final wifi = find.widgetWithText(FilterChip, 'Wi-Fi');
    await tester.ensureVisible(wifi);
    await tester.tap(wifi);
    await tester.pumpAndSettle();
    expect(_saveButton, findsOneWidget);
    await tester.tap(_saveButton);
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(repo.reads, greaterThanOrEqualTo(2));
    expect((await repo.list()).single.totalRooms, 10);
    expect((await repo.list()).single.facilities, ['Wi-Fi']);
    expect(find.text('Kost Uji Amel'), findsOneWidget);
    final facility = find.widgetWithText(Chip, 'Wi-Fi');
    expect(facility, findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Kost tersimpan.'), findsOneWidget);
    expect(find.byKey(const ValueKey('property-save-status')), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Kost tersimpan.'), findsOneWidget);
  });

  testWidgets(
    'invalid offscreen fields report visible error and do not write',
    (tester) async {
      final repo = _TestRepository();
      await _openForm(tester, repo);
      await tester.tap(_saveButton);
      await tester.pumpAndSettle();
      expect(repo.saves, 0);
      expect(
        find.widgetWithText(
          SnackBar,
          'Nama kost, area, dan alamat wajib diisi.',
        ),
        findsOneWidget,
      );
      expect(_saveButton, findsOneWidget);
    },
  );

  testWidgets('failed write stays on form and reports storage error', (
    tester,
  ) async {
    final repo = _TestRepository()..failSave = true;
    await _openForm(tester, repo);
    await _fill(tester);
    await tester.tap(_saveButton);
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(await repo.list(), isEmpty);
    expect(_saveButton, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('Kost gagal disimpan ke SQLite'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'Kost Uji Amel',
    );
  });

  testWidgets('missing database read-back cannot be reported as success', (
    tester,
  ) async {
    final repo = _TestRepository()..omitSavedRow = true;
    await _openForm(tester, repo);
    await _fill(tester);
    await tester.tap(_saveButton);
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(repo.reads, greaterThanOrEqualTo(2));
    expect(
      find.textContaining('Kost belum ditemukan saat membaca ulang SQLite'),
      findsOneWidget,
    );
    expect(find.text('Kost tersimpan.'), findsNothing);
    expect(find.byKey(const ValueKey('property-save-status')), findsOneWidget);
    final add = find.byKey(const ValueKey('add-property'));
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
  });

  testWidgets('cancel returns without claiming a successful save', (
    tester,
  ) async {
    final repo = _TestRepository();
    await _openForm(tester, repo);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(repo.saves, 0);
    expect(find.text('Belum ada kost'), findsOneWidget);
    expect(find.byKey(const ValueKey('property-save-status')), findsNothing);
  });
}
