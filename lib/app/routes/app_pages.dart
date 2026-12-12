import 'package:get/get.dart';

import '../../modules/auth/login/login_view.dart';
import '../bindings/initial_binding.dart';
import 'app_routes.dart';

class AppPages {
  static final pages = [
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: InitialBinding(),
    ),
  ];
}
