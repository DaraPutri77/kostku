import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/place_search_service.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';
import 'package:kostku/modules/owner/properties/owner_properties_view.dart';
import 'package:kostku/modules/owner/property_form/property_form_view.dart';

class _Repo implements PropertyDraftRepository {
  PropertyDraft? saved;
  @override
  Future<List<PropertyDraft>> list() async => [?saved];
  @override
  Future<int> save(PropertyDraft draft) async {
    saved = draft;
    return 1;
  }

  @override
  Future<void> delete(int id) async {}
}

void main() {
  testWidgets('manual property pin saves coordinates without GPS accuracy', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _Repo();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<int>(
                MaterialPageRoute(
                  builder: (_) => PropertyFormView(
                    repository: repository,
                    draft: PropertyDraft(
                      name: 'Kost uji',
                      area: 'Area uji',
                      address: 'Alamat uji',
                      type: 'Putri',
                      monthlyPrice: 500000,
                      totalRooms: 2,
                      availableRooms: 1,
                      facilities: [],
                      rules: '',
                      photos: [],
                    ),
                    pointPicker: () async => const PlaceSelection(
                      name: 'Titik uji',
                      label: 'Titik uji',
                      latitude: -7.01,
                      longitude: 112.02,
                      manualPoint: true,
                    ),
                  ),
                ),
              ),
              child: const Text('Buka form'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka form'));
    await tester.pumpAndSettle();
    final button = find.text('Tentukan titik kost di peta');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-property')));
    await tester.pumpAndSettle();
    expect(repository.saved?.latitude, -7.01);
    expect(repository.saved?.longitude, 112.02);
    expect(repository.saved?.accuracy, isNull);
    expect(repository.saved?.address, 'Alamat uji');
    expect(tester.takeException(), isNull);
  });
  testWidgets('owner search survives reload and can be cleared', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1300);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _Repo()
      ..saved = PropertyDraft(
        id: 1,
        name: 'Kost uji',
        area: 'Area uji',
        address: 'Alamat uji',
        type: 'Putri',
        monthlyPrice: 500000,
        totalRooms: 2,
        availableRooms: 1,
        facilities: [],
        rules: '',
        photos: [],
      );
    await tester.pumpWidget(
      MaterialApp(home: OwnerPropertiesView(repository: repository)),
    );
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.ensureVisible(search);
    await tester.enterText(search, 'tidak cocok');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada properti yang cocok.'), findsOneWidget);
    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, 'tidak cocok');
    final clear = find.byTooltip('Hapus pencarian properti');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(find.text('Kost uji'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
