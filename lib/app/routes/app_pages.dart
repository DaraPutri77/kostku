import '../../modules/local_workspace/local_workspace_view.dart';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:get/get.dart';

import '../../modules/workspace_preview/workspace_preview_view.dart';
import '../../core/services/auth_repository.dart';
import '../../core/services/supabase_account_repository.dart';

import '../../modules/auth/login/login_view.dart';
import '../../modules/auth/onboarding/onboarding_view.dart';
import '../../modules/auth/splash/splash_view.dart';
import '../../modules/auth/register_role/register_role_view.dart';
import '../../modules/auth/register/register_binding.dart';
import '../../modules/auth/register/register_view.dart';
import '../../modules/home/home_controller.dart';
import '../../modules/home/home_view.dart';
import '../bindings/initial_binding.dart';
import '../middleware/auth_middleware.dart';
import 'app_routes.dart';

class AppPages {
  static final pages = [
    GetPage(
      name: AppRoutes.localWorkspace,
      page: () => const LocalWorkspaceView(),
    ),
    if (kDebugMode)
      GetPage(
        name: AppRoutes.workspacePreview,
        page: () => Get.isRegistered<AuthRepository>() &&
            Get.find<AuthRepository>() is SupabaseAccountRepository
            ? const HomeView()
            : const WorkspacePreviewView(),
        binding: BindingsBuilder(() {
          Get.lazyPut<HomeController>(() => HomeController());
        }),
        middlewares: [AuthMiddleware()],
      ),
    GetPage(name: AppRoutes.splash, page: () => const SplashView()),
    GetPage(name: AppRoutes.onboarding, page: () => const OnboardingView()),
    GetPage(name: AppRoutes.registerRole, page: () => const RegisterRoleView()),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: InitialBinding(),
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterView(),
      binding: RegisterBinding(),
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<HomeController>(() => HomeController());
      }),
      middlewares: [AuthMiddleware()],
    ),
  ];
}
