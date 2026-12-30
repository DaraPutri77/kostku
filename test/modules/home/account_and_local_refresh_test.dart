import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:kostku/core/services/supabase_account_repository.dart';
import 'package:kostku/core/services/token_storage_service.dart';
import 'package:kostku/modules/home/account_home_view.dart';
import 'package:kostku/modules/home/home_controller.dart';
import 'package:kostku/modules/local_workspace/local_workspace_view.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';

class _Admin extends SupabaseAccountRepository {
  _Admin()
    : super(
        client: null,
        sessionStorage: AccountSessionStorage(TokenStorageService()),
      );

  int calls = 0;

  @override
  AccountProfile get profile => const AccountProfile(
    id: 'admin-test',
    fullName: 'Admin Uji',
    role: AccountRole.admin,
  );

  @override
  Future<List<AccountProfile>> listProfiles() async {
    calls++;
    if (calls == 1) return [profile];
    return [
      profile,
      const AccountProfile(
        id: 'owner-test',
        fullName: 'Pemilik Baru',
        role: AccountRole.owner,
      ),
    ];
  }
}

class _Local implements PropertyDraftRepository {
  final rows = <PropertyDraft>[];

  @override
  Future<List<PropertyDraft>> list() async => List.of(rows);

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
  void largeScreen(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  testWidgets('admin reload reads the updated account list', (tester) async {
    largeScreen(tester);
    final repository = _Admin();
    await tester.pumpWidget(
      MaterialApp(
        home: AccountHomeView(
          repository: repository,
          controller: HomeController(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 akun terdaftar'), findsOneWidget);
    await tester.tap(find.text('Muat ulang akun'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
    expect(find.text('2 akun terdaftar'), findsOneWidget);
    expect(find.text('Pemilik Baru'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest statistics refresh after local records change', (
    tester,
  ) async {
    largeScreen(tester);
    final repository = _Local();
    await tester.pumpWidget(
      MaterialApp(
        home: LocalWorkspaceView(
          repository: repository,
          locationReader: const _Location(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(4));
    repository.rows.add(
      PropertyDraft(
        id: 1,
        name: 'Kost lokal',
        area: 'Jombang',
        address: 'Alamat uji',
        type: 'Campur',
        monthlyPrice: 500000,
        totalRooms: 7,
        availableRooms: 3,
        facilities: const [],
        rules: '',
        photos: const [],
      ),
    );
    await tester.tap(find.byTooltip('Muat ulang statistik'));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
