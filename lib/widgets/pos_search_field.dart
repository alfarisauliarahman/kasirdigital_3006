import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared bordered search bar used on [KasirScreen] and [KatalogScreen].
class PosSearchField extends StatelessWidget {
  const PosSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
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
            suffixIcon: hasText
                ? IconButton(
                    tooltip: 'Hapus pencarian',
                    onPressed: onClear,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                  )
                : null,
          ),
        );
      },
    );
  }
}
