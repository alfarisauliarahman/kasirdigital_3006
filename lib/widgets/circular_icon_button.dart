import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Full-circle 44x44px back button aligned with Figma `Back Header`.
class CircularBackButton extends StatelessWidget {
  const CircularBackButton({
    super.key,
    this.onPressed,
    this.tooltip = 'Kembali',
  });

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final handler = onPressed ?? () => Navigator.of(context).maybePop();
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: colors.surface,
          shape: CircleBorder(side: BorderSide(color: colors.borderDefault)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: handler,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 44x44dp tap target wrapping a crisp 36x36px circular visual icon button.
class CircularQuickActionButton extends StatelessWidget {
  const CircularQuickActionButton({
    super.key,
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 20,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final String tooltip;
  final VoidCallback? onPressed;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: isEnabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Opacity(
                  opacity: isEnabled ? 1.0 : 0.45,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(icon, size: iconSize, color: iconColor),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
