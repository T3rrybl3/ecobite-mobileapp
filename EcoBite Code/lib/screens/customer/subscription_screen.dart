import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../models/subscription_plan.dart';
import '../../services_fs/subscription_service_fs.dart';
import '../../services_fs/auth_service_fs.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/primary_button.dart';

class SubscriptionScreen extends StatefulWidget {
  final int refreshTick;

  const SubscriptionScreen({super.key, required this.refreshTick});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _loading = false;

  @override
  void didUpdateWidget(covariant SubscriptionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(() {});
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _purchase({
    required String customerId,
    required String title,
    required String planLabel,
    required String priceLabel,
    required String description,
    required int durationDays,
    required double amount,
    required bool isTrial,
  }) async {
    if (_loading) return;

    final ok = await showFastQueuePurchaseDialog(
      context: context,
      title: title,
      planLabel: planLabel,
      priceLabel: priceLabel,
      description: description,
      isTrial: isTrial,
    );

    if (ok != true) return;

    setState(() => _loading = true);

    final sub = context.read<SubscriptionServiceFS>();
    final err = await sub.activatePremium(
      customerId: customerId,
      durationDays: durationDays,
      amount: amount,
      isTrial: isTrial,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    _snack(
      err ?? (isTrial ? 'Free trial activated.' : 'Subscribed successfully.'),
    );

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final plans = [
      SubscriptionPlan(
        planId: 'p7',
        name: '7 Days',
        durationDays: 7,
        price: 1.99,
      ),
      SubscriptionPlan(
        planId: 'p30',
        name: '30 Days',
        durationDays: 30,
        price: 5.99,
      ),
    ];

    final auth = context.read<AuthServiceFS>();

    return FutureBuilder(
      future: auth.currentCustomer(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final customer = snap.data;
        if (customer == null) {
          return const Center(child: Text('Not logged in'));
        }

        final until = customer.premiumUntil;
        final active = customer.premiumActive == true;
        final fmt = DateFormat('d MMM yyyy, HH:mm');

        final trialEligible = (customer.trialUsed == false && !active);

        // Fixed "right-side lane" width, keeps all rows aligned even when
        // some cards do not have a trailing widget.
        const double kTrailLaneW = 140;

        Widget trailLane({Widget? child}) {
          return SizedBox(
            width: kTrailLaneW,
            child: Align(
              alignment: Alignment.centerRight,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // ===== STATUS CARD =====
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        active ? Icons.workspace_premium : Icons.person,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          active ? 'Fast Queue active' : 'Standard user',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      trailLane(
                        child: active
                            ? const Icon(Icons.verified, size: 20)
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          until == null
                              ? 'Expiry: -'
                              : 'Expiry: ${fmt.format(until)}',
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ),
                    ],
                  ),
                  if (trialEligible) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'You have a free 3-day trial available.',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ===== TRIAL CARD =====
            if (trialEligible)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(Icons.card_giftcard),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Free trial (3 days)',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        trailLane(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Free',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Try Fast Queue once. Applies only to food orders.',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      text: _loading ? 'Starting...' : 'Start free trial',
                      icon: Icons.play_circle,
                      onPressed: _loading
                          ? null
                          : () => _purchase(
                              customerId: customer.uid,
                              title: 'Start free trial...',
                              planLabel: 'Fast Queue trial (3 days)',
                              priceLabel: 'Free',
                              description:
                                  'Skip the queue for unstarted orders.',
                              durationDays: SubscriptionServiceFS.freeTrialDays,
                              amount: 0.0,
                              isTrial: true,
                            ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 12),

            // ===== PLANS HEADER =====
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Plans',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 6),

            // ===== PLAN CARDS =====
            ...plans.map((p) {
              final base = p.price;

              return AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(Icons.workspace_premium),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        trailLane(
                          child: Text(
                            'S\$${base.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Skip the queue for unstarted orders.',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      text: _loading ? 'Processing...' : 'Subscribe',
                      icon: Icons.shopping_bag,
                      onPressed: _loading
                          ? null
                          : () => _purchase(
                              customerId: customer.uid,
                              title: 'Confirm Fast Queue purchase',
                              planLabel: 'Fast Queue (${p.durationDays} days)',
                              priceLabel: 'S\$${base.toStringAsFixed(2)}',
                              description:
                                  'Skip the queue for unstarted orders.',
                              durationDays: p.durationDays,
                              amount: base,
                              isTrial: false,
                            ),
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}
