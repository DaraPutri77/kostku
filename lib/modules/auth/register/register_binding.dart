import 'package:get/get.dart';

import '../register_role/register_role_view.dart';
import 'register_controller.dart';

class RegisterBinding extends Bindings {
  @override
  void dependencies() {
    final argument = Get.arguments;
    final entry = argument is RegistrationEntry
        ? argument
        : argument is RegistrationRole
            ? RegistrationEntry(argument)
            : null;
    Get.lazyPut<RegisterController>(() => RegisterController(entry: entry));
  }
}
