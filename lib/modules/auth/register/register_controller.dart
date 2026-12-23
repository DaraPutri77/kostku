// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../register_role/register_role_view.dart';
import '../../../core/services/auth_api_service.dart';
import '../../../core/services/auth_repository.dart';
import '../../../core/services/auth_session_state.dart';
import '../../../core/services/supabase_account_repository.dart';

class RegisterController extends GetxController {
  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final Rx<RegistrationRole> selectedRole;
  final bool _fromLogin;

  RegisterController({RegistrationEntry? entry})
    : selectedRole = (entry?.role ?? RegistrationRole.tenant).obs,
      _fromLogin = entry?.fromLogin ?? false;

  final RxBool isPasswordHidden = true.obs;
  final RxBool isConfirmPasswordHidden = true.obs;
  final RxBool isLoading = false.obs;
  final RxBool acceptedTerms = false.obs;
  final RxBool showTermsError = false.obs;

  static const Color forest = AppColors.primary;
  static const Color forestDark = AppColors.primaryDark;
  static const Color error = AppColors.error;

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

    if (name.length > 100) return 'Nama maksimal 100 karakter';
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
    if (isLoading.value) return;

    FocusManager.instance.primaryFocus?.unfocus();

    final isFormValid = formKey.currentState?.validate() ?? false;

    showTermsError.value = !acceptedTerms.value;

    if (!isFormValid || !acceptedTerms.value) {
      return;
    }

    nameController.text = nameController.text.trim();
    emailController.text = emailController.text.trim();

    isLoading.value = true;

    try {
      final repository = Get.find<AuthRepository>();
      if (repository is SupabaseAccountRepository) {
        final confirmationNeeded = await repository.registerAccount(
          fullName: nameController.text,
          email: emailController.text,
          password: passwordController.text,
          role: selectedRole.value == RegistrationRole.owner
              ? AccountRole.owner
              : AccountRole.tenant,
        );
        Get.find<AuthSessionState>().markLoggedOut();
        goToLogin();
        Get.snackbar(
          'Pendaftaran diproses',
          confirmationNeeded
              ? 'Periksa email konfirmasi. Jika akun sudah ada, silakan masuk.'
              : 'Silakan masuk dengan email dan kata sandi akun Anda.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: forestDark,
          colorText: Colors.white,
          duration: const Duration(seconds: 6),
        );
        return;
      }
      await repository.register(
        email: emailController.text,
        password: passwordController.text,
      );

      Get.find<AuthSessionState>().markAuthenticated();

      Get.offAllNamed(AppRoutes.home);

      Get.snackbar(
        'Pendaftaran berhasil',
        'Autentikasi demo berhasil. Selamat datang di KostKu.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: forestDark,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 14,
        duration: const Duration(seconds: 3),
      );
    } on AuthApiException catch (e) {
      Get.snackbar(
        'Pendaftaran gagal',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: error,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 14,
      );
    } catch (_) {
      Get.snackbar(
        'Terjadi kesalahan',
        'Tidak dapat menghubungi server. Periksa koneksi internet.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: error,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 14,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void goToLogin() {
    if (_fromLogin) {
      Get.back();
    } else {
      Get.offAllNamed(AppRoutes.login);
    }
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
