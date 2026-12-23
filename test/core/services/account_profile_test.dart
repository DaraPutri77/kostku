import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/supabase_account_repository.dart';

void main() {
  test('profile role follows server row, not login choice', () {
    for (final role in AccountRole.values) {
      final profile = AccountProfile.fromRow({
        'id': 'user-1',
        'full_name': 'Akun Uji KostKu',
        'role': role.name,
      });
      expect(profile.role, role);
      expect(profile.id, 'user-1');
    }
  });

  test('unknown role fails closed', () {
    expect(
      () => AccountProfile.fromRow({
        'id': 'user-1',
        'full_name': 'Akun Uji',
        'role': 'superuser',
      }),
      throwsArgumentError,
    );
  });

  test('missing identity fails closed', () {
    expect(
      () => AccountProfile.fromRow({'full_name': 'Akun Uji', 'role': 'admin'}),
      throwsFormatException,
    );
  });
}
