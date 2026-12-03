import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Network product photo thumbnail with graceful loading, offline error fallback,
/// and optional shared-element [Hero] transition.
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail({
    super.key,
    required this.imageUrl,
    this.width,
    this.height = 104,
    this.borderRadius = 10,
    this.iconSize = 28,
    this.heroTag,
    this.fit = BoxFit.contain,
  });

  final String? imageUrl;
  final double? width;
  final double height;
  final double borderRadius;
  final double iconSize;
  final String? heroTag;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cleanUrl = imageUrl?.trim();
    final hasUrl = cleanUrl != null && cleanUrl.isNotEmpty;

    final Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: hasUrl
          ? Container(
              width: width,
              height: height,
              color: Colors.white,
              padding: const EdgeInsets.all(4),
              child: Image.network(
                cleanUrl,
                fit: fit,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _buildPlaceholder(colors, showSpinner: true);
                },
                errorBuilder: (context, error, stackTrace) {
                  return _buildPlaceholder(colors, showSpinner: false);
                },
              ),
            )
          : _buildPlaceholder(colors, showSpinner: false),
    );

    if (heroTag == null || heroTag!.isEmpty) {
      return content;
    }
    return Hero(tag: heroTag!, child: content);
  }

  Widget _buildPlaceholder(AppColors colors, {required bool showSpinner}) {
    final showCaption = height >= 84 && !showSpinner;
    return Container(
      width: width,
      height: height,
      color: colors.subtle,
      alignment: Alignment.center,
      child: showSpinner
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.accentPrimary,
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inventory_2_rounded,
                  size: iconSize,
                  color: colors.textSecondary,
                ),
                if (showCaption) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Tanpa foto',
                    style: AppTextStyles.captionMeta(colors.textSecondary),
                  ),
                ],
              ],
            ),
    );
  }
}
