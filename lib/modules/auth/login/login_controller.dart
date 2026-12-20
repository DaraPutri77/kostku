// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../register_role/register_role_view.dart';
import '../../../core/services/auth_api_service.dart';
import '../../../core/services/auth_repository.dart';
import '../../../core/services/auth_session_state.dart';

class LoginController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final RxBool isPasswordHidden = true.obs;
  final RxBool isLoading = false.obs;
  final RxBool rememberMe = false.obs;

  static const Color forest = AppColors.primary;
  static const Color forestDark = AppColors.primaryDark;
  static const Color error = AppColors.error;

  void togglePasswordVisibility() {
    isPasswordHidden.value = !isPasswordHidden.value;
  }

  void toggleRememberMe([bool? value]) {
    rememberMe.value = value ?? !rememberMe.value;
  }

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }

    if (!GetUtils.isEmail(value.trim())) {
      return 'Masukkan email yang valid';
    }

    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi';
    }

    if (value.length < 6) {
      return 'Password minimal 6 karakter';
    }

    return null;
  }

  Future<void> login() async {
    if (isLoading.value) return;

    FocusManager.instance.primaryFocus?.unfocus();

    if (!(formKey.currentState?.validate() ?? false)) {
      return;
    }

    isLoading.value = true;

    try {
      await Get.find<AuthRepository>().login(
        email: emailController.text.trim(),
        password: passwordController.text,
        persistSession: rememberMe.value,
      );

      Get.find<AuthSessionState>().markAuthenticated();

      Get.offAllNamed(AppRoutes.home);

      Get.snackbar(
        'Login berhasil',
        'Selamat datang di KostKu.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: forestDark,
        colorText: Colors.white,
      );
    } on AuthApiException catch (e) {
      Get.snackbar(
        'Login gagal',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: error,
        colorText: Colors.white,
      );
    } catch (_) {
      Get.snackbar(
        'Terjadi kesalahan',
        'Tidak dapat menghubungi server. Periksa koneksi internet.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: error,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void showForgotPasswordMessage() {
    Get.snackbar(
      'Lupa Password',
      'Silakan hubungi administrator untuk pemulihan akun.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: forest,
      colorText: Colors.white,
    );
  }

  Future<void> showRegisterMessage() async {
    final role = await Get.toNamed<dynamic>(AppRoutes.registerRole);
    if (role is RegistrationRole && !isClosed) {
      Get.toNamed(
        AppRoutes.register,
        arguments: RegistrationEntry(role, fromLogin: true),
      );
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
