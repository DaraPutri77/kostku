import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../widgets/custom_text_field.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';
import 'register_controller.dart';
import '../register_role/register_role_view.dart';

class RegisterView extends GetView<RegisterController> {
  const RegisterView({super.key});

  Future<void> _changeRole() async {
    final current = controller;
    final role = await Get.toNamed<dynamic>(
      AppRoutes.registerRole,
      arguments: current.selectedRole.value,
    );
    if (role is RegistrationRole && !current.isClosed) {
      current.selectedRole.value = role;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Buat akun baru')),
      body: KostKuFormPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Buat akun KostKu',
              style: text.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Isi data untuk membuat akun KostKu.',
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            Obx(() {
              final role = controller.selectedRole.value;
              return KostKuCard(
                color: AppColors.primaryContainer,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(role.icon, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Peran pilihan', style: text.bodySmall),
                          Text(role.label, style: text.titleMedium),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: controller.isLoading.value
                          ? null
                          : _changeRole,
                      child: const Text('Ubah'),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            KostKuCard(
              child: Form(
                key: controller.formKey,
                child: AutofillGroup(
                  child: Obx(() {
                    final loading = controller.isLoading.value;
                    final hidden = controller.isPasswordHidden.value;
                    final confirmHidden =
                        controller.isConfirmPasswordHidden.value;
                    final accepted = controller.acceptedTerms.value;
                    final termsError = controller.showTermsError.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CustomTextField(
                          controller: controller.nameController,
                          label: 'Nama lengkap *',
                          hint: 'Masukkan nama lengkap',
                          prefixIcon: Icons.person_outline,
                          enabled: !loading,
                          autofillHints: const [AutofillHints.name],
                          validator: controller.validateName,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: controller.emailController,
                          label: 'Email *',
                          hint: 'nama@email.com',
                          prefixIcon: Icons.mail_outline,
                          keyboardType: TextInputType.emailAddress,
                          enabled: !loading,
                          autofillHints: const [AutofillHints.email],
                          validator: controller.validateEmail,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: controller.passwordController,
                          label: 'Kata sandi *',
                          hint: 'Minimal 8 karakter',
                          prefixIcon: Icons.lock_outline,
                          obscureText: hidden,
                          enabled: !loading,
                          validator: controller.validatePassword,
                          autofillHints: const [AutofillHints.newPassword],
                          suffixIcon: IconButton(
                            tooltip: hidden
                                ? 'Tampilkan password'
                                : 'Sembunyikan password',
                            onPressed: loading
                                ? null
                                : controller.togglePasswordVisibility,
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: controller.confirmPasswordController,
                          label: 'Konfirmasi kata sandi *',
                          hint: 'Ulangi kata sandi',
                          prefixIcon: Icons.lock_outline,
                          obscureText: confirmHidden,
                          enabled: !loading,
                          validator: controller.validateConfirmPassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => controller.register(),
                          suffixIcon: IconButton(
                            tooltip: confirmHidden
                                ? 'Tampilkan konfirmasi password'
                                : 'Sembunyikan konfirmasi password',
                            onPressed: loading
                                ? null
                                : controller.toggleConfirmPasswordVisibility,
                            icon: Icon(
                              confirmHidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: accepted,
                          onChanged: loading ? null : controller.toggleTerms,
                          title: const Text(
                            'Saya memahami bahwa nama, email, dan peran digunakan untuk membuat akun KostKu.',
                          ),
                        ),
                        if (termsError)
                          const Text(
                            'Persetujuan wajib dicentang.',
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        const SizedBox(height: 8),
                        PrimaryButton(
                          text: 'Daftar Sekarang',
                          onPressed: controller.register,
                          isLoading: loading,
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const KostKuNotice(
              message: 'Daftar sebagai penyewa atau pemilik. Admin ditetapkan oleh pengelola sistem. Gunakan kata sandi baru khusus KostKu.',
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Sudah punya akun?'),
                Obx(
                  () => TextButton(
                    onPressed: controller.isLoading.value
                        ? null
                        : controller.goToLogin,
                    child: const Text('Masuk sekarang'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
