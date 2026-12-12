import 'package:flutter/material.dart';
import 'package:get/get.dart';
class RegisterController extends GetxController {
  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final RxBool isPasswordHidden = true.obs;
  final RxBool isConfirmPasswordHidden = true.obs;
  final RxBool isLoading = false.obs;
  final RxBool acceptedTerms = false.obs;
  final RxBool showTermsError = false.obs;

  static const Color forest = Color(0xFF173D32);
  static const Color forestDark = Color(0xFF102E27);
  static const Color error = Color(0xFFD45D54);

  void togglePasswordVisibility() {
    isPasswordHidden.value = !isPasswordHidden.value;
  }

  void toggleConfirmPasswordVisibility() {
    isConfirmPasswordHidden.value = !isConfirmPasswordHidden.value;
  }

  void toggleTerms(bool? value) {
    acceptedTerms.value = value ?? false;
    if (acceptedTerms.value) {
      showTermsError.value = false;
    }
  }

  String? validateName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Nama lengkap wajib diisi';
    }

    if (name.length < 3) {
      return 'Nama minimal 3 karakter';
    }

    return null;
  }

  String? validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Email wajib diisi';
    }

    if (!GetUtils.isEmail(email)) {
      return 'Masukkan email yang valid';
    }

    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi';
    }

    if (value.length < 8) {
      return 'Password minimal 8 karakter';
    }

    return null;
  }

  String? validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Konfirmasi password wajib diisi';
    }

    if (value != passwordController.text) {
      return 'Konfirmasi password tidak sama';
    }

    return null;
  }

  Future<void> register() async {
    if (isLoading.value) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final isFormValid = formKey.currentState?.validate() ?? false;
    final hasAcceptedTerms = acceptedTerms.value;

    showTermsError.value = !hasAcceptedTerms;

    if (!isFormValid || !hasAcceptedTerms) {
      return;
    }

    nameController.text = nameController.text.trim();
    emailController.text = emailController.text.trim();

    isLoading.value = true;

    try {
      // Simulasi validasi UI. Penyimpanan akun belum aktif karena
      // integrasi REST API/backend belum menjadi bagian tahap ini.
      await Future.delayed(const Duration(milliseconds: 450));

      Get.snackbar(
        'Form tervalidasi',
        'Form pendaftaran siap dihubungkan ke layanan API KostKu.',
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
        'Silakan periksa kembali data dan coba lagi.',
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

  void goToLogin() {
  Get.back();
}

  @override
  void onClose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}
