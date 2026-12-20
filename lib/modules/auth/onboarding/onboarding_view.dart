import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';
import '../register_role/register_role_view.dart';

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final PageController _pages = PageController();
  int _index = 0;

  static const _titles = [
    'Temukan kost nyaman',
    'Booking lebih mudah',
    'Kelola kost dalam satu tempat',
  ];
  static const _descriptions = [
    'Jelajahi hunian yang sesuai dengan kebutuhan, fasilitas, dan anggaran Anda.',
    'Ajukan pesanan kamar dan pantau statusnya langsung dari KostKu.',
    'Untuk pemilik kost, atur informasi properti dan permintaan penyewa dengan praktis.',
  ];

  void _login() => Get.offNamed(AppRoutes.login);

  Future<void> _register() async {
    final role = await Get.toNamed<dynamic>(AppRoutes.registerRole);
    if (role is RegistrationRole && mounted) {
      Get.toNamed(AppRoutes.register, arguments: role);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _visual(int index) {
    if (index == 0) {
      return Image.asset(
        'assets/images/kost_onboarding.png',
        fit: BoxFit.cover,
        semanticLabel: 'Ilustrasi kamar kost yang nyaman',
        errorBuilder: (_, _, _) => const Center(
          child: Icon(Icons.bed_outlined, color: AppColors.primary, size: 90),
        ),
      );
    }
    final booking = index == 1;
    return ColoredBox(
      color: booking ? AppColors.primaryContainer : AppColors.accentContainer,
      child: Center(
        child: Container(
          width: 144,
          height: 144,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(
            booking ? Icons.calendar_month_rounded : Icons.apartment_rounded,
            color: AppColors.primary,
            size: 80,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: KostKuFormPage(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: KostKuBrand()),
                TextButton(onPressed: _login, child: const Text('Lewati')),
              ],
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _titles.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) => _visual(index),
                ),
              ),
            ),
            const SizedBox(height: 20),
            KostKuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titles[_index],
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _descriptions[_index],
                    style: text.bodyMedium?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < _titles.length; i++)
                        Semantics(
                          label: 'Slide ${i + 1}',
                          selected: _index == i,
                          child: InkWell(
                            onTap: () => _pages.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOut,
                            ),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 120),
                                  width: _index == i ? 24 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _index == i
                                        ? AppColors.primary
                                        : AppColors.outline,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (_index < _titles.length - 1)
                        IconButton(
                          tooltip: 'Slide berikutnya',
                          onPressed: () => _pages.nextPage(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(text: 'Masuk', onPressed: _login),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _register,
              child: const Text('Daftar akun'),
            ),
          ],
        ),
      ),
    );
  }
}
