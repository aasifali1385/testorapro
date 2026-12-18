import 'dart:async';
import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../utils/money.dart';

/// What the reward popup shows. Make a new one for every celebration.
class Reward {
  const Reward({
    required this.title,
    required this.amountPaise,
    this.caption,
    this.note,
    this.payout = false,
  });

  /// "Reward collected!"
  final String title;
  final int amountPaise;

  /// What it was for, e.g. the goal and game.
  final String? caption;

  /// Line in the pill at the bottom, e.g. the new balance.
  final String? note;

  /// Money leaving the wallet: no "+", a send icon instead of a coin.
  final bool payout;
}

/// Confetti and a reward card over the whole app, shown each time [reward]
/// changes. Put it anywhere in a screen; it takes no space there and draws in
/// the app's overlay, above the app bar. It closes by itself, or on a tap.
class CelebrationLayer extends StatefulWidget {
  const CelebrationLayer({super.key, required this.reward});

  final Reward? reward;

  /// How long the card stays up without a tap.
  static const showFor = Duration(milliseconds: 3200);

  @override
  State<CelebrationLayer> createState() => _CelebrationLayerState();
}

class _CelebrationLayerState extends State<CelebrationLayer> {
  final ConfettiController _confetti = ConfettiController(
    duration: const Duration(milliseconds: 700),
  );
  final OverlayPortalController _portal = OverlayPortalController();
  Reward? _shown;
  Timer? _timer;

  @override
  void didUpdateWidget(CelebrationLayer old) {
    super.didUpdateWidget(old);
    final reward = widget.reward;
    if (reward != null && !identical(reward, old.reward)) {
      // The overlay can't be opened during a build: open it right after.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _shown == null) return;
        _portal.show();
        _confetti.play();
      });
      _timer?.cancel();
      _timer = Timer(CelebrationLayer.showFor, _close);
      _shown = reward;
    }
  }

  void _close() {
    _timer?.cancel();
    if (!mounted || _shown == null) return;
    setState(() => _shown = null);
    // Remove the overlay once the card has faded out, so it never sits on
    // top of a page opened later.
    _timer = Timer(const Duration(milliseconds: 400), () {
      if (mounted && _shown == null) _portal.hide();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: const SizedBox.shrink(),
    );
  }

  Widget _overlay(BuildContext context) {
    final shown = _shown;
    return Stack(
      children: [
        IgnorePointer(
          ignoring: shown == null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            child: AnimatedOpacity(
              opacity: shown == null ? 0 : 1,
              duration: const Duration(milliseconds: 250),
              child: const ColoredBox(
                color: Colors.black54,
                child: SizedBox.expand(),
              ).animate().fadeIn(duration: 250.ms),
            ),
          ),
        ),
        Center(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.9, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: shown == null
                  ? const SizedBox.shrink()
                  : _RewardCard(key: ObjectKey(shown), reward: shown),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: IgnorePointer(
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirection: pi / 2,
              blastDirectionality: BlastDirectionality.explosive,
              emissionFrequency: 0.08,
              numberOfParticles: 24,
              maxBlastForce: 22,
              minBlastForce: 8,
              gravity: 0.25,
              colors: const [
                AppColors.primary,
                AppColors.accent,
                AppColors.streak,
                Color(0xFF4D9DE0),
                Color(0xFFE15554),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({super.key, required this.reward});

  final Reward reward;

  @override
  Widget build(BuildContext context) {
    final color = reward.payout ? AppColors.primary : AppColors.accent;
    return Container(
          width: 300,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              // Opaque tint: a gradient replaces the box colour entirely.
              colors: [
                Color.alphaBlend(
                  color.withValues(alpha: 0.18),
                  AppColors.surface,
                ),
                AppColors.surface,
              ],
              stops: const [0, 0.45],
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 30,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 150,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _Rays(color: color),
                      _Coin(payout: reward.payout),
                    ],
                  ),
                ),
                Text(
                  reward.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ).animate().fadeIn(delay: 150.ms).moveY(begin: 8, end: 0),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: reward.amountPaise.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => Text(
                    '${reward.payout ? '' : '+'}'
                    '${formatRupees(value.round())}',
                    style: TextStyle(
                      fontSize: 44,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: reward.payout
                          ? AppColors.primary
                          : AppColors.primaryDark,
                    ),
                  ),
                ),
                if (reward.caption != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    reward.caption!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (reward.note != null) ...[
                  const SizedBox(height: 14),
                  _NotePill(text: reward.note!, payout: reward.payout)
                      .animate()
                      .fadeIn(delay: 500.ms)
                      .scale(begin: const Offset(0.9, 0.9), delay: 500.ms),
                ],
                const SizedBox(height: 14),
                Text(
                  'reward.tap'.tr,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ).animate().fadeIn(delay: 1200.ms),
              ],
            ),
          ),
        )
        .animate()
        .scale(
          begin: const Offset(0.6, 0.6),
          duration: 450.ms,
          curve: Curves.elasticOut,
        )
        .fadeIn(duration: 150.ms);
  }
}

/// Gold coin, or a green "sent" badge for payouts.
class _Coin extends StatelessWidget {
  const _Coin({required this.payout});

  final bool payout;

  @override
  Widget build(BuildContext context) {
    final colors = payout
        ? const [Color(0xFF3CC285), AppColors.primaryDark]
        : const [Color(0xFFFFE082), AppColors.accent, Color(0xFFE09400)];
    return Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.5),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            payout ? Icons.send_rounded : Icons.currency_rupee_rounded,
            size: 46,
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black26, blurRadius: 4)],
          ),
        )
        .animate()
        .scale(
          begin: const Offset(0, 0),
          delay: 100.ms,
          duration: 600.ms,
          curve: Curves.elasticOut,
        )
        .then()
        .shimmer(duration: 900.ms, color: Colors.white70);
  }
}

/// Slowly turning light rays behind the coin.
class _Rays extends StatelessWidget {
  const _Rays({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
          size: const Size.square(170),
          painter: _RaysPainter(color.withValues(alpha: 0.35)),
        )
        .animate(onPlay: (c) => c.repeat())
        .rotate(duration: 8000.ms)
        .animate()
        .fadeIn(duration: 400.ms)
        .scale(begin: const Offset(0.5, 0.5), curve: Curves.easeOutBack);
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.color);

  final Color color;

  static const _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: center, radius: radius));
    const half = pi / _count / 2;
    for (var i = 0; i < _count; i++) {
      final a = i * 2 * pi / _count;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + radius * cos(a - half),
          center.dy + radius * sin(a - half),
        )
        ..lineTo(
          center.dx + radius * cos(a + half),
          center.dy + radius * sin(a + half),
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color;
}

class _NotePill extends StatelessWidget {
  const _NotePill({required this.text, required this.payout});

  final String text;
  final bool payout;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            payout
                ? Icons.account_balance_rounded
                : Icons.account_balance_wallet_rounded,
            size: 16,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
