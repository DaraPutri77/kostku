import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:kostku/app/routes/app_pages.dart';
import 'package:kostku/app/routes/app_routes.dart';
import 'package:kostku/modules/auth/login/login_controller.dart';
import 'package:kostku/modules/auth/register/register_controller.dart';
import 'package:kostku/modules/auth/register/register_view.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  Future<void> pumpRegisterAt(
    WidgetTester tester, {
    required double width,
    required double height,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Get.put(RegisterController());

    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: const RegisterView(),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      tester.takeException(),
      isNull,
      reason: 'Error rendering Register pada layar $width x $height',
    );
    expect(find.text('Buat akun KostKu'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));
  }

  testWidgets('Register tampil baik pada desktop', (tester) async {
    await pumpRegisterAt(tester, width: 1440, height: 900);
  });

  testWidgets('Register tampil baik pada tablet', (tester) async {
    await pumpRegisterAt(tester, width: 768, height: 1024);
  });

  testWidgets('Register tampil baik pada mobile', (tester) async {
    await pumpRegisterAt(tester, width: 360, height: 800);
  });

  testWidgets('Validasi wajib mengisi seluruh data dan persetujuan', (
    tester,
  ) async {
    await pumpRegisterAt(tester, width: 1440, height: 900);

    final button = find.text('Daftar Sekarang');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
    expect(find.text('Konfirmasi password wajib diisi'), findsOneWidget);
    expect(find.text('Persetujuan wajib dicentang.'), findsOneWidget);
  });

  testWidgets('Password dan konfirmasi dapat ditampilkan', (tester) async {
    await pumpRegisterAt(tester, width: 1440, height: 900);

    final password = find.byType(EditableText).at(2);
    final confirmation = find.byType(EditableText).at(3);

    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    expect(tester.widget<EditableText>(confirmation).obscureText, isTrue);

    final showPassword = find.byTooltip('Tampilkan password');
    await tester.ensureVisible(showPassword);
    await tester.tap(showPassword);
    await tester.pumpAndSettle();

    expect(tester.widget<EditableText>(password).obscureText, isFalse);

    final showConfirmation = find.byTooltip('Tampilkan konfirmasi password');
    await tester.ensureVisible(showConfirmation);
    await tester.tap(showConfirmation);
    await tester.pumpAndSettle();

    expect(tester.widget<EditableText>(confirmation).obscureText, isFalse);
  });

  testWidgets('Konfirmasi password harus sama', (tester) async {
    await pumpRegisterAt(tester, width: 1440, height: 900);

    await tester.enterText(find.byType(TextFormField).at(0), 'Amel Putri');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'amel@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password456');

    final button = find.text('Daftar Sekarang');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi password tidak sama'), findsOneWidget);
  });

  testWidgets('Form valid dapat divalidasi setelah menyetujui ketentuan', (
    tester,
  ) async {
    await pumpRegisterAt(tester, width: 1440, height: 900);

    await tester.enterText(find.byType(TextFormField).at(0), 'Amel Putri');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'amel@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');

    await tester.tap(find.byType(Checkbox));
    await tester.pump();

    final button = find.text('Daftar Sekarang');
    await tester.ensureVisible(button);
    await tester.tap(button);

    // RegisterController menampilkan Get.snackbar selama 3 detik.
    // Majukan fake clock agar timer snackbar selesai sebelum test ditutup.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Form tervalidasi'), findsOneWidget);
    expect(find.text('Persetujuan wajib dicentang.'), findsNothing);

    // Bersihkan timer durasi snackbar supaya tidak tertinggal setelah test.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('Login dapat membuka Register dan Register kembali ke Login', (
    tester,
  ) async {
    // Login menggunakan layout desktop pada lebar 1440 px.
    // Viewport ini memastikan tombol footer berada di area yang dapat disentuh.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        initialRoute: AppRoutes.login,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Senang bertemu kembali!'), findsOneWidget);
    expect(Get.isRegistered<LoginController>(), isTrue);

    final registerLink = find.text('Daftar sekarang');
    await tester.ensureVisible(registerLink);
    await tester.tap(registerLink);
    await tester.pumpAndSettle();

    expect(find.text('Buat akun KostKu'), findsOneWidget);
    expect(Get.isRegistered<RegisterController>(), isTrue);

    final loginLink = find.text('Masuk sekarang');
    await tester.ensureVisible(loginLink);
    await tester.tap(loginLink);
    await tester.pumpAndSettle();

    expect(find.text('Senang bertemu kembali!'), findsOneWidget);
    expect(Get.isRegistered<LoginController>(), isTrue);
  });
}
