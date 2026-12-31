import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/account_profile_service.dart';
import 'package:kostku/modules/profile/account_profile_panel.dart';
import 'package:kostku/widgets/kostku_welcome_banner.dart';

class _ProfileGateway implements AccountProfileGateway {
  _ProfileGateway(String role)
    : current = AccountDetails(
        name: 'Nama Awal',
        email: 'uji@example.test',
        role: role,
      );
  AccountDetails current;
  AvatarChange? lastChange;

  @override
  Future<AccountDetails> load() async => current;
  @override
  Future<AccountDetails> save({
    required String name,
    required String phone,
    required String address,
    required AvatarChange avatarChange,
    AvatarSelection? avatar,
  }) async {
    lastChange = avatarChange;
    current = AccountDetails(
      name: name,
      email: current.email,
      role: current.role,
      phone: phone,
      address: address,
      avatarBytes: switch (avatarChange) {
        AvatarChange.keep => current.avatarBytes,
        AvatarChange.replace => avatar!.bytes,
        AvatarChange.remove => null,
      },
      avatarPath: switch (avatarChange) {
        AvatarChange.keep => current.avatarPath,
        AvatarChange.replace => 'test.png',
        AvatarChange.remove => null,
      },
    );
    return current;
  }
}

void main() {
  for (final role in ['owner', 'tenant']) {
    testWidgets('$role profile displays all fields immediately after save', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final service = _ProfileGateway(role);
      await tester.pumpWidget(
        MaterialApp(
          home: AccountProfilePanel(
            service: service,
            initialName: 'Nama Awal',
            role: role,
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-account-profile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Nama Baru',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-phone')),
        '08123456789',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-address')),
        'Alamat uji 12',
      );
      final save = find.byKey(const ValueKey('save-account-profile'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Nama Baru'), findsWidgets);
      expect(find.text('08123456789'), findsOneWidget);
      expect(find.text('Alamat uji 12'), findsOneWidget);
      expect(find.text('Profil berhasil diperbarui.'), findsOneWidget);
      expect(service.current.role, role);
      expect(tester.takeException(), isNull);
    });
  }
  test('photo validation rejects unsupported formats', () {
    expect(
      () => AvatarSelection.fromBytes(base64Decode('aGVsbG8=')),
      throwsFormatException,
    );
  });
  testWidgets('selection is previewed and submitted as a replacement', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final service = _ProfileGateway('owner');
    final image = AvatarSelection.fromBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aLOMAAAAASUVORK5CYII=',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<AccountDetails>(
                MaterialPageRoute<AccountDetails>(
                  builder: (_) => AccountProfileEditor(
                    service: service,
                    initial: service.current,
                    pickPhoto: (_) async => image,
                  ),
                ),
              ),
              child: const Text('Buka editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih foto'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus foto'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(service.lastChange, isNull);
    final save = find.byKey(const ValueKey('save-account-profile'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(service.lastChange, AvatarChange.replace);
    expect(service.current.avatarBytes, image.bytes);
  });
  testWidgets('welcome banner fits a small mobile viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.topCenter,
              child: KostKuWelcomeBanner(
                title: 'Cari kost',
                subtitle: 'Pilih lokasi, harga, dan fasilitas.',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cari kost'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
