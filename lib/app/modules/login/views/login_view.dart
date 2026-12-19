import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/invite_code_field.dart';
import '../../../core/widgets/logo_mark.dart';
import '../../../data/models/referral.dart';
import '../controllers/login_controller.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(child: _content()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(flex: 2),
        const _FloatingIcons(),
        const SizedBox(height: 28),
        Text(
          'login.title'.tr,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.3),
        const SizedBox(height: 10),
        Text(
          'login.subtitle'.tr,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ).animate().fadeIn(delay: 350.ms).slideY(begin: 0.3),
        const Spacer(flex: 3),
        const SizedBox(height: 16),
        Obx(
          () => _InviteSection(
            code: controller.inviteCode.value,
            onAdd: _openCodeSheet,
            onRemove: controller.clearInviteCode,
          ),
        ).animate().fadeIn(delay: 450.ms),
        const SizedBox(height: 12),
        Obx(
          () => ElevatedButton.icon(
            onPressed: controller.isLoading.value
                ? null
                : controller.signInWithGoogle,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: Color(0xFFDADCE0)),
            ),
            icon: controller.isLoading.value
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    'G',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4285F4),
                    ),
                  ),
            label: Text(
              controller.isLoading.value
                  ? 'login.signing_in'.tr
                  : 'login.google'.tr,
            ),
          ),
        ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.5),
        if (kDebugMode && AppConfig.isDemo) ...[
          const SizedBox(height: 8),
          Obx(
            () => TextButton(
              onPressed: controller.isLoading.value
                  ? null
                  : controller.continueAsGuest,
              child: Text('login.guest'.tr),
            ),
          ).animate().fadeIn(delay: 650.ms),
        ],
        const SizedBox(height: 8),
        Text(
          'login.terms'.tr,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        if (controller.showAppDownload) ...[
          const SizedBox(height: 16),
          Obx(
            () => _GetTheApp(
              hasCode: controller.inviteCode.value != null,
              onDownload: controller.downloadApp,
              onOpenInApp: controller.openInApp,
            ),
          ).animate().fadeIn(delay: 750.ms),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  void _openCodeSheet() => Get.bottomSheet<void>(
    _CodeSheet(onApply: controller.setInviteCode),
    isScrollControlled: true,
  );
}

/// "Invited with code X", or a link to add one.
class _InviteSection extends StatelessWidget {
  const _InviteSection({
    required this.code,
    required this.onAdd,
    required this.onRemove,
  });

  final String? code;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final code = this.code;
    if (code == null) {
      return Center(
        child: TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.card_giftcard_rounded, size: 18),
          label: Text('refer.have_code'.tr),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent),
      ),
      child: Row(
        children: [
          const Icon(Icons.card_giftcard_rounded, color: AppColors.accentDark)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.04, end: 0.04, duration: 600.ms),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'login.invited'.trParams({'code': code}),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'login.invited_body'.trParams({
                    'bonus': formatRupees(Referrals.welcomeBonusPaise),
                  }),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'refer.remove'.tr,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _CodeSheet extends StatelessWidget {
  const _CodeSheet({required this.onApply});

  final Future<String?> Function(String) onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'refer.have_code'.tr,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'login.code_sheet_body'.trParams({
              'bonus': formatRupees(Referrals.welcomeBonusPaise),
            }),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          InviteCodeField(
            onApply: (text) async {
              final error = await onApply(text);
              if (error == null && context.mounted) {
                Navigator.of(context).pop();
              }
              return error;
            },
          ),
        ],
      ),
    );
  }
}

/// Website only: get the Android app, carrying the invite code along.
class _GetTheApp extends StatelessWidget {
  const _GetTheApp({
    required this.hasCode,
    required this.onDownload,
    required this.onOpenInApp,
  });

  final bool hasCode;
  final VoidCallback onDownload;
  final VoidCallback onOpenInApp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.android_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'login.get_app'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasCode ? 'login.get_app_code'.tr : 'login.get_app_body'.tr,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text('login.download'.tr),
                ),
              ),
              if (hasCode) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: onOpenInApp,
                    child: Text('login.open_app'.tr),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The app icon with game, trophy and coin bubbles floating around it.
class _FloatingIcons extends StatelessWidget {
  const _FloatingIcons();

  @override
  Widget build(BuildContext context) {
    Widget bubble(IconData icon, Color color, double size, int delayMs) {
      return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: size * 0.55),
          )
          .animate(delay: delayMs.ms)
          .scale(duration: 500.ms, curve: Curves.elasticOut)
          .then()
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .moveY(begin: 0, end: -6, duration: 1500.ms, curve: Curves.easeInOut);
    }

    return SizedBox(
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const LogoMark(size: 78),
          ).animate().scale(
            begin: const Offset(0.5, 0.5),
            duration: 700.ms,
            curve: Curves.elasticOut,
          ),
          Positioned(
            left: 40,
            top: 8,
            child: bubble(
              Icons.emoji_events_rounded,
              AppColors.accent,
              48,
              250,
            ),
          ),
          Positioned(
            right: 44,
            top: 22,
            child: bubble(
              Icons.diamond_rounded,
              const Color(0xFF4D9DE0),
              40,
              400,
            ),
          ),
          Positioned(
            right: 60,
            bottom: 4,
            child: bubble(
              Icons.currency_rupee_rounded,
              AppColors.primary,
              44,
              550,
            ),
          ),
          Positioned(
            left: 64,
            bottom: 10,
            child: bubble(
              Icons.local_fire_department_rounded,
              AppColors.streak,
              36,
              700,
            ),
          ),
        ],
      ),
    );
  }
}
