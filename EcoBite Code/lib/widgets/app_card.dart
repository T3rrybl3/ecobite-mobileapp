import 'package:flutter/material.dart';
import '../ui/app_styles.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;

  /// NEW: visually emphasise tappable cards
  final bool outlined;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.backgroundColor,
    this.borderColor,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);

    final card = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? Theme.of(context).colorScheme.surface,
        borderRadius: radius,
        boxShadow: onTap != null ? AppShadows.soft : const [],
        border: Border.all(
          color:
              borderColor ??
              (outlined && onTap != null
                  ? Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.45)
                  : Colors.black12.withValues(alpha: 0.06)),
          width: outlined && onTap != null ? 1.2 : 1,
        ),
      ),
      padding: padding,
      child: child,
    );

    // Non-interactive card
    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: card,
      );
    }

    // Interactive card with ripple
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: radius, onTap: onTap, child: card),
      ),
    );
  }
}
