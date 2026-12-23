import '../../../app/routes/app_routes.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../widgets/custom_text_field.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';
import 'login_controller.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: KostKuFormPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const KostKuBrand(),
            const SizedBox(height: 40),
            Text(
              'Masuk ke akun Anda',
              style: text.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Masuk untuk melanjutkan aktivitas Anda di KostKu.',
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            KostKuCard(
              child: Form(
                key: controller.formKey,
                child: AutofillGroup(
                  child: Obx(() {
                    final hidden = controller.isPasswordHidden.value;
                    final loading = controller.isLoading.value;
                    final remember = controller.rememberMe.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CustomTextField(
                          label: 'Email',
                          hint: 'nama@email.com',
                          controller: controller.emailController,
                          prefixIcon: Icons.mail_outline,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          enabled: !loading,
                          validator: controller.validateEmail,
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          label: 'Kata sandi',
                          hint: 'Masukkan kata sandi',
                          controller: controller.passwordController,
                          prefixIcon: Icons.lock_outline,
                          obscureText: hidden,
                          enabled: !loading,
                          validator: controller.validatePassword,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => controller.login(),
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
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: loading
                                ? null
                                : controller.showForgotPasswordMessage,
                            child: const Text('Lupa password?'),
                          ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Ingat saya'),
                          subtitle: const Text('Simpan sesi di perangkat ini'),
                          value: remember,
                          onChanged: loading
                              ? null
                              : controller.toggleRememberMe,
                        ),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          text: 'Masuk',
                          onPressed: controller.login,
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
              message:
                  'Masuk menggunakan akun KostKu. Dashboard mengikuti peran yang tersimpan di server.',
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Get.toNamed<dynamic>(AppRoutes.localWorkspace),
              icon: const Icon(Icons.storage_outlined),
              label: const Text('Gunakan KostKu secara lokal'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tidak memerlukan akun. Data hanya berada pada perangkat ini.',
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Belum punya akun KostKu?'),
                Obx(
                  () => TextButton(
                    onPressed: controller.isLoading.value
                        ? null
                        : controller.showRegisterMessage,
                    child: const Text('Daftar sekarang'),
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
