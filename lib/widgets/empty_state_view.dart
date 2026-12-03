import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Centered empty/error/loading state block with circular emblem and optional CTA.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.isError = false,
    this.isLoading = false,
    this.actionLabel,
    this.onAction,
    this.usePrimaryAction = true,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool isError;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool usePrimaryAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final emblemSize = isLoading ? 52.0 : 64.0;
    final emblemBg = isError
        ? colors.surface
        : (isLoading ? colors.accentTint : colors.subtle);
    final emblemFg = isError
        ? colors.danger
        : (isLoading ? colors.accentTintText : colors.textSecondary);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: emblemSize,
              height: emblemSize,
              decoration: BoxDecoration(
                color: emblemBg,
                shape: BoxShape.circle,
                border: isError ? Border.all(color: colors.danger) : null,
              ),
              alignment: Alignment.center,
              child: isLoading
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: emblemFg,
                      ),
                    )
                  : Icon(icon, size: 30, color: emblemFg),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleCard(
                isError ? colors.danger : colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMain(
                colors.textSecondary,
                weight: FontWeight.w400,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              if (usePrimaryAction)
                FilledButton(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: Text(actionLabel!),
                )
              else
                OutlinedButton(
                  onPressed: onAction,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.accentPrimary,
                  ),
                  child: Text(actionLabel!),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
