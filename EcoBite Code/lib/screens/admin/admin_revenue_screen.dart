import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../repos/firestore/firestore_subscription_repo.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/section_header.dart';

enum RevenueFilter { all, purchases, discounts, trials }

class AdminRevenueScreen extends StatefulWidget {
  const AdminRevenueScreen({super.key});

  @override
  State<AdminRevenueScreen> createState() => _AdminRevenueScreenState();
}

class _AdminRevenueScreenState extends State<AdminRevenueScreen> {
  int _tick = 0;
  RevenueFilter _filter = RevenueFilter.all;

  void _refresh() => setState(() => _tick++);

  bool _matchesFilter(String reason) {
    switch (_filter) {
      case RevenueFilter.all:
        return true;
      case RevenueFilter.purchases:
        return reason == 'subscription_purchase';
      case RevenueFilter.discounts:
        return reason == 'first_purchase_discount';
      case RevenueFilter.trials:
        return reason == 'trial';
    }
  }

  String _filterLabel(RevenueFilter f) {
    switch (f) {
      case RevenueFilter.all:
        return 'All';
      case RevenueFilter.purchases:
        return 'Sales';
      case RevenueFilter.discounts:
        return 'Offers';
      case RevenueFilter.trials:
        return 'Trials';
    }
  }

  IconData _reasonIcon(String reason) {
    switch (reason) {
      case 'subscription_purchase':
        return Icons.payments;
      case 'first_purchase_discount':
        return Icons.local_offer;
      case 'trial':
        return Icons.card_giftcard;
      default:
        return Icons.receipt_long;
    }
  }

  String _reasonTitle(String reason) {
    switch (reason) {
      case 'subscription_purchase':
        return 'Fast Queue purchase';
      case 'first_purchase_discount':
        return 'First purchase discount';
      case 'trial':
        return 'Free trial';
      default:
        return reason;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subs = context.read<FirestoreSubscriptionRepo>();
    final scheme = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Revenue',
      subtitle: 'Fast Queue transactions and deductions',
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
      child: FutureBuilder(
        key: ValueKey(_tick),
        future: Future.wait([
          subs.totalRevenue(),
          subs.totalsByReason(),
          subs.recentTx(limit: 200),
        ]),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snap.data as List;
          final total = (data[0] as double?) ?? 0.0;
          final totals = (data[1] as Map<String, double>?) ?? {};
          final txs = (data[2] as List).cast<Map<String, dynamic>>();

          final purchaseTotal = totals['subscription_purchase'] ?? 0.0;
          final discountTotal =
              totals['first_purchase_discount'] ?? 0.0; // negative
          final trialTotal = totals['trial'] ?? 0.0;

          final filtered = txs.where((t) {
            final reason = (t['reason'] ?? 'unknown').toString();
            return _matchesFilter(reason);
          }).toList();

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const SectionHeader(title: 'Overview'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Net revenue',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'S\$${total.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: total >= 0 ? scheme.primary : scheme.error,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _miniStat(
                            label: 'Sales',
                            value: purchaseTotal,
                            icon: Icons.payments,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _miniStat(
                            label: 'Offers',
                            value: discountTotal,
                            icon: Icons.local_offer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _miniStat(
                            label: 'Trials',
                            value: trialTotal,
                            icon: Icons.card_giftcard,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SectionHeader(title: 'Filter'),
              AppCard(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: RevenueFilter.values.map((f) {
                    return ChoiceChip(
                      label: Text(_filterLabel(f)),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    );
                  }).toList(),
                ),
              ),

              SectionHeader(
                title: 'Transactions (${filtered.length})',
                trailing: Text(
                  'Latest 200',
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),

              if (filtered.isEmpty)
                const AppCard(child: Text('No transactions match this filter.'))
              else
                ...filtered.map((t) {
                  final reason = (t['reason'] ?? 'unknown').toString();
                  final customerId = (t['customerId'] ?? '-').toString();
                  final amount = (t['amount'] ?? 0).toDouble();
                  final days = (t['durationDays'] ?? 0) as int;

                  final metaRaw = t['meta'];
                  final meta = (metaRaw is Map)
                      ? Map<String, dynamic>.from(metaRaw)
                      : <String, dynamic>{};

                  final createdAt = t['createdAt'];
                  String when = '-';
                  if (createdAt is Timestamp) {
                    final dt = createdAt.toDate();
                    final two = (int v) => v.toString().padLeft(2, '0');
                    when =
                        '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
                  }

                  final isNegative = amount < 0;
                  final amtText =
                      (isNegative ? '-S\$' : 'S\$') +
                      amount.abs().toStringAsFixed(2);

                  return AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          _reasonIcon(reason),
                          color: isNegative ? scheme.error : scheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _reasonTitle(reason),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Customer: $customerId',
                                style: TextStyle(
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Time: $when',
                                style: TextStyle(
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              if (days > 0) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Duration: $days days',
                                  style: TextStyle(
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                              if (meta.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _metaLine(meta),
                                  style: TextStyle(
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          amtText,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: isNegative ? scheme.error : scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _miniStat({
    required String label,
    required double value,
    required IconData icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final neg = value < 0;
    final text = (neg ? '-S\$' : 'S\$') + value.abs().toStringAsFixed(2);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black12.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: neg ? scheme.error : scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: neg ? scheme.error : scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _metaLine(Map<String, dynamic> meta) {
    // Keep it readable, not too long
    final parts = <String>[];

    if (meta.containsKey('planDays'))
      parts.add('Plan: ${meta['planDays']} days');
    if (meta.containsKey('trialDays'))
      parts.add('Trial: ${meta['trialDays']} days');
    if (meta.containsKey('baseAmount'))
      parts.add(
        'Base: S\$${(meta['baseAmount'] as num).toDouble().toStringAsFixed(2)}',
      );
    if (meta.containsKey('discountAmount'))
      parts.add(
        'Discount: S\$${(meta['discountAmount'] as num).toDouble().toStringAsFixed(2)}',
      );
    if (meta.containsKey('rate'))
      parts.add(
        'Rate: ${((meta['rate'] as num).toDouble() * 100).toStringAsFixed(0)}%',
      );

    if (parts.isEmpty) {
      // fallback: show up to 2 keys
      final keys = meta.keys.take(2).toList();
      for (final k in keys) {
        parts.add('$k: ${meta[k]}');
      }
    }

    return parts.join(' - ');
  }
}
