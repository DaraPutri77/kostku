import 'package:flutter/material.dart';
import 'package:get/get.dart';

class LoginController extends GetxController {
  // ============================================================
  // FORM
  // ============================================================

  final formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();

  final passwordController = TextEditingController();

  // ============================================================
  // REACTIVE STATE
  // ============================================================

  final RxBool isPasswordHidden = true.obs;

  final RxBool isLoading = false.obs;

  final RxBool rememberMe = false.obs;

  // ============================================================
  // DESIGN COLORS
  // ============================================================

  static const Color forest = Color(0xFF24483D);

  static const Color forestDark = Color(0xFF17372E);

  static const Color error = Color(0xFFD65B50);

  // ============================================================
  // PASSWORD VISIBILITY
  // ============================================================

  void togglePasswordVisibility() {
    isPasswordHidden.value = !isPasswordHidden.value;
  }

  // ============================================================
  // REMEMBER ME
  // ============================================================

  void toggleRememberMe([bool? value]) {
    rememberMe.value = value ?? !rememberMe.value;
  }

  // ============================================================
  // EMAIL VALIDATION
  // ============================================================

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }

    if (!GetUtils.isEmail(value.trim())) {
      return 'Masukkan email yang valid';
    }

    return null;
  }

  // ============================================================
  // PASSWORD VALIDATION
  // ============================================================

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi';
    }

    if (value.length < 6) {
      return 'Password minimal 6 karakter';
    }

    return null;
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> login() async {
    if (isLoading.value) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final valid = formKey.currentState?.validate() ?? false;

    if (!valid) {
      return;
    }

    emailController.text = emailController.text.trim();

    isLoading.value = true;

    try {
      // SIMULASI SEMENTARA.
      // REST API akan diintegrasikan pada tahap autentikasi backend.

      await Future.delayed(const Duration(milliseconds: 500));

      Get.snackbar(
        'Form berhasil divalidasi',
        'Form siap dihubungkan dengan REST API KostKu.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: forestDark,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 14,
        duration: const Duration(seconds: 3),
      );
    } catch (_) {
      Get.snackbar(
        'Terjadi kesalahan',
        'Silakan coba kembali.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: error,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 14,
        duration: const Duration(seconds: 3),
      );
    } finally {
      isLoading.value = false;
    }
  }

  // ============================================================
  // FORGOT PASSWORD
  // ============================================================

  void showForgotPasswordMessage() {
    Get.snackbar(
      'Lupa Password',
      'Fitur pemulihan password akan dikembangkan berikutnya.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: forest,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 14,
      duration: const Duration(seconds: 3),
    );
  }

  // ============================================================
  // REGISTER
  // ============================================================

  void showRegisterMessage() {
    Get.snackbar(
      'Registrasi KostKu',
      'Halaman register akan diintegrasikan pada modul berikutnya.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: forest,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 14,
      duration: const Duration(seconds: 3),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void onClose() {
    emailController.dispose();

    passwordController.dispose();

    super.onClose();
  }
}
