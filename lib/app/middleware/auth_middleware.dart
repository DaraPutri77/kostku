import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/services/auth_session_state.dart';
import '../routes/app_routes.dart';

class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final authState = Get.find<AuthSessionState>();

    if (!authState.isAuthenticated) {
      return const RouteSettings(name: AppRoutes.login);
    }

    return null;
  }
}
