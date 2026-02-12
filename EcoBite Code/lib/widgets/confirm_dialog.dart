import 'package:flutter/material.dart';

Future<bool?> showConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
  Color? confirmColor,
  IconData icon = Icons.help_outline,
  Color? iconColor,
}) {
  final scheme = Theme.of(context).colorScheme;
  final ic = iconColor ?? scheme.primary;

  return showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: scheme.surface,
        title: Row(
          children: [
            Icon(icon, color: ic),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content:
            content ??
            (message == null
                ? null
                : Text(message, style: const TextStyle(color: Colors.black87))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelText, style: TextStyle(color: scheme.onSurface)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor ?? scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmText),
          ),
        ],
      );
    },
  );
}

/// Convenience for destructive confirms (red button + warning icon)
Future<bool?> showDangerConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  String confirmText = 'Delete',
  String cancelText = 'Cancel',
}) {
  final scheme = Theme.of(context).colorScheme;
  return showConfirmDialog(
    context: context,
    title: title,
    message: message,
    content: content,
    confirmText: confirmText,
    cancelText: cancelText,
    confirmColor: scheme.error,
    icon: Icons.warning_amber_rounded,
    iconColor: scheme.error,
  );
}

Future<bool?> showFastQueuePurchaseDialog({
  required BuildContext context,
  required String title,
  required String planLabel,
  required String priceLabel,
  required String description,
  bool isTrial = false,
}) {
  final scheme = Theme.of(context).colorScheme;

  return showConfirmDialog(
    context: context,
    title: title,
    icon: Icons.workspace_premium,
    confirmText: isTrial ? 'Start trial' : 'Confirm purchase',
    cancelText: 'Cancel',
    confirmColor: scheme.primary,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          planLabel,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        const SizedBox(height: 6),
        Text(
          priceLabel,
          style: TextStyle(fontWeight: FontWeight.w900, color: scheme.primary),
        ),
        const SizedBox(height: 10),
        Text(description, style: const TextStyle(color: Colors.black87)),
        const SizedBox(height: 10),
        Text(
          isTrial
              ? 'Trial is one time only. If you buy a plan first, the trial will be removed.'
              : 'This purchase applies to Fast Queue only.',
          style: const TextStyle(color: Colors.black54),
        ),
      ],
    ),
  );
}
