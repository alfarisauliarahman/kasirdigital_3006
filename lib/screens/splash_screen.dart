import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Auth bootstrap splash screen matching Figma `00 Splash (AuthGate)`.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Kasir Digital 3006',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleScreen(colors.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'Memeriksa sesi Firebase...',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMain(colors.textSecondary),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: colors.accentPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
