import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/kostku_components.dart';
import 'home_controller.dart';
import 'account_home_view.dart';
import '../../core/services/auth_repository.dart';
import '../../core/services/supabase_account_repository.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    if (Get.isRegistered<AuthRepository>()) {
      final repository = Get.find<AuthRepository>();
      if (repository is SupabaseAccountRepository) {
        return AccountHomeView(repository: repository, controller: controller);
      }
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('KostKu'),
        actions: [
          Obx(() {
            final loading = controller.isLoggingOut.value;
            return TextButton.icon(
              onPressed: loading ? null : controller.logout,
              icon: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout),
              label: Text(loading ? 'Keluar...' : 'Logout'),
            );
          }),
        ],
      ),
      body: KostKuFormPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const KostKuBrand(),
            const SizedBox(height: 24),
            KostKuCard(
              child: Column(
                children: [
                  const Icon(
                    Icons.home_work_rounded,
                    size: 56,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Selamat Datang di KostKu',
                    style: Theme.of(context).textTheme.headlineLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Anda berhasil masuk ke aplikasi.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          Get.toNamed<dynamic>(AppRoutes.localWorkspace),
                      icon: const Icon(Icons.storage_outlined),
                      label: const Text('Ruang kerja lokal'),
                    ),
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 20),
                    const KostKuNotice(
                      message: 'Akun ReqRes belum memiliki peran server. Dashboard tersedia sebagai preview pengembangan saja.',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () =>
                            Get.toNamed<dynamic>(AppRoutes.workspacePreview),
                        child: const Text('Preview dashboard'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
