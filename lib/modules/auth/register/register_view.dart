// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'register_controller.dart';

class RegisterView extends StatelessWidget {
  const RegisterView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<RegisterController>();

    return Scaffold(
      backgroundColor: _KostColors.ivory,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF3EEDF), Color(0xFFFFFCF6), Color(0xFFEEF3EA)],
          ),
        ),
        child: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const _PageBackgroundDecor(),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final isDesktop = width >= 1120;
                    final isPhone = width < 480;

                    final horizontalPadding = width < 380
                        ? 12.0
                        : width < 768
                        ? 18.0
                        : 28.0;

                    final maxWidth = isDesktop ? 1280.0 : 860.0;
                    final desktopHeight = (constraints.maxHeight - 48.0)
                        .clamp(680.0, 820.0)
                        .toDouble();

                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                            vertical: isPhone ? 12 : 24,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: maxWidth),
                              child: _RegisterShell(
                                controller: controller,
                                isDesktop: isDesktop,
                                isPhone: isPhone,
                                desktopHeight: desktopHeight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// REGISTER SHELL
// ============================================================

class _RegisterShell extends StatelessWidget {
  final RegisterController controller;
  final bool isDesktop;
  final bool isPhone;
  final double desktopHeight;

  const _RegisterShell({
    required this.controller,
    required this.isDesktop,
    required this.isPhone,
    required this.desktopHeight,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(isPhone ? 24 : 32);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _KostColors.white,
        borderRadius: radius,
        border: Border.all(color: const Color(0xFFE8E1D4)),
        boxShadow: [
          BoxShadow(
            color: _KostColors.forestDark.withValues(alpha: 0.10),
            blurRadius: 42,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: isDesktop
            ? SizedBox(
                height: desktopHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Expanded(
                      flex: 12,
                      child: _BrandPanel(desktop: true, phone: false),
                    ),
                    Expanded(
                      flex: 10,
                      child: _RegisterFormPanel(
                        controller: controller,
                        desktop: true,
                        phone: false,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BrandPanel(desktop: false, phone: isPhone),
                  _RegisterFormPanel(
                    controller: controller,
                    desktop: false,
                    phone: isPhone,
                  ),
                ],
              ),
      ),
    );
  }
}

// ============================================================
// REGISTER FORM PANEL
// ============================================================

class _RegisterFormPanel extends StatelessWidget {
  final RegisterController controller;
  final bool desktop;
  final bool phone;

  const _RegisterFormPanel({
    required this.controller,
    required this.desktop,
    required this.phone,
  });

  @override
  Widget build(BuildContext context) {
    final horizontal = desktop
        ? 42.0
        : phone
        ? 20.0
        : 34.0;

    final vertical = desktop
        ? 28.0
        : phone
        ? 24.0
        : 30.0;

    final formContent = AutofillGroup(
      child: Form(
        key: controller.formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _welcomeBadge(),
            const SizedBox(height: 13),
            Text(
              'Buat akun KostKu',
              style: TextStyle(
                color: _KostColors.ink,
                fontSize: phone ? 24 : 29,
                fontWeight: FontWeight.w800,
                height: 1.18,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Daftar sekarang dan mulai temukan hunian '
              'yang sesuai dengan kebutuhanmu.',
              style: TextStyle(
                color: _KostColors.muted,
                fontSize: phone ? 12 : 13,
                height: 1.55,
              ),
            ),
            SizedBox(height: desktop ? 17 : 16),

            _fieldLabel('Nama Lengkap'),
            const SizedBox(height: 7),
            TextFormField(
              controller: controller.nameController,
              validator: controller.validateName,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              style: const TextStyle(color: _KostColors.ink, fontSize: 14),
              decoration: _inputDecoration(
                hint: 'Masukkan nama lengkap',
                icon: Icons.person_outline_rounded,
              ),
            ),

            const SizedBox(height: 11),
            _fieldLabel('Alamat Email'),
            const SizedBox(height: 7),
            TextFormField(
              controller: controller.emailController,
              validator: controller.validateEmail,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              style: const TextStyle(color: _KostColors.ink, fontSize: 14),
              decoration: _inputDecoration(
                hint: 'nama@email.com',
                icon: Icons.mail_outline_rounded,
              ),
            ),

            const SizedBox(height: 11),
            _fieldLabel('Password'),
            const SizedBox(height: 7),
            Obx(() {
              final hidden = controller.isPasswordHidden.value;

              return TextFormField(
                controller: controller.passwordController,
                validator: controller.validatePassword,
                obscureText: hidden,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                style: const TextStyle(color: _KostColors.ink, fontSize: 14),
                decoration: _inputDecoration(
                  hint: 'Minimal 8 karakter',
                  icon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    tooltip: hidden
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    onPressed: controller.togglePasswordVisibility,
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: _KostColors.muted,
                      size: 20,
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 11),
            _fieldLabel('Konfirmasi Password'),
            const SizedBox(height: 7),
            Obx(() {
              final hidden = controller.isConfirmPasswordHidden.value;

              return TextFormField(
                controller: controller.confirmPasswordController,
                validator: controller.validateConfirmPassword,
                obscureText: hidden,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onFieldSubmitted: (_) => controller.register(),
                style: const TextStyle(color: _KostColors.ink, fontSize: 14),
                decoration: _inputDecoration(
                  hint: 'Ulangi password',
                  icon: Icons.lock_reset_rounded,
                  suffixIcon: IconButton(
                    tooltip: hidden
                        ? 'Tampilkan konfirmasi password'
                        : 'Sembunyikan konfirmasi password',
                    onPressed: controller.toggleConfirmPasswordVisibility,
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: _KostColors.muted,
                      size: 20,
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 10),
            _termsAndConditions(),
            const SizedBox(height: 14),
            _registerButton(),
            const SizedBox(height: 14),
            _existingUserDivider(),
            const SizedBox(height: 9),
            _loginFooter(),
          ],
        ),
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFDF9), Color(0xFFFFFCF7)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _FormLeafPainter()),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final content = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: formContent,
              );

              if (desktop && constraints.maxHeight.isFinite) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontal,
                        vertical: vertical,
                      ),
                      child: Center(child: content),
                    ),
                  ),
                );
              }

              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontal,
                  vertical: vertical,
                ),
                child: Align(alignment: Alignment.topCenter, child: content),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _welcomeBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _KostColors.sage,
        borderRadius: BorderRadius.circular(30),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.home_work_outlined,
            color: _KostColors.terracotta,
            size: 14,
          ),
          SizedBox(width: 8),
          Text(
            'CREATE YOUR ACCOUNT',
            style: TextStyle(
              color: _KostColors.forest,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: _KostColors.ink,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFADB3AA), fontSize: 13),
      prefixIcon: Icon(icon, color: _KostColors.forestLight, size: 19),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _KostColors.input,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _KostColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _KostColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: _KostColors.forestLight,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _KostColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _KostColors.error, width: 1.5),
      ),
    );
  }

  Widget _termsAndConditions() {
    return Obx(() {
      final hasError = controller.showTermsError.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: controller.acceptedTerms.value,
                onChanged: controller.toggleTerms,
                activeColor: _KostColors.forest,
                checkColor: Colors.white,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        color: _KostColors.muted,
                        fontSize: 11,
                        height: 1.45,
                      ),
                      children: const [
                        TextSpan(text: 'Saya menyetujui '),
                        TextSpan(
                          text: 'Syarat dan Ketentuan',
                          style: TextStyle(
                            color: _KostColors.forest,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: ' serta '),
                        TextSpan(
                          text: 'Kebijakan Privasi',
                          style: TextStyle(
                            color: _KostColors.forest,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: ' KostKu.'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (hasError)
            const Padding(
              padding: EdgeInsets.only(left: 34, top: 2),
              child: Text(
                'Persetujuan wajib dicentang.',
                style: TextStyle(color: _KostColors.error, fontSize: 11),
              ),
            ),
        ],
      );
    });
  }

  Widget _registerButton() {
    return Obx(() {
      final loading = controller.isLoading.value;
      final radius = BorderRadius.circular(15);

      return SizedBox(
        width: double.infinity,
        height: 54,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF173D32),
                  Color(0xFF315F49),
                  Color(0xFF5E8B6B),
                ],
              ),
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: _KostColors.forest.withValues(alpha: 0.17),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: loading ? null : controller.register,
              child: Center(
                child: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Daftar Sekarang',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 10),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _existingUserDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: _KostColors.border, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'SUDAH PUNYA AKUN?',
            style: TextStyle(
              color: _KostColors.muted.withValues(alpha: 0.9),
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
        ),
        const Expanded(child: Divider(color: _KostColors.border, thickness: 1)),
      ],
    );
  }

  Widget _loginFooter() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 2,
        children: [
          const Text(
            'Sudah punya akun?',
            style: TextStyle(color: _KostColors.muted, fontSize: 12),
          ),
          TextButton(
            onPressed: controller.goToLogin,
            style: TextButton.styleFrom(
              foregroundColor: _KostColors.forest,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Masuk sekarang',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SHARED KOSTKU COLORS AND PAGE BACKGROUND
// Copied from the approved Login design to keep visual parity.
// ============================================================

class _KostColors {
  static const ivory = Color(0xFFF5F0E5);
  static const white = Color(0xFFFFFDF9);

  static const forest = Color(0xFF173D32);
  static const forestDark = Color(0xFF102E27);
  static const forestLight = Color(0xFF4D7A63);

  static const sage = Color(0xFFE8EFE6);

  static const terracotta = Color(0xFFD79B74);

  static const ink = Color(0xFF24332D);
  static const muted = Color(0xFF77837A);

  static const border = Color(0xFFE8E3D9);
  static const input = Color(0xFFFCFAF5);

  static const error = Color(0xFFD45D54);
}

// ============================================================
// PAGE BACKGROUND DECOR
// ============================================================

class _PageBackgroundDecor extends StatelessWidget {
  const _PageBackgroundDecor();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -70,
            left: -70,
            child: _blurBlob(
              220,
              const Color(0xFFE7D7BF).withValues(alpha: 0.25),
            ),
          ),
          Positioned(
            top: 60,
            right: -40,
            child: _blurBlob(
              180,
              const Color(0xFFDCE8DA).withValues(alpha: 0.22),
            ),
          ),
          Positioned(
            bottom: -90,
            right: 120,
            child: _blurBlob(
              240,
              const Color(0xFFEADDC8).withValues(alpha: 0.22),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blurBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

// ============================================================
// MAIN SHELL
// ============================================================

// ============================================================
// SHARED BRAND PANEL AND HOUSE ILLUSTRATION
// Kept visually identical to the approved Login panel.
// ============================================================

class _BrandPanel extends StatelessWidget {
  final bool desktop;
  final bool phone;

  const _BrandPanel({required this.desktop, required this.phone});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF13382F), Color(0xFF245240), Color(0xFF5A846B)],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: const _HeroPatternPainter()),
          ),
          Positioned(
            top: -110,
            right: -90,
            child: _circle(250, Colors.white.withValues(alpha: 0.07)),
          ),
          Positioned(
            bottom: -120,
            left: -100,
            child: _circle(260, _KostColors.terracotta.withValues(alpha: 0.10)),
          ),
          if (desktop)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(34, 30, 34, 28),
                child: _desktopContent(),
              ),
            )
          else
            Padding(
              padding: EdgeInsets.fromLTRB(
                phone ? 18 : 26,
                phone ? 18 : 26,
                phone ? 18 : 26,
                phone ? 20 : 24,
              ),
              child: _compactContent(),
            ),
        ],
      ),
    );
  }

  Widget _circle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }

  Widget _logo() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFFE8C3A4),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.home_work_rounded,
            color: _KostColors.forestDark,
            size: 26,
          ),
        ),
        const SizedBox(width: 12),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'KostKu',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            Text(
              'YOUR NEXT HOME',
              style: TextStyle(
                color: Color(0xFFD8E4D9),
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _badge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            color: _KostColors.terracotta,
            size: 14,
          ),
          SizedBox(width: 8),
          Text(
            'RUANG NYAMAN, CERITA BARU',
            style: TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _logo(),
        const SizedBox(height: 26),
        _badge(),
        const SizedBox(height: 18),
        const Text(
          'Bukan sekadar kost.\nIni tempat pulangmu.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Temukan hunian yang sesuai dengan gaya hidupmu. '
          'Jelajahi pilihan kost, bandingkan fasilitas, dan pilih '
          'tempat terbaik untuk memulai cerita baru.',
          style: TextStyle(
            color: Color(0xFFE0E8E0),
            fontSize: 12.5,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 18),
        const Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: _HouseIllustration(height: null),
          ),
        ),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FeatureChip(
              icon: Icons.verified_outlined,
              label: 'Pilihan beragam',
            ),
            _FeatureChip(
              icon: Icons.location_on_outlined,
              label: 'Lokasi strategis',
            ),
            _FeatureChip(
              icon: Icons.favorite_border_rounded,
              label: 'Hunian nyaman',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(
              Icons.shield_outlined,
              color: Color(0xFFE8C3A4),
              size: 18,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Temukan tempat yang tepat untukmu.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _compactContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _logo(),
        SizedBox(height: phone ? 18 : 22),
        _badge(),
        const SizedBox(height: 16),
        Text(
          'Bukan sekadar kost.\nIni tempat pulangmu.',
          style: TextStyle(
            color: Colors.white,
            fontSize: phone ? 25 : 28,
            fontWeight: FontWeight.w800,
            height: 1.17,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Temukan hunian nyaman yang sesuai kebutuhan dan anggaranmu.',
          style: TextStyle(
            color: const Color(0xFFE1E9E1),
            fontSize: phone ? 12 : 13,
            height: 1.55,
          ),
        ),
        SizedBox(height: phone ? 16 : 20),
        _HouseIllustration(height: phone ? 130 : 170),
        if (!phone) ...[
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FeatureChip(
                icon: Icons.verified_outlined,
                label: 'Pilihan beragam',
              ),
              _FeatureChip(
                icon: Icons.location_on_outlined,
                label: 'Lokasi strategis',
              ),
              _FeatureChip(
                icon: Icons.favorite_border_rounded,
                label: 'Hunian nyaman',
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ============================================================
// FEATURE CHIP
// ============================================================

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFE8C3A4), size: 14),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HOUSE ILLUSTRATION
// ============================================================

class _HouseIllustration extends StatelessWidget {
  final double? height;

  const _HouseIllustration({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0E7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.65),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: CustomPaint(
          painter: const _HouseScenePainter(),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

// ============================================================
// HOUSE SCENE PAINTER
// ============================================================

class _HouseScenePainter extends CustomPainter {
  const _HouseScenePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE8F0E7),
    );

    canvas.drawCircle(
      Offset(w * 0.83, h * 0.24),
      h * 0.22,
      Paint()..color = const Color(0xFFF1D6B7),
    );

    final hill = Path()
      ..moveTo(0, h * 0.73)
      ..quadraticBezierTo(w * 0.25, h * 0.58, w * 0.48, h * 0.75)
      ..quadraticBezierTo(w * 0.76, h * 0.90, w, h * 0.69)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(hill, Paint()..color = const Color(0xFFD4E3D1));

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.86),
        width: w * 0.58,
        height: h * 0.10,
      ),
      Paint()..color = const Color(0xFFB8C9B5),
    );

    final house = Rect.fromLTRB(w * 0.29, h * 0.40, w * 0.71, h * 0.86);

    canvas.drawRRect(
      RRect.fromRectAndRadius(house, const Radius.circular(5)),
      Paint()..color = const Color(0xFFFFFDF7),
    );

    final roof = Path()
      ..moveTo(w * 0.21, h * 0.48)
      ..lineTo(w * 0.50, h * 0.19)
      ..lineTo(w * 0.79, h * 0.48)
      ..lineTo(w * 0.74, h * 0.53)
      ..lineTo(w * 0.50, h * 0.31)
      ..lineTo(w * 0.26, h * 0.53)
      ..close();

    canvas.drawPath(roof, Paint()..color = const Color(0xFF254D3F));

    _drawWindow(canvas, Rect.fromLTRB(w * 0.35, h * 0.53, w * 0.46, h * 0.66));
    _drawWindow(canvas, Rect.fromLTRB(w * 0.54, h * 0.53, w * 0.65, h * 0.66));

    final door = Rect.fromLTRB(w * 0.465, h * 0.68, w * 0.535, h * 0.86);
    canvas.drawRRect(
      RRect.fromRectAndRadius(door, const Radius.circular(5)),
      Paint()..color = const Color(0xFFC58A68),
    );

    canvas.drawCircle(
      Offset(w * 0.521, h * 0.77),
      h * 0.012,
      Paint()..color = const Color(0xFFFFE6C7),
    );

    _drawTree(canvas, w * 0.20, h * 0.83, h * 0.34);
    _drawTree(canvas, w * 0.81, h * 0.84, h * 0.29);

    canvas.drawCircle(
      Offset(w * 0.12, h * 0.83),
      h * 0.045,
      Paint()..color = const Color(0xFFDCA47D),
    );

    canvas.drawCircle(
      Offset(w * 0.90, h * 0.73),
      h * 0.035,
      Paint()..color = const Color(0xFFDCA47D),
    );
  }

  void _drawWindow(Canvas canvas, Rect rect) {
    final windowPaint = Paint()..color = const Color(0xFFAFCDB8);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      windowPaint,
    );

    final linePaint = Paint()
      ..color = const Color(0xFF557D65)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      linePaint,
    );

    canvas.drawLine(
      Offset(rect.center.dx, rect.top),
      Offset(rect.center.dx, rect.bottom),
      linePaint,
    );

    canvas.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      linePaint,
    );
  }

  void _drawTree(Canvas canvas, double x, double bottom, double treeHeight) {
    final trunkPaint = Paint()
      ..color = const Color(0xFF65836A)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(x, bottom),
      Offset(x, bottom - treeHeight * 0.72),
      trunkPaint,
    );

    final leafPaint = Paint()..color = const Color(0xFF8DAD8E);
    final leafPaintLight = Paint()..color = const Color(0xFFA8C4A3);

    canvas.drawCircle(
      Offset(x - treeHeight * 0.20, bottom - treeHeight * 0.68),
      treeHeight * 0.20,
      leafPaint,
    );

    canvas.drawCircle(
      Offset(x + treeHeight * 0.18, bottom - treeHeight * 0.76),
      treeHeight * 0.19,
      leafPaintLight,
    );

    canvas.drawCircle(
      Offset(x, bottom - treeHeight * 0.92),
      treeHeight * 0.18,
      leafPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HouseScenePainter oldDelegate) => false;
}

// ============================================================
// HERO BACKGROUND PATTERN
// ============================================================

class _HeroPatternPainter extends CustomPainter {
  const _HeroPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.98, size.height * 0.10),
        radius: 135,
      ),
      0.5,
      4.7,
      false,
      linePaint,
    );

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.03, size.height * 0.98),
        radius: 110,
      ),
      4.0,
      4.7,
      false,
      linePaint,
    );

    final dotPaint = Paint()..color = const Color(0x55FFFDF8);

    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 5; col++) {
        canvas.drawCircle(
          Offset(size.width - 38 - col * 12, 92 + row * 12),
          1.2,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeroPatternPainter oldDelegate) => false;
}

// ============================================================
// LOGIN FORM PANEL
// ============================================================

// ============================================================
// BOTANICAL FORM DECORATION
// ============================================================

class _FormLeafPainter extends CustomPainter {
  const _FormLeafPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stemPaint = Paint()
      ..color = _KostColors.forestLight.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final upperStem = Path()
      ..moveTo(size.width * 1.02, size.height * 0.02)
      ..cubicTo(
        size.width * 0.94,
        size.height * 0.10,
        size.width * 0.91,
        size.height * 0.19,
        size.width * 0.82,
        size.height * 0.25,
      );
    canvas.drawPath(upperStem, stemPaint);

    _drawLeaf(
      canvas,
      Offset(size.width * 0.91, size.height * 0.13),
      52,
      -0.72,
      const Color(0xFF9CB79A).withValues(alpha: 0.17),
    );
    _drawLeaf(
      canvas,
      Offset(size.width * 0.88, size.height * 0.20),
      44,
      0.60,
      const Color(0xFFB8C9A9).withValues(alpha: 0.16),
    );
    _drawLeaf(
      canvas,
      Offset(size.width * 0.96, size.height * 0.07),
      38,
      0.45,
      const Color(0xFFD7B18E).withValues(alpha: 0.14),
    );

    final lowerStem = Path()
      ..moveTo(size.width * 1.03, size.height * 1.02)
      ..cubicTo(
        size.width * 0.92,
        size.height * 0.92,
        size.width * 0.91,
        size.height * 0.82,
        size.width * 0.78,
        size.height * 0.76,
      );
    canvas.drawPath(lowerStem, stemPaint);

    _drawLeaf(
      canvas,
      Offset(size.width * 0.91, size.height * 0.89),
      58,
      -0.58,
      const Color(0xFF9CB79A).withValues(alpha: 0.13),
    );
    _drawLeaf(
      canvas,
      Offset(size.width * 0.86, size.height * 0.82),
      46,
      0.62,
      const Color(0xFFB8C9A9).withValues(alpha: 0.13),
    );
  }

  void _drawLeaf(
    Canvas canvas,
    Offset origin,
    double length,
    double angle,
    Color color,
  ) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);

    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(length * 0.48, -length * 0.58, length, 0)
      ..quadraticBezierTo(length * 0.50, length * 0.48, 0, 0)
      ..close();

    canvas.drawPath(leaf, Paint()..color = color);
    canvas.drawPath(
      leaf,
      Paint()
        ..color = _KostColors.forestLight.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    canvas.drawLine(
      Offset.zero,
      Offset(length * 0.82, 0),
      Paint()
        ..color = _KostColors.forestLight.withValues(alpha: 0.13)
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FormLeafPainter oldDelegate) => false;
}
