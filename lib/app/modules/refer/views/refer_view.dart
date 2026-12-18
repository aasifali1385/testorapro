import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/invite_code_field.dart';
import '../../../data/models/referral.dart';
import '../controllers/refer_controller.dart';

const _purple = Color(0xFF6A4BC4);

class ReferView extends GetView<ReferController> {
  const ReferView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'refer.title'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          Obx(() {
            final r = controller.referrals;
            var index = 0;
            Widget staggered(Widget child) => child
                .animate(delay: (70 * index++).ms)
                .fadeIn(duration: 350.ms)
                .slideY(begin: 0.12, curve: Curves.easeOutCubic);

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                staggered(
                  _Hero(
                    code: r.myCode,
                    reward: controller.inviterReward,
                    bonus: controller.welcomeBonus,
                    onCopyCode: controller.copyCode,
                    onWhatsApp: controller.shareOnWhatsApp,
                    onCopyLink: controller.copyLink,
                  ),
                ),
                const SizedBox(height: 14),
                staggered(
                  _Stats(
                    joined: r.friends.length,
                    earnedPaise: r.earnedPaise,
                    rewardedThisMonth: controller.rewardedThisMonth,
                  ),
                ),
                _Title('refer.how'.tr),
                staggered(
                  _Steps(
                    reward: controller.inviterReward,
                    bonus: controller.welcomeBonus,
                  ),
                ),
                if (r.usedCode != null || controller.canEnterCode) ...[
                  _Title('refer.have_code'.tr),
                  staggered(
                    r.usedCode != null
                        ? _UsedCode(
                            code: r.usedCode!,
                            paid: r.welcomeBonusPaid,
                            bonus: controller.welcomeBonus,
                          )
                        : InviteCodeField(onApply: controller.applyCode),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 0, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'refer.friends'.tr,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (controller.hasDemoTools)
                        TextButton.icon(
                          onPressed: controller.addingFriend.value
                              ? null
                              : controller.demoAddFriend,
                          icon: const Icon(Icons.person_add_rounded, size: 18),
                          label: Text('refer.demo_add'.tr),
                        ),
                    ],
                  ),
                ),
                if (r.friends.isEmpty)
                  staggered(const _NoFriends())
                else
                  for (final friend in r.friends)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _FriendTile(
                        key: ValueKey(friend.id),
                        friend: friend,
                        busy: controller.busyFriendId.value == friend.id,
                        onFinishGoal: controller.hasDemoTools
                            ? () => controller.demoFriendFinishesGoal(friend)
                            : null,
                      ).animate().fadeIn(duration: 300.ms).slideX(begin: 0.06),
                    ),
                const SizedBox(height: 12),
                Text(
                  [
                    'refer.terms'.trParams({
                      'cap': '${Referrals.monthlyRewardCap}',
                    }),
                    if (AppConfig.isDemo) 'refer.demo_note'.tr,
                  ].join('\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            );
          }),
          Obx(() => CelebrationLayer(reward: controller.reward.value)),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.code,
    required this.reward,
    required this.bonus,
    required this.onCopyCode,
    required this.onWhatsApp,
    required this.onCopyLink,
  });

  final String code;
  final String reward;
  final String bonus;
  final VoidCallback onCopyCode;
  final VoidCallback onWhatsApp;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_purple, Color(0xFF3E2A8C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'refer.hero'.trParams({'reward': reward}),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'refer.hero_body'.trParams({'bonus': bonus}),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                    Icons.redeem_rounded,
                    size: 64,
                    color: AppColors.accent,
                  )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: 0, end: -6, duration: 900.ms)
                  .rotate(begin: -0.03, end: 0.03, duration: 900.ms),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'refer.your_code'.tr,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onCopyCode,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        code,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          letterSpacing: 6,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Icon(Icons.copy_rounded, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      'refer.copy'.tr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onWhatsApp,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 20),
                  label: Text('refer.whatsapp'.tr),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onCopyLink,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  minimumSize: const Size(0, 46),
                ),
                icon: const Icon(Icons.link_rounded, size: 20),
                label: Text('refer.copy_link'.tr),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.joined,
    required this.earnedPaise,
    required this.rewardedThisMonth,
  });

  final int joined;
  final int earnedPaise;
  final int rewardedThisMonth;

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          stat('$joined', 'refer.stat_joined'.tr),
          stat(formatRupees(earnedPaise), 'refer.stat_earned'.tr),
          stat(
            'refer.month_value'.trParams({
              'count': '$rewardedThisMonth',
              'cap': '${Referrals.monthlyRewardCap}',
            }),
            'refer.stat_month'.tr,
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.reward, required this.bonus});

  final String reward;
  final String bonus;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.share_rounded, 'refer.step1'.tr),
      (Icons.how_to_reg_rounded, 'refer.step2'.tr),
      (
        Icons.emoji_events_rounded,
        'refer.step3'.trParams({'reward': reward, 'bonus': bonus}),
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: _purple.withValues(alpha: 0.12),
                    child: Icon(steps[i].$1, size: 18, color: _purple),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(steps[i].$2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _UsedCode extends StatelessWidget {
  const _UsedCode({
    required this.code,
    required this.paid,
    required this.bonus,
  });

  final String code;
  final bool paid;
  final String bonus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            paid ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
            color: paid ? AppColors.primary : AppColors.streak,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'refer.used_code'.trParams({'code': code}),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  paid
                      ? 'refer.welcome_paid'.trParams({'bonus': bonus})
                      : 'refer.welcome_pending'.trParams({'bonus': bonus}),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoFriends extends StatelessWidget {
  const _NoFriends();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.group_add_rounded,
            size: 40,
            color: _purple.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 8),
          Text(
            'refer.no_friends'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({
    super.key,
    required this.friend,
    required this.busy,
    required this.onFinishGoal,
  });

  final ReferralFriend friend;
  final bool busy;

  /// DEMO only: pretend the friend claimed their first goal.
  final VoidCallback? onFinishGoal;

  @override
  Widget build(BuildContext context) {
    final (text, color, icon) = !friend.qualified
        ? ('refer.status_waiting'.tr, AppColors.streak, Icons.schedule_rounded)
        : friend.rewardPaise > 0
        ? (
            'refer.status_rewarded'.trParams({
              'amount': formatRupees(friend.rewardPaise),
            }),
            AppColors.primary,
            Icons.check_circle_rounded,
          )
        : (
            'refer.status_capped'.tr,
            AppColors.textSecondary,
            Icons.block_rounded,
          );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _purple.withValues(alpha: 0.12),
            child: Text(
              friend.name.characters.first,
              style: const TextStyle(
                color: _purple,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(icon, size: 14, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'refer.joined_on'.trParams({
                    'date': formatDate(friend.joinedAt),
                  }),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (!friend.qualified && onFinishGoal != null)
            busy
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : TextButton(
                    onPressed: onFinishGoal,
                    child: Text('refer.demo_goal'.tr),
                  ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    );
  }
}
