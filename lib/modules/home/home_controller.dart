import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/auth_repository.dart';
import '../../core/services/auth_session_state.dart';
import '../../core/services/supabase_account_repository.dart';

class HomeController extends GetxController {
  final isLoggingOut = false.obs;

  Future<void> logout() async {
    if (isLoggingOut.value) return;

    isLoggingOut.value = true;

    try {
      await Get.find<AuthRepository>().logout();

      Get.find<AuthSessionState>().markLoggedOut();

      Get.offAllNamed(AppRoutes.login);
    } catch (_) {
      final repository = Get.find<AuthRepository>();
      if (repository is SupabaseAccountRepository && repository.profile == null) {
        Get.find<AuthSessionState>().markLoggedOut();
        Get.offAllNamed(AppRoutes.login);
        Get.snackbar(
          'Sesi aplikasi ditutup',
          'Pencabutan sesi server belum terkonfirmasi. Periksa koneksi.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }
      Get.snackbar(
        'Logout gagal',
        'Tidak dapat menghapus sesi. Silakan coba kembali.',
        snackPosition: SnackPosition.BOTTOM,
      );

      isLoggingOut.value = false;
    }
  }
}
