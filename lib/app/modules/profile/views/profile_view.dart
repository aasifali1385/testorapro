import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/animated_money.dart';
import '../../../core/widgets/plan_status_card.dart';
import '../../../data/services/settings_service.dart';
import '../controllers/profile_controller.dart';

class ProfileView extends GetView<ProfileController> {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final photo = controller.photoUrl;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'profile.title'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                backgroundImage: photo != null ? NetworkImage(photo) : null,
                child: photo == null
                    ? const Icon(
                        Icons.person,
                        size: 44,
                        color: AppColors.primary,
                      )
                    : null,
              ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
              const SizedBox(height: 12),
              Text(
                controller.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (controller.email != null)
                Text(
                  controller.email!,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              if (controller.accountId != null)
                TextButton.icon(
                  onPressed: controller.copyAccountId,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: Text(
                    'profile.account_id'.trParams({
                      'id': controller.accountId!,
                    }),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (controller.isGuest)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Chip(label: Text('profile.guest_mode'.tr)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Obx(
            () => PlanStatusCard(
              plan: controller.activePlan,
              membership: controller.membership,
              earnedPaise: controller.periodEarnedPaise,
              limitPaise: controller.periodLimitPaise,
              offer: controller.offerPlan,
              onTap: controller.openPlans,
            ),
          ),
          const SizedBox(height: 12),
          Obx(
            () => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.55,
              children:
                  [
                        _Stat(
                          icon: Icons.savings_rounded,
                          color: AppColors.primary,
                          label: 'profile.total_earned'.tr,
                          value: AnimatedMoney(
                            paise: controller.totalEarnedPaise,
                            alwaysShowPaise: false,
                            style: _Stat.valueStyle,
                          ),
                        ),
                        _Stat(
                          icon: Icons.emoji_events_rounded,
                          color: AppColors.accentDark,
                          label: 'profile.goals_completed'.tr,
                          value: Text(
                            '${controller.goalsCompleted}',
                            style: _Stat.valueStyle,
                          ),
                        ),
                        _Stat(
                          icon: Icons.sports_esports_rounded,
                          color: const Color(0xFF4D9DE0),
                          label: 'profile.games_played'.tr,
                          value: Text(
                            '${controller.gamesPlayed}',
                            style: _Stat.valueStyle,
                          ),
                        ),
                        _Stat(
                          icon: Icons.local_fire_department_rounded,
                          color: AppColors.streak,
                          label: 'profile.streak'.tr,
                          value: Text(
                            'profile.days_one'.trPluralParams(
                              'profile.days',
                              controller.streak,
                              {'count': '${controller.streak}'},
                            ),
                            style: _Stat.valueStyle,
                          ),
                        ),
                      ]
                      .animate(interval: 70.ms)
                      .fadeIn(duration: 300.ms)
                      .scaleXY(begin: 0.9, curve: Curves.easeOutBack),
            ),
          ),
          const SizedBox(height: 12),
          _Tile(
            icon: Icons.card_giftcard_rounded,
            title: 'refer.title'.tr,
            onTap: controller.openRefer,
          ),
          const SizedBox(height: 12),
          _SectionLabel('profile.language'.tr),
          Obx(
            () => SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'hi', label: Text('हिन्दी')),
              ],
              selected: {controller.locale.value.languageCode},
              onSelectionChanged: (s) => controller.setLocale(
                SettingsService.supportedLocales.firstWhere(
                  (l) => l.languageCode == s.first,
                ),
              ),
            ),
          ),
          if (AppConfig.isDemo) ...[
            const SizedBox(height: 24),
            _SectionLabel('profile.demo_tools'.tr),
            _Tile(
              icon: Icons.restart_alt_rounded,
              title: 'profile.reset_title'.tr,
              onTap: controller.resetDemo,
            ),
            _Tile(
              icon: Icons.slideshow_rounded,
              title: 'profile.replay_intro'.tr,
              onTap: controller.replayOnboarding,
            ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: controller.signOut,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text('profile.sign_out'.tr),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  static const valueStyle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
  );

  final IconData icon;
  final Color color;
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color),
          value,
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
