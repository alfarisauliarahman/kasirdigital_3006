import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared bordered search & barcode scan bar used on [KasirScreen] and [KatalogScreen].
class PosSearchField extends StatelessWidget {
  const PosSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    this.onScanPressed,
    this.scanButtonKey,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback? onScanPressed;
  final Key? scanButtonKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        Widget? suffix;
        if (hasText && onScanPressed != null) {
          suffix = Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ),
                _ScanChipButton(
                  key: scanButtonKey,
                  onPressed: onScanPressed!,
                ),
              ],
            ),
          );
        } else if (hasText) {
          suffix = IconButton(
            tooltip: 'Hapus pencarian',
            onPressed: onClear,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: colors.textSecondary,
            ),
          );
        } else if (onScanPressed != null) {
          suffix = Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _ScanChipButton(
              key: scanButtonKey,
              onPressed: onScanPressed!,
            ),
          );
        }

        return TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: AppTextStyles.bodyMain(colors.textPrimary),
          decoration: InputDecoration(
            filled: true,
            fillColor: colors.surface,
            hintText: hintText,
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 20,
              color: colors.textSecondary,
            ),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(
              minHeight: 40,
              minWidth: 44,
            ),
          ),
        );
      },
    );
  }
}

class _ScanChipButton extends StatelessWidget {
  const _ScanChipButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Tooltip(
      message: 'Scan Barcode',
      child: Material(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 16,
                    color: colors.accentTintText,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Scan',
                    style: AppTextStyles.captionMeta(
                      colors.accentTintText,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
