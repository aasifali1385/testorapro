import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/plan_badge.dart';
import '../../../core/widgets/plan_status_card.dart';
import '../../../data/models/plan.dart';
import '../controllers/plans_controller.dart';

class PlansView extends GetView<PlansController> {
  const PlansView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'plan.title'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Obx(() {
        final now = controller.now;
        final plans = controller.plans;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            PlanStatusCard(
              plan: controller.activePlan,
              membership: controller.membership,
              earnedPaise: controller.periodEarnedPaise,
              limitPaise: controller.periodLimitPaise,
              offer: controller.offerPlan,
            ),
            const SizedBox(height: 20),
            for (var i = 0; i < plans.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child:
                    _PlanCard(
                          plan: plans[i],
                          now: now,
                          current: controller.isCurrent(plans[i]),
                          canJoin: controller.canJoin(plans[i]),
                          onChoose: () => _openSheet(plans[i]),
                        )
                        .animate(delay: (80 * i).ms)
                        .fadeIn(duration: 350.ms)
                        .slideY(begin: 0.12, curve: Curves.easeOutCubic),
              ),
            const SizedBox(height: 4),
            Text(
              AppConfig.isDemo
                  ? '${'plan.terms'.tr}\n${'plan.demo_note'.tr}'
                  : 'plan.terms'.tr,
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
    );
  }

  /// Plan details first; "Continue" then opens the payment page.
  Future<void> _openSheet(Plan plan) async {
    final go = await Get.bottomSheet<bool>(
      _JoinSheet(plan: plan),
      isScrollControlled: true,
    );
    if (go == true) controller.openPayment(plan);
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.now,
    required this.current,
    required this.canJoin,
    required this.onChoose,
  });

  final Plan plan;
  final DateTime now;
  final bool current;
  final bool canJoin;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final color = Color(plan.color);
    final offer = plan.hasOfferOn(now);
    const exampleReward = 500;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: current ? color.withValues(alpha: 0.06) : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: current ? color : AppColors.border,
          width: current ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PlanBadge(plan: plan),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  plan.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Price(plan: plan, now: now),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'plan.earn_up_to'.trParams({
              'amount': formatRupees(plan.earnLimitPaise),
            }),
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'plan.rate'.trParams({
              'times': plan.multiplier,
              'normal': formatRupees(exampleReward),
              'reward': formatRupees(exampleReward * plan.rewardPercent ~/ 100),
            }),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (offer) ...[
            const SizedBox(height: 4),
            Text(
              'plan.offer_line'.trParams({
                'percent': '${plan.offerPercent}',
                'date': formatDate(plan.lastOfferDay!),
                'price': formatRupees(plan.pricePaise),
              }),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 14),
          if (current)
            _Note(
              icon: Icons.check_circle_rounded,
              text: 'plan.current'.tr,
              color: color,
            )
          else if (canJoin)
            FilledButton(
              onPressed: onChoose,
              style: FilledButton.styleFrom(
                backgroundColor: color,
                minimumSize: const Size.fromHeight(46),
              ),
              child: Text('plan.choose'.trParams({'name': plan.name})),
            )
          else
            _Note(
              icon: Icons.schedule_rounded,
              text: 'plan.lower'.tr,
              color: AppColors.textSecondary,
            ),
        ],
      ),
    );
  }
}

class _Price extends StatelessWidget {
  const _Price({required this.plan, required this.now});

  final Plan plan;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    const big = TextStyle(fontSize: 22, fontWeight: FontWeight.w900);
    const small = TextStyle(color: AppColors.textSecondary, fontSize: 12);
    final offer = plan.hasOfferOn(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (offer)
          Container(
            margin: const EdgeInsets.only(bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.streak,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'plan.off_badge'.trParams({'percent': '${plan.offerPercent}'}),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        Text(formatRupees(plan.priceOn(now)), style: big),
        if (offer)
          Text(
            formatRupees(plan.pricePaise),
            style: small.copyWith(decoration: TextDecoration.lineThrough),
          )
        else
          Text('plan.per_month'.tr, style: small),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Everything the player agrees to, before they go on to pay.
class _JoinSheet extends StatelessWidget {
  const _JoinSheet({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PlansController>();
    final now = controller.now;
    final offer = plan.hasOfferOn(now);
    final current = controller.activePlan;
    final price = formatRupees(plan.priceOn(now));
    final ends = Membership.join(plan, now).lastDay;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  PlanBadge(plan: plan),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'plan.tester'.trParams({'name': plan.name}),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'pay.amount'.tr,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        price,
                        style: TextStyle(
                          color: Color(plan.color),
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (offer)
                        Text(
                          'pay.offer'.trParams({
                            'percent': '${plan.offerPercent}',
                            'price': formatRupees(plan.pricePaise),
                          }),
                          style: const TextStyle(
                            color: AppColors.streak,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 28),
              _Line('plan.line_until'.tr, formatDate(ends)),
              _Line('plan.line_rate'.tr, plan.multiplier),
              _Line('plan.line_limit'.tr, formatRupees(plan.earnLimitPaise)),
              const SizedBox(height: 12),
              Text(
                [
                  if (offer)
                    'plan.offer_line'.trParams({
                      'percent': '${plan.offerPercent}',
                      'date': formatDate(plan.lastOfferDay!),
                      'price': formatRupees(plan.pricePaise),
                    }),
                  if (current != null)
                    'plan.replaces'.trParams({'name': current.name}),
                  'plan.terms'.tr,
                ].join('\n'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () => Get.back<bool>(result: true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(plan.color),
                  foregroundColor: Colors.white,
                ),
                child: Text('plan.continue'.trParams({'price': price})),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
