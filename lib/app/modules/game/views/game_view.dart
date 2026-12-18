import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/animated_bar.dart';
import '../../../core/widgets/animated_money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/game_icon.dart';
import '../../../core/widgets/tag_badge.dart';
import '../../../core/widgets/unlock_countdown.dart';
import '../../../data/models/game_offer.dart';
import '../controllers/game_controller.dart';

class GameView extends GetView<GameController> {
  const GameView({super.key});

  @override
  Widget build(BuildContext context) {
    final game = controller.game;
    final color = Color(game.color);

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 220,
                backgroundColor: color,
                foregroundColor: Colors.white,
                title: Text(
                  game.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: _Header(game: game, heroTag: controller.heroTag),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                sliver: Obx(() {
                  final busyId = controller.busyGoalId.value;
                  final goals = game.rewardGoals.toList();
                  return SliverList.list(
                    children: [
                      _RewardCard(
                        totalPaise: controller.totalPaise,
                        earnedPaise: controller.earnedPaise,
                        done: controller.goalsDone,
                        total: controller.goalsTotal,
                      ).animate().fadeIn().slideY(begin: 0.2),
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        transitionBuilder: (child, animation) => SizeTransition(
                          sizeFactor: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                        child: controller.isFinished
                            ? const _AllDone(key: ValueKey('done'))
                            : controller.doneToday
                            ? _ComeBackNote(
                                key: const ValueKey('tomorrow'),
                                clock: controller.repository.now,
                                onElapsed: controller.dayChanged,
                              )
                            : controller.isInstalled
                            ? const _InstalledNote(key: ValueKey('installed'))
                            : _InstallButton(
                                key: const ValueKey('install'),
                                busy: busyId == game.installGoal.id,
                                onPressed: busyId == null
                                    ? controller.install
                                    : null,
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'game.goals'.tr,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const _OneADayChip(),
                          ],
                        ),
                      ),
                      for (var i = 0; i < goals.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child:
                              _GoalTile(
                                    goal: goals[i],
                                    status: controller.statusOf(goals[i]),
                                    progress: controller.progressOf(goals[i]),
                                    rewardPaise: controller.paidOrReward(
                                      goals[i],
                                    ),
                                    payoutPaise: controller.payoutFor(goals[i]),
                                    onUpgrade: controller.openPlans,
                                    busy: busyId == goals[i].id,
                                    anyBusy: busyId != null,
                                    onStart: () => controller.start(goals[i]),
                                    onCheck: () =>
                                        controller.checkProgress(goals[i]),
                                    onClaim: () => controller.claim(goals[i]),
                                    clock: controller.repository.now,
                                    onDayChanged: controller.dayChanged,
                                  )
                                  .animate(delay: (80 * i + 150).ms)
                                  .fadeIn(duration: 350.ms)
                                  .slideX(begin: 0.08),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        AppConfig.isDemo
                            ? '${'game.fair_play'.tr}\n${'game.demo_note'.tr}'
                            : 'game.fair_play'.tr,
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
              ),
            ],
          ),
          Obx(() => CelebrationLayer(reward: controller.reward.value)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.game, required this.heroTag});

  final GameOffer game;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    final color = Color(game.color);
    final tag = game.tag;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.5)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 90, 20, 20),
      child: Row(
        children: [
          GameIcon(game: game, size: 84, heroTag: heroTag),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (tag != null) ...[
                  TagBadge(tag: tag, onDark: true),
                  const SizedBox(height: 6),
                ],
                Text(
                  game.publisher,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        '${game.storeRating}  ·  ${game.genre}  ·  '
                        '${game.sizeMb} MB',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.1),
          ),
        ],
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({
    required this.totalPaise,
    required this.earnedPaise,
    required this.done,
    required this.total,
  });

  final int totalPaise;
  final int earnedPaise;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'game.earned'.tr,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    AnimatedMoney(
                      paise: earnedPaise,
                      alwaysShowPaise: false,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'game.of_total'.trParams({'amount': formatRupees(totalPaise)}),
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedBar(
            value: total == 0 ? 0 : done / total,
            color: AppColors.accent,
            background: Colors.white24,
          ),
          const SizedBox(height: 10),
          Text(
            'game.goals_done'.trParams({'done': '$done', 'total': '$total'}),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallButton extends StatelessWidget {
  const _InstallButton({
    super.key,
    required this.busy,
    required this.onPressed,
  });

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      icon: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.shop_rounded),
      label: Text(busy ? 'game.checking_install'.tr : 'game.install'.tr),
    );
    if (busy) return button;
    // A gentle glow draws the eye to the first step.
    return button
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .boxShadow(
          end: BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.45),
            blurRadius: 18,
            spreadRadius: 1,
          ),
          borderRadius: BorderRadius.circular(14),
          duration: 1100.ms,
        );
  }
}

class _InstalledNote extends StatelessWidget {
  const _InstalledNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text('game.installed_note'.tr)),
        ],
      ),
    );
  }
}

/// Shown after today's goal is claimed: the next one opens tomorrow.
class _ComeBackNote extends StatelessWidget {
  const _ComeBackNote({super.key, required this.clock, this.onElapsed});

  final DateTime Function() clock;
  final VoidCallback? onElapsed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.streak.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.streak.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
                Icons.hourglass_top_rounded,
                color: AppColors.streak,
                size: 32,
              )
              .animate(onPlay: (c) => c.repeat())
              .rotate(duration: 2000.ms, curve: Curves.easeInOutBack),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'game.done_today'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                UnlockCountdown(
                  clock: clock,
                  onElapsed: onElapsed,
                  builder: (context, left) => Text(
                    'game.next_in'.trParams({'time': left}),
                    style: const TextStyle(color: AppColors.textSecondary),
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

/// Explains the daily limit next to the Goals heading.
class _OneADayChip extends StatelessWidget {
  const _OneADayChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_rounded,
            size: 14,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            'game.one_a_day'.tr,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  const _AllDone({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
                Icons.emoji_events_rounded,
                color: AppColors.accentDark,
                size: 34,
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 600.ms),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'game.all_done'.tr,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.goal,
    required this.status,
    required this.progress,
    required this.rewardPaise,
    required this.payoutPaise,
    required this.onUpgrade,
    required this.busy,
    required this.anyBusy,
    required this.onStart,
    required this.onCheck,
    required this.onClaim,
    required this.clock,
    required this.onDayChanged,
  });

  final GameGoal goal;
  final GoalStatus status;
  final int progress;

  /// The reward on the player's plan.
  final int rewardPaise;

  /// What claiming pays now. Less than [rewardPaise], or 0, when the plan's
  /// earning limit is (almost) used up.
  final int payoutPaise;
  final VoidCallback onUpgrade;
  final bool busy;
  final bool anyBusy;
  final VoidCallback onStart;
  final VoidCallback onCheck;
  final VoidCallback onClaim;
  final DateTime Function() clock;
  final VoidCallback onDayChanged;

  @override
  Widget build(BuildContext context) {
    final locked =
        status == GoalStatus.locked ||
        status == GoalStatus.upcoming ||
        status == GoalStatus.tomorrow;
    final claimed = status == GoalStatus.claimed;
    final ready = status == GoalStatus.completed;
    final active = status == GoalStatus.inProgress || ready;
    final isToday = active || status == GoalStatus.available;
    final showProgress = goal.hasProgressBar && active;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: locked ? 0.55 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: claimed
              ? AppColors.primary.withValues(alpha: 0.05)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ready
                ? AppColors.accent
                : active
                ? AppColors.primary
                : AppColors.border,
            width: active ? 2 : 1,
          ),
          boxShadow: ready
              ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.35),
                    blurRadius: 14,
                  ),
                ]
              : const [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: claimed
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    claimed ? Icons.check_rounded : goalIcon(goal.kind),
                    color: claimed ? Colors.white : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        child: isToday
                            ? const _TodayChip()
                            : const SizedBox(width: double.infinity),
                      ),
                      Text(
                        goal.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: claimed
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        goal.description,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _RewardChip(paise: rewardPaise),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: showProgress
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedBar(
                            value: progress / goal.target,
                            color: ready ? AppColors.accent : AppColors.primary,
                            background: AppColors.primary.withValues(
                              alpha: 0.12,
                            ),
                            height: 6,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$progress / ${goal.target} ${goal.unit}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            if (ready && payoutPaise < rewardPaise)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  payoutPaise == 0
                      ? 'plan.limit_reached'.tr
                      : 'plan.limit_partial'.trParams({
                          'left': formatRupees(payoutPaise),
                          'reward': formatRupees(rewardPaise),
                        }),
                  style: const TextStyle(
                    color: AppColors.streak,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: KeyedSubtree(
                  key: ValueKey('$status-$busy-${payoutPaise == 0}'),
                  child: _action(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action() {
    const size = Size(150, 42);

    if (busy) {
      return ElevatedButton(
        onPressed: null,
        style: ElevatedButton.styleFrom(minimumSize: size),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return switch (status) {
      GoalStatus.locked => _StatusLabel(
        icon: Icons.lock_rounded,
        text: 'game.locked'.tr,
        color: AppColors.textSecondary,
      ),
      GoalStatus.upcoming => _StatusLabel(
        icon: Icons.lock_clock_rounded,
        text: 'game.upcoming'.tr,
        color: AppColors.textSecondary,
      ),
      GoalStatus.tomorrow => UnlockCountdown(
        clock: clock,
        onElapsed: onDayChanged,
        builder: (context, left) => _StatusLabel(
          icon: Icons.schedule_rounded,
          text: 'game.unlocks_in'.trParams({'time': left}),
          color: AppColors.streak,
        ),
      ),
      GoalStatus.available => OutlinedButton.icon(
        onPressed: anyBusy ? null : onStart,
        style: OutlinedButton.styleFrom(minimumSize: size),
        icon: const Icon(Icons.play_arrow_rounded, size: 20),
        label: Text('game.start'.tr),
      ),
      GoalStatus.inProgress => OutlinedButton.icon(
        onPressed: anyBusy ? null : onCheck,
        style: OutlinedButton.styleFrom(minimumSize: size),
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text('game.check'.tr),
      ),
      GoalStatus.completed when payoutPaise == 0 => OutlinedButton.icon(
        onPressed: onUpgrade,
        style: OutlinedButton.styleFrom(minimumSize: size),
        icon: const Icon(Icons.rocket_launch_rounded, size: 18),
        label: Text('plan.see_plans'.tr),
      ),
      GoalStatus.completed =>
        ElevatedButton.icon(
              onPressed: anyBusy ? null : onClaim,
              style: ElevatedButton.styleFrom(
                minimumSize: size,
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.textPrimary,
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              icon: const Icon(Icons.redeem_rounded, size: 20),
              label: Text(
                'game.claim'.trParams({'amount': formatRupees(payoutPaise)}),
              ),
            )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .scaleXY(end: 1.05, duration: 700.ms, curve: Curves.easeInOut),
      GoalStatus.claimed => _StatusLabel(
        icon: Icons.check_circle_rounded,
        text: 'game.earned_label'.tr,
        color: AppColors.primary,
      ),
    };
  }
}

/// Marks the one goal that can be done today.
class _TodayChip extends StatelessWidget {
  const _TodayChip();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child:
          Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'game.today_goal'.tr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              )
              .animate(onPlay: (c) => c.repeat())
              .shimmer(delay: 1500.ms, duration: 1200.ms),
    );
  }
}

class _RewardChip extends StatelessWidget {
  const _RewardChip({required this.paise});

  final int paise;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '+${formatRupees(paise)}',
        style: const TextStyle(
          color: AppColors.accentDark,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
