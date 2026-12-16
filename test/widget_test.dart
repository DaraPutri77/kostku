// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:kostku/modules/auth/login/login_controller.dart';
import 'package:kostku/modules/auth/login/login_view.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  // ============================================================
  // RESPONSIVE TEST HELPER
  // ============================================================

  Future<void> pumpLoginAt(
    WidgetTester tester, {
    required double width,
    required double height,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, height);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Get.put(LoginController());

    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: const LoginView(),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      tester.takeException(),
      isNull,
      reason: 'Error rendering pada layar $width x $height',
    );

    expect(find.text('Senang bertemu kembali!'), findsOneWidget);
    expect(find.text('Ingat saya'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  }

  // ============================================================
  // TEST 1: DESKTOP
  // ============================================================

  testWidgets('Login tampil baik pada desktop', (tester) async {
    await pumpLoginAt(tester, width: 1440, height: 900);
  });

  // ============================================================
  // TEST 2: TABLET
  // ============================================================

  testWidgets('Login tampil baik pada tablet', (tester) async {
    await pumpLoginAt(tester, width: 768, height: 1024);
  });

  // ============================================================
  // TEST 3: MOBILE
  // ============================================================

  testWidgets('Login tampil baik pada mobile', (tester) async {
    await pumpLoginAt(tester, width: 360, height: 800);
  });

  // ============================================================
  // TEST 4: REMEMBER ME
  // ============================================================

  testWidgets('Checkbox Ingat Saya berfungsi', (tester) async {
    await pumpLoginAt(tester, width: 390, height: 844);

    final checkbox = find.byType(Checkbox);

    await tester.ensureVisible(checkbox);
    await tester.pumpAndSettle();

    await tester.tap(checkbox);
    await tester.pump();

    expect(Get.find<LoginController>().rememberMe.value, isTrue);
  });

  // ============================================================
  // TEST 5: PASSWORD VISIBILITY
  // ============================================================

  testWidgets('Password dapat ditampilkan dan disembunyikan', (tester) async {
    await pumpLoginAt(tester, width: 390, height: 844);

    final passwordInput = find.byType(EditableText).at(1);

    // Password awalnya tersembunyi.
    expect(tester.widget<EditableText>(passwordInput).obscureText, isTrue);

    // Pastikan tombol tampil password berada di layar.
    final showPassword = find.byTooltip('Tampilkan password');

    await tester.ensureVisible(showPassword);
    await tester.pumpAndSettle();

    await tester.tap(showPassword);
    await tester.pumpAndSettle();

    // Password sekarang terlihat.
    expect(tester.widget<EditableText>(passwordInput).obscureText, isFalse);

    // Pastikan tombol sembunyikan password berada di layar.
    final hidePassword = find.byTooltip('Sembunyikan password');

    await tester.ensureVisible(hidePassword);
    await tester.pumpAndSettle();

    await tester.tap(hidePassword);
    await tester.pumpAndSettle();

    // Password kembali tersembunyi.
    expect(tester.widget<EditableText>(passwordInput).obscureText, isTrue);
  });
}
