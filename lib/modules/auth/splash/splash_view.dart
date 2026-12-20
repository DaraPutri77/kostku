import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/auth_repository.dart';
import '../../../core/services/auth_session_state.dart';
import '../../../widgets/kostku_components.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _restoreSession();
    });
  }

  Future<void> _restoreSession() async {
    setState(() => failed = false);
    try {
      final authenticated = await Get.find<AuthRepository>().isAuthenticated();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      final state = Get.find<AuthSessionState>();
      if (authenticated) {
        state.markAuthenticated();
        Get.offAllNamed(AppRoutes.home);
      } else {
        state.markLoggedOut();
        Get.offAllNamed(AppRoutes.onboarding);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.primary,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const KostKuBrand(inverse: true),
                const SizedBox(height: 48),
                if (failed) ...[
                  const Text('Sesi tidak dapat diperiksa. Silakan coba kembali.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
                    onPressed: _restoreSession,
                    child: const Text('Coba lagi'),
                  ),
                ] else ...[
                  const LinearProgressIndicator(color: AppColors.secondaryContainer, backgroundColor: AppColors.primaryDark),
                  const SizedBox(height: 12),
                  const Text('Memeriksa sesi...', style: TextStyle(color: Colors.white)),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
