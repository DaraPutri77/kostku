import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';

enum RegistrationRole {
  tenant(
    'Pencari Kost',
    'Cari hunian, simpan favorit, dan ajukan booking.',
    Icons.search_rounded,
  ),
  owner(
    'Pemilik Kost',
    'Kelola properti, kamar, dan permintaan booking.',
    Icons.home_work_outlined,
  );

  const RegistrationRole(this.label, this.description, this.icon);
  final String label;
  final String description;
  final IconData icon;
}

// Carries a form preference and the source of navigation, not an access grant.
class RegistrationEntry {
  final RegistrationRole role;
  final bool fromLogin;
  const RegistrationEntry(this.role, {this.fromLogin = false});
}

// This is an onboarding preference, NOT an authorization role.
class RegisterRoleView extends StatefulWidget {
  const RegisterRoleView({super.key});

  @override
  State<RegisterRoleView> createState() => _RegisterRoleViewState();
}

class _RegisterRoleViewState extends State<RegisterRoleView> {
  RegistrationRole? selected;

  @override
  void initState() {
    super.initState();
    final argument = Get.arguments;
    if (argument is RegistrationRole) selected = argument;
  }

  void _continue() {
    final role = selected;
    if (role == null) return;
    if (Navigator.canPop(context)) {
      Get.back<dynamic>(result: role);
    } else {
      Get.offNamed(AppRoutes.register, arguments: role);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Pilih peran')),
      body: KostKuFormPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Bagaimana Anda menggunakan KostKu?',
              style: text.headlineLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Pilih tujuan Anda untuk memulai.',
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            for (final role in RegistrationRole.values) ...[
              Semantics(
                selected: selected == role,
                button: true,
                child: Material(
                  color: selected == role
                      ? AppColors.primaryContainer
                      : AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selected == role
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => selected = role),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: role == RegistrationRole.owner
                                  ? AppColors.accentContainer
                                  : AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(role.icon, color: AppColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(role.label, style: text.titleMedium),
                                const SizedBox(height: 4),
                                Text(
                                  role.description,
                                  style: text.bodyMedium?.copyWith(
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            selected == role
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: selected == role
                                ? AppColors.primary
                                : AppColors.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            const KostKuNotice(
              message: 'Pilihan peran masih berupa preferensi pada versi demo. Hak akses akan ditetapkan oleh backend KostKu.',
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              text: 'Lanjutkan',
              onPressed: selected == null ? null : _continue,
            ),
          ],
        ),
      ),
    );
  }
}
