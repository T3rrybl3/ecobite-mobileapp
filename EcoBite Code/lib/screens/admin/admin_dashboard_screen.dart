import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/stall.dart';
import '../../repos/firestore/firestore_subscription_repo.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../repos/firestore/firestore_vendor_repo.dart';
import '../../services_fs/auth_service_fs.dart';
import '../../state/session_state.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/section_header.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _tick = 0;
  void _refresh() => setState(() => _tick++);

  Future<int> _allVendorsCount(FirestoreVendorRepo repo) async {
    final q = await repo.db.collection('vendors').get();
    return q.docs.length;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthServiceFS>();
    final session = context.read<SessionState>();

    final subs = context.read<FirestoreSubscriptionRepo>();
    final stallRepo = context.read<FirestoreStallRepo>();
    final vendorRepo = context.read<FirestoreVendorRepo>();

    final cs = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Admin',
      subtitle: 'Manage stalls, vendors, and subscription revenue',
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
        IconButton(
          onPressed: () async {
            final ok = await showConfirmDialog(
              context: context,
              title: 'Log out',
              message: 'Are you sure you want to log out of EcoBite...',
              confirmText: 'Log out',
              icon: Icons.logout,
            );
            if (ok != true) return;

            auth.logout();
            if (!context.mounted) return;

            Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.roleSelect,
              (_) => false,
            );
          },
          icon: const Icon(Icons.logout),
          tooltip: 'Logout',
        ),
      ],
      child: FutureBuilder<List<Object?>>(
        key: ValueKey(_tick),
        future: Future.wait([
          subs.totalRevenue(),
          stallRepo.allStalls(),
          _allVendorsCount(vendorRepo),
          stallRepo.pendingHalalRequests(),
        ]),
        builder: (context, snap) {
          final loading = !snap.hasData;

          double revenue = 0;
          int stallCount = 0;
          int vendorCount = 0;
          List<Stall> pending = const [];

          if (!loading) {
            final data = snap.data!;
            revenue = (data[0] as double?) ?? 0;
            stallCount = (data[1] as List).length;
            vendorCount = (data[2] as int?) ?? 0;
            pending = (data[3] as List).cast<Stall>();
          }

          final pendingCount = pending.length;

          Widget panel({required Widget child}) {
            return AppCard(
              padding: const EdgeInsets.all(14),
              backgroundColor: cs.surfaceVariant,
              borderColor: Colors.transparent,
              child: child,
            );
          }

          Widget navRow({
            required IconData icon,
            required String title,
            required String subtitle,
            required VoidCallback onTap,
          }) {
            // keep chevron alignment stable and the card clearly tappable
            return AppCard(
              outlined: true,
              onTap: onTap,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(icon, color: cs.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.60),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 26,
                    child: Icon(
                      Icons.chevron_right,
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const SectionHeader(title: 'Overview'),

              panel(
                child: Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings,
                      size: 28,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'EcoBite Admin Console',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            loading
                                ? 'Loading system stats...'
                                : '$stallCount stalls - $vendorCount vendors',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.60),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (loading)
                      const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(Icons.check_circle, size: 20, color: cs.primary),
                  ],
                ),
              ),

              panel(
                child: Row(
                  children: [
                    Icon(Icons.payments, size: 28, color: cs.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fast Queue revenue',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Subscription revenue only',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.60),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      loading
                          ? 'Loading...'
                          : 'S\$${revenue.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),

              const SectionHeader(title: 'Notifications'),

              panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(Icons.verified, size: 28, color: cs.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            loading
                                ? 'Halal requests'
                                : (pendingCount == 0
                                      ? 'No halal requests'
                                      : 'Halal requests ($pendingCount)'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (!loading && pendingCount > 0)
                          BadgePill(
                            text: '$pendingCount',
                            icon: Icons.notifications_active,
                            bg: Colors.orange.withValues(alpha: 0.16),
                            fg: Colors.orange.shade900,
                          ),
                      ],
                    ),
                    if (loading) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Loading requests...',
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.60),
                        ),
                      ),
                    ] else if (pendingCount == 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        'No pending halal certification requests.',
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.60),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      ...pending.map(
                        (s) => _pendingHalalTile(
                          context: context,
                          stallRepo: stallRepo,
                          session: session,
                          stall: s,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SectionHeader(title: 'Management'),

              navRow(
                icon: Icons.store,
                title: 'Manage stalls',
                subtitle: 'Create, edit hours, and control ordering rules',
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.adminManageStalls,
                ).then((_) => _refresh()),
              ),

              navRow(
                icon: Icons.people,
                title: 'Manage vendors',
                subtitle: 'Add vendors and assign stalls',
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.adminManageVendors,
                ).then((_) => _refresh()),
              ),

              navRow(
                icon: Icons.bar_chart,
                title: 'Revenue',
                subtitle: 'View purchases, trials, and discounts',
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.adminRevenue,
                ).then((_) => _refresh()),
              ),

              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }

  Widget _pendingHalalTile({
    required BuildContext context,
    required FirestoreStallRepo stallRepo,
    required SessionState session,
    required Stall stall,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.onSurface.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${stall.name} (${stall.stallId})',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            stall.location,
            style: TextStyle(color: cs.onSurface.withValues(alpha: 0.60)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showConfirmDialog(
                      context: context,
                      title: 'Decline halal request',
                      message: 'Decline halal request for "${stall.name}"...',
                      confirmText: 'Decline',
                      icon: Icons.block,
                      confirmColor: cs.error,
                    );
                    if (ok != true) return;

                    await stallRepo.declineHalal(
                      stallId: stall.stallId,
                      adminId: session.uid ?? 'admin_001',
                    );

                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Declined ${stall.name}.')),
                    );

                    setState(() {});
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final ok = await showConfirmDialog(
                      context: context,
                      title: 'Approve halal request',
                      message: 'Approve halal request for "${stall.name}"...',
                      confirmText: 'Approve',
                      icon: Icons.verified,
                    );
                    if (ok != true) return;

                    await stallRepo.approveHalal(
                      stallId: stall.stallId,
                      adminId: session.uid ?? 'admin_001',
                    );

                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Approved ${stall.name}.')),
                    );

                    setState(() {});
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
