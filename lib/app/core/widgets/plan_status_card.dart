import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/models/plan.dart';
import '../theme/app_colors.dart';
import '../utils/date_format.dart';
import '../utils/money.dart';
import 'animated_bar.dart';
import 'plan_badge.dart';
import 'pressable.dart';

/// The player's plan and how much of its earning limit is used, or an
/// invitation to join one.
class PlanStatusCard extends StatelessWidget {
  const PlanStatusCard({
    super.key,
    required this.plan,
    required this.membership,
    required this.earnedPaise,
    required this.limitPaise,
    this.offer,
    this.onTap,
  });

  final Plan? plan;
  final Membership? membership;

  /// Task rewards in this period, out of [limitPaise].
  final int earnedPaise;
  final int limitPaise;

  /// Plan that can be joined for free right now.
  final Plan? offer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plan = this.plan;
    final membership = this.membership;
    final offer = this.offer;
    final full = earnedPaise >= limitPaise;
    final color = plan == null ? AppColors.accentDark : Color(plan.color);

    final String subtitle;
    if (plan != null && membership != null) {
      subtitle = 'plan.active_until'.trParams({
        'date': formatDate(membership.lastDay),
      });
    } else if (offer != null) {
      subtitle = 'plan.offer_until'.trParams({
        'percent': '${offer.offerPercent}',
        'name': offer.name,
        'date': formatDate(offer.lastOfferDay!),
      });
    } else {
      subtitle = 'plan.pitch'.tr;
    }

    final card = Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (plan != null)
                    PlanBadge(plan: plan, size: 44)
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.rocket_launch_rounded,
                        color: AppColors.accentDark,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan == null
                              ? 'plan.become_tester'.tr
                              : 'plan.tester'.trParams({'name': plan.name}),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onTap != null)
                    Icon(Icons.chevron_right_rounded, color: color),
                ],
              ),
              const SizedBox(height: 14),
              AnimatedBar(
                value: limitPaise == 0 ? 0 : earnedPaise / limitPaise,
                color: full ? AppColors.streak : color,
                background: color.withValues(alpha: 0.14),
                height: 6,
              ),
              const SizedBox(height: 6),
              Text(
                full
                    ? 'plan.usage_full'.trParams({
                        'limit': formatRupees(limitPaise),
                      })
                    : 'plan.usage'.trParams({
                        'earned': formatRupees(earnedPaise),
                        'limit': formatRupees(limitPaise),
                      }),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: full ? AppColors.streak : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return onTap == null ? card : Pressable(child: card);
  }
}
