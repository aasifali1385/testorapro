import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/animated_bar.dart';
import '../../../core/widgets/animated_money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/game_icon.dart';
import '../../../core/widgets/plan_status_card.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/tag_badge.dart';
import '../../../core/widgets/withdraw_meter.dart';
import '../../../data/models/game_offer.dart';
import '../../../data/models/player_progress.dart';
import '../controllers/home_controller.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Testora Pro',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          Obx(() => _StreakChip(days: controller.streak)),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: controller.openProfile,
              child: _Avatar(photoUrl: controller.photoUrl, radius: 18),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Obx(() {
            final playing = controller.playing;
            final newGames = controller.newGames;
            final finished = controller.finished;
            var index = 0;
            Widget staggered(Widget child) => child
                .animate(delay: (60 * index++).ms)
                .fadeIn(duration: 350.ms)
                .slideY(begin: 0.15, curve: Curves.easeOutCubic);

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                staggered(
                  Text(
                    'home.hello'.trParams({'name': controller.name}),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                staggered(
                  _WalletCard(
                    balancePaise: controller.balancePaise,
                    earnedTodayPaise: controller.earnedTodayPaise,
                    goalsToday: controller.goalsDoneToday,
                    onTap: controller.openWallet,
                  ),
                ),
                const SizedBox(height: 16),
                staggered(
                  PlanStatusCard(
                    plan: controller.activePlan,
                    membership: controller.membership,
                    earnedPaise: controller.periodEarnedPaise,
                    limitPaise: controller.periodLimitPaise,
                    freeOffer: controller.freeOffer,
                    onTap: controller.openPlans,
                  ),
                ),
                const SizedBox(height: 16),
                staggered(
                  _CheckInCard(
                    highlightDay: controller.checkInDay,
                    canCheckIn: controller.canCheckIn,
                    reward: controller.nextCheckInReward,
                    busy: controller.checkingIn.value,
                    onCheckIn: controller.checkIn,
                  ),
                ),
                const SizedBox(height: 16),
                staggered(
                  _InviteCard(
                    reward: controller.inviterReward,
                    bonus: controller.welcomeBonus,
                    onTap: controller.openRefer,
                  ),
                ),
                _SectionTitle('home.featured'.tr),
                staggered(
                  _FeaturedCarousel(
                    games: controller.featured,
                    totalFor: controller.totalFor,
                    onOpen: (game) => controller.openGame(
                      game,
                      heroTag: 'featured-${game.id}',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                staggered(
                  _GenreChips(
                    genres: controller.genres,
                    selected: controller.genre.value,
                    onSelect: controller.selectGenre,
                  ),
                ),
                if (playing.isNotEmpty) ...[
                  _SectionTitle('home.continue'.tr),
                  for (final game in playing) staggered(_card(game)),
                ],
                if (newGames.isNotEmpty) ...[
                  _SectionTitle('home.new_games'.tr),
                  for (final game in newGames) staggered(_card(game)),
                ],
                if (finished.isNotEmpty) ...[
                  _SectionTitle('home.completed'.tr),
                  for (final game in finished) staggered(_card(game)),
                ],
              ],
            );
          }),
          Obx(() => CelebrationLayer(reward: controller.reward.value)),
        ],
      ),
    );
  }

  Widget _card(GameOffer game) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _GameCard(
        game: game,
        done: controller.goalsDone(game),
        earnedPaise: controller.earnedFrom(game),
        totalPaise: controller.totalFor(game),
        readyToClaim: controller.readyToClaim(game),
        todayGoal: controller.todayGoal(game),
        heroTag: 'list-${game.id}',
        onTap: () => controller.openGame(game, heroTag: 'list-${game.id}'),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoUrl, required this.radius});

  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary.withValues(alpha: 0.15),
      backgroundImage: photo != null ? NetworkImage(photo) : null,
      child: photo == null
          ? Icon(Icons.person, color: AppColors.primary, size: radius)
          : null,
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.streak.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(
                Icons.local_fire_department_rounded,
                color: AppColors.streak,
                size: 18,
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(end: 1.18, duration: 700.ms, curve: Curves.easeInOut),
          const SizedBox(width: 4),
          Text(
            '$days',
            style: const TextStyle(
              color: AppColors.streak,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.balancePaise,
    required this.earnedTodayPaise,
    required this.goalsToday,
    required this.onTap,
  });

  final int balancePaise;
  final int earnedTodayPaise;
  final int goalsToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'home.wallet_balance'.tr,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Text(
                        'home.history'.tr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedMoney(
                    paise: balancePaise,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'home.today_line_one'.trPluralParams(
                      'home.today_line',
                      goalsToday,
                      {
                        'amount': formatRupees(
                          earnedTodayPaise,
                          alwaysShowPaise: true,
                        ),
                        'count': '$goalsToday',
                      },
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 14),
                  WithdrawMeter(balancePaise: balancePaise),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckInCard extends StatelessWidget {
  const _CheckInCard({
    required this.highlightDay,
    required this.canCheckIn,
    required this.reward,
    required this.busy,
    required this.onCheckIn,
  });

  /// Today's day in the 7-day cycle.
  final int highlightDay;
  final bool canCheckIn;
  final int reward;
  final bool busy;
  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded, color: AppColors.streak),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'checkin.title'.tr,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var day = 1; day <= 7; day++)
                _DayDot(
                  day: day,
                  reward: PlayerProgress.checkInRewards[day - 1],
                  done: canCheckIn ? day < highlightDay : day <= highlightDay,
                  isToday: day == highlightDay,
                  pulse: canCheckIn && day == highlightDay,
                ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: canCheckIn
                ? ElevatedButton.icon(
                    key: const ValueKey('check-in'),
                    onPressed: busy ? null : onCheckIn,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.streak,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.redeem_rounded),
                    label: Text(
                      'checkin.claim'.trParams({
                        'amount': formatRupees(reward),
                      }),
                    ),
                  )
                : Container(
                    key: const ValueKey('checked-in'),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.streak.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'checkin.done'.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.streak,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.day,
    required this.reward,
    required this.done,
    required this.isToday,
    required this.pulse,
  });

  final int day;
  final int reward;
  final bool done;
  final bool isToday;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: done
            ? AppColors.streak
            : AppColors.streak.withValues(alpha: isToday ? 0.18 : 0.06),
        shape: BoxShape.circle,
        border: isToday && !done
            ? Border.all(color: AppColors.streak, width: 2)
            : null,
      ),
      alignment: Alignment.center,
      child: done
          ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
          : Text(
              '$day',
              style: TextStyle(
                color: AppColors.streak,
                fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
              ),
            ),
    );

    return Column(
      children: [
        pulse
            ? dot
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(end: 1.12, duration: 650.ms)
            : dot,
        const SizedBox(height: 4),
        Text(
          formatRupees(reward),
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({
    required this.games,
    required this.totalFor,
    required this.onOpen,
  });

  final List<GameOffer> games;
  final int Function(GameOffer) totalFor;
  final void Function(GameOffer) onOpen;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  // Kept in state so the carousel doesn't jump back on rebuilds.
  final PageController _controller = PageController(viewportFraction: 0.88);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    return SizedBox(
      height: 168,
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        itemCount: games.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _FeaturedCard(
            game: games[i],
            totalPaise: widget.totalFor(games[i]),
            onTap: () => widget.onOpen(games[i]),
          ),
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.game,
    required this.totalPaise,
    required this.onTap,
  });

  final GameOffer game;
  final int totalPaise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(game.color);
    final tag = game.tag;
    return Pressable(
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color, Color.lerp(color, Colors.black, 0.45)!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned(
                  right: -20,
                  bottom: -26,
                  child: Icon(
                    Icons.sports_esports_rounded,
                    size: 140,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      GameIcon(
                        game: game,
                        size: 64,
                        heroTag: 'featured-${game.id}',
                      ),
                      const SizedBox(width: 14),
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
                              game.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              game.genre,
                              style: const TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'home.earn_up_to'.trParams({
                                'amount': formatRupees(totalPaise),
                              }),
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GenreChips extends StatelessWidget {
  const _GenreChips({
    required this.genres,
    required this.selected,
    required this.onSelect,
  });

  final List<String> genres;
  final String? selected;
  final void Function(String?) onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? value) {
      final active = selected == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: active,
          onSelected: (_) => onSelect(value),
          showCheckmark: false,
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: BorderSide(
            color: active ? AppColors.primary : AppColors.border,
          ),
          labelStyle: TextStyle(
            color: active ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip('home.all'.tr, null),
          for (final g in genres) chip(g, g),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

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

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.game,
    required this.done,
    required this.earnedPaise,
    required this.totalPaise,
    required this.readyToClaim,
    required this.todayGoal,
    required this.heroTag,
    required this.onTap,
  });

  final GameOffer game;
  final int done;
  final int earnedPaise;
  final int totalPaise;
  final int readyToClaim;

  /// Null when today's goal is already done (or the game is finished).
  final GameGoal? todayGoal;
  final String heroTag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = game.rewardGoalCount;
    final started = done > 0 || readyToClaim > 0;
    final finished = total > 0 && done == total;
    final reward = formatRupees(totalPaise);
    final tag = game.tag;

    return Pressable(
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                GameIcon(game: game, heroTag: heroTag),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              game.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (tag != null && !started) ...[
                            const SizedBox(width: 6),
                            TagBadge(tag: tag),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${game.genre} · ${game.publisher}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (started) ...[
                        AnimatedBar(
                          value: total == 0 ? 0 : done / total,
                          color: AppColors.primary,
                          background: AppColors.primary.withValues(alpha: 0.12),
                          height: 6,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'home.progress_line'.trParams({
                            'done': '$done',
                            'total': '$total',
                            'earned': formatRupees(earnedPaise),
                            'reward': reward,
                          }),
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (!finished) ...[
                          const SizedBox(height: 4),
                          _TodayLine(goal: todayGoal),
                        ],
                      ] else
                        Text(
                          'home.new_line'.trParams({
                            'count': '$total',
                            'amount': reward,
                          }),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (readyToClaim > 0)
                  Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'home.claim_badge'.trParams({
                            'count': '$readyToClaim',
                          }),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scaleXY(end: 1.1, duration: 600.ms)
                else
                  Icon(
                    finished
                        ? Icons.check_circle_rounded
                        : Icons.chevron_right_rounded,
                    color: AppColors.primary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Today: Clear 3 levels", or "Next goal tomorrow" once today's is done.
class _TodayLine extends StatelessWidget {
  const _TodayLine({required this.goal});

  final GameGoal? goal;

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final color = g == null ? AppColors.streak : AppColors.primary;
    return Row(
      children: [
        Icon(
          g == null ? Icons.schedule_rounded : Icons.today_rounded,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            g == null
                ? 'home.next_tomorrow'.tr
                : 'home.today_goal_line'.trParams({'goal': g.title}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// "Invite friends, get ₹10 each": opens Refer & earn.
class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.reward,
    required this.bonus,
    required this.onTap,
  });

  final String reward;
  final String bonus;
  final VoidCallback onTap;

  static const _purple = Color(0xFF6A4BC4);

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_purple, Color(0xFF3E2A8C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                        Icons.redeem_rounded,
                        color: AppColors.accent,
                        size: 36,
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: -0.04, end: 0.04, duration: 700.ms),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'refer.card_title'.trParams({'reward': reward}),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'refer.card_body'.trParams({'bonus': bonus}),
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
