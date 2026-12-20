import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kostku/app/routes/app_pages.dart';
import 'package:kostku/app/routes/app_routes.dart';
import 'package:kostku/core/services/auth_session_state.dart';
import 'package:kostku/core/theme/app_theme.dart';
import 'package:kostku/modules/workspace_preview/workspace_preview_view.dart';

void main() {
  Future<void> openPreview(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const WorkspacePreviewView(),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> selectRole(WidgetTester tester, String role) async {
    final finder = find.byKey(ValueKey('preview-role-$role'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('Preview Tenant mobile dan navigasi Jelajah', (tester) async {
    await openPreview(tester, const Size(390, 844));
    await selectRole(tester, 'tenant');
    expect(find.text('Halo, pencari kost!'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('nav-TEN-02')));
    await tester.pumpAndSettle();
    expect(find.text('Modul belum tersedia'), findsOneWidget);
    expect(find.text('TEN-02'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Preview Owner tablet menggunakan NavigationRail', (tester) async {
    await openPreview(tester, const Size(768, 1024));
    await selectRole(tester, 'owner');
    expect(find.text('Dashboard Pemilik'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('nav-OWN-02')));
    await tester.pumpAndSettle();
    expect(find.text('OWN-02'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Preview Admin desktop read-only dan kembali ke pemilih peran', (tester) async {
    await openPreview(tester, const Size(1440, 900));
    await selectRole(tester, 'admin');
    expect(find.text('Dashboard Admin'), findsOneWidget);
    expect(find.text('Distribusi status booking'), findsOneWidget);
    expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).extended, isTrue);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Kembali ke pilihan peran'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih ruang kerja'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Route preview menolak sesi yang belum login', (tester) async {
    Get.testMode = true;
    Get.put(AuthSessionState(isAuthenticated: false), permanent: true);
    addTearDown(() {
      Get.reset();
      Get.testMode = false;
    });
    await tester.pumpWidget(GetMaterialApp(
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.workspacePreview,
      getPages: AppPages.pages,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.text('Pilih ruang kerja'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
