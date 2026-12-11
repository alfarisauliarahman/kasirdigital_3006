import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_session.dart';
import '../providers/settings_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/responsive_center.dart';

/// Profile, store name, theme mode & logout tab matching Figma `07` and `07b`.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _storeNameController;
  String? _lastSyncedStoreName;

  @override
  void initState() {
    super.initState();
    final initial = context.read<SettingsProvider>().storeName;
    _lastSyncedStoreName = initial;
    _storeNameController = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    super.dispose();
  }

  Future<void> _saveStoreName() async {
    FocusScope.of(context).unfocus();
    final settings = context.read<SettingsProvider>();
    await settings.setStoreName(_storeNameController.text);
    if (!mounted) return;
    _lastSyncedStoreName = settings.storeName;
    _storeNameController.text = settings.storeName;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Nama toko disimpan.')));
  }

  Future<void> _confirmLogout() async {
    final colors = context.appColors;
    final emailLabel = context.read<UserSession>().email ?? 'akun aktif';
    final authService = context.read<AuthService>();
    final rootNavigator = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colors.borderDefault),
          ),
          title: Text(
            'Keluar dari akun ini?',
            style: AppTextStyles.titleCard(colors.textPrimary),
          ),
          content: Text(
            'Data barang toko dan riwayat transaksi lokal milik $emailLabel tetap aman tersimpan di perangkat ini.',
            style: AppTextStyles.bodyMain(
              colors.textSecondary,
              weight: FontWeight.w400,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('settings_confirm_logout_button'),
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.danger,
                      foregroundColor: colors.onDanger,
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Keluar'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    rootNavigator.popUntil((route) => route.isFirst);
    await authService.signOut();
  }

  String _initialsFromEmail(String? email) {
    final clean = (email ?? '').trim();
    if (clean.isEmpty) return 'KD';
    final local = clean.split('@').first.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (local.length >= 2) {
      return local.substring(0, 2).toUpperCase();
    }
    if (local.length == 1) {
      return local.toUpperCase();
    }
    return 'KD';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final session = context.watch<UserSession>();
    final settings = context.watch<SettingsProvider>();

    if (_lastSyncedStoreName != settings.storeName) {
      _lastSyncedStoreName = settings.storeName;
      _storeNameController.text = settings.storeName;
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: ResponsiveCenter(
            maxWidth: 680,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Profil dan Pengaturan',
                style: AppTextStyles.titleScreen(colors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                'Preferensi lokal disimpan di SharedPreferences',
                style: AppTextStyles.captionMeta(colors.textSecondary),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: colors.accentTint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _initialsFromEmail(session.email),
                        style: AppTextStyles.titleCard(colors.accentTintText),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.email ?? 'Pengguna Aktif',
                            style: AppTextStyles.titleCard(colors.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Firebase UID terisolasi lokal',
                            style: AppTextStyles.captionMeta(
                              colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Nama Toko di Struk',
                      style: AppTextStyles.bodyMain(
                        colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('settings_store_name_field'),
                            controller: _storeNameController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _saveStoreName(),
                            decoration: InputDecoration(
                              hintText: 'Nama toko Anda',
                              prefixIcon: Icon(
                                Icons.storefront_rounded,
                                size: 18,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          key: const ValueKey('settings_save_store_button'),
                          onPressed: _saveStoreName,
                          child: const Text('Simpan'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tema Tampilan',
                      style: AppTextStyles.bodyMain(
                        colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _ThemeChoiceButton(
                          label: 'Sistem',
                          selected: settings.themeMode == ThemeMode.system,
                          onTap: () => settings.setThemeMode(ThemeMode.system),
                        ),
                        const SizedBox(width: 6),
                        _ThemeChoiceButton(
                          label: 'Terang',
                          selected: settings.themeMode == ThemeMode.light,
                          onTap: () => settings.setThemeMode(ThemeMode.light),
                        ),
                        const SizedBox(width: 6),
                        _ThemeChoiceButton(
                          label: 'Gelap',
                          selected: settings.themeMode == ThemeMode.dark,
                          onTap: () => settings.setThemeMode(ThemeMode.dark),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const ReceiptDashedDivider(),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const ValueKey('settings_logout_button'),
                onPressed: _confirmLogout,
                icon: Icon(Icons.logout_rounded, size: 18, color: colors.danger),
                label: const Text('Keluar Akun'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.danger,
                  side: BorderSide(color: colors.danger),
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

class _ThemeChoiceButton extends StatelessWidget {
  const _ThemeChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: Material(
        color: selected ? colors.accentPrimary : colors.subtle,
        borderRadius: BorderRadius.circular(AppRadii.control),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: AppTextStyles.bodyMain(
                  selected ? colors.onAccent : colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
