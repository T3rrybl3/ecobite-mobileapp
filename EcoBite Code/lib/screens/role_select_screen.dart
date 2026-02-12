import 'package:flutter/material.dart';

import '../app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_header.dart';

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    const chevronW = 28.0;
    const chevronH = 28.0;

    Widget chevron() => SizedBox(
      width: chevronW,
      height: chevronH,
      child: Center(
        child: Icon(
          Icons.chevron_right,
          size: 22,
          color: cs.onSurface.withValues(alpha: 0.55),
        ),
      ),
    );

    Widget iconCircle(IconData icon) => CircleAvatar(
      radius: 22,
      backgroundColor: cs.primary.withValues(alpha: 0.12),
      child: Icon(icon, color: cs.primary),
    );

    Widget roleTile({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return AppCard(
        outlined: true,
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            iconCircle(icon),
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
            chevron(),
          ],
        ),
      );
    }

    return AppScaffold(
      title: 'EcoBite',
      subtitle: 'Fast queue, surplus deals, less waste',
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const SizedBox(height: 12),

          // APP LOGO
          Center(
            child: Column(
              children: [
                Image.asset(
                  'assets/imgs/ecobite_logo.png',
                  height: 90,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),

          // Welcome panel (non-clickable, surfaceVariant like your filters panel)
          AppCard(
            padding: const EdgeInsets.all(14),
            backgroundColor: cs.surfaceVariant,
            borderColor: Colors.transparent,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: cs.primary.withValues(alpha: 0.12),
                  child: Icon(Icons.eco, color: cs.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Welcome',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Order smarter, skip queues with Fast Queue, and catch surplus discounts near closing.',
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.60),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SectionHeader(title: 'Continue as'),

          roleTile(
            icon: Icons.person,
            title: 'Customer',
            subtitle: 'Browse stalls, order, reorder, collect with a code',
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.login,
              arguments: RouteArgsLogin(isVendor: false),
            ),
          ),

          roleTile(
            icon: Icons.store,
            title: 'Vendor',
            subtitle: 'Manage queue, mark ready, verify codes, surplus deals',
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.login,
              arguments: RouteArgsLogin(isVendor: true),
            ),
          ),

          const SectionHeader(title: 'Admin'),

          roleTile(
            icon: Icons.admin_panel_settings,
            title: 'Admin',
            subtitle: 'Manage stalls and vendors, view subscription revenue',
            onTap: () => Navigator.pushNamed(context, AppRoutes.adminLogin),
          ),

          const SectionHeader(title: 'New here...'),

          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Create a customer account',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign up to order, track your orders, and use Fast Queue subscriptions.',
                  style: TextStyle(color: cs.onSurface.withValues(alpha: 0.60)),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  text: 'Create Customer Account',
                  icon: Icons.person_add,
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.customerSignUp),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
