import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'models/user_session.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/history_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/store_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/catalog_api_service.dart';
import 'services/database_service.dart';
import 'services/preferences_service.dart';
import 'theme/app_theme.dart';

/// Root Kasir Digital 3006 application supporting dependency injection for tests.
class KasirDigitalApp extends StatefulWidget {
  const KasirDigitalApp({
    super.key,
    this.authService,
    this.catalogApi,
    this.database,
    this.preferencesStore,
  });

  final AuthService? authService;
  final CatalogApi? catalogApi;
  final LocalDatabaseRepository? database;
  final PreferencesStore? preferencesStore;

  @override
  State<KasirDigitalApp> createState() => _KasirDigitalAppState();
}

class _KasirDigitalAppState extends State<KasirDigitalApp> {
  http.Client? _ownedHttpClient;
  SqfliteDatabaseService? _ownedDatabase;

  late final AuthService _authService;
  late final CatalogApi _catalogApi;
  late final LocalDatabaseRepository _database;
  late final PreferencesStore _preferencesStore;
  late final SettingsProvider _settingsProvider;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? FirebaseAuthService();
    if (widget.catalogApi != null) {
      _catalogApi = widget.catalogApi!;
    } else {
      _ownedHttpClient = http.Client();
      _catalogApi = HttpCatalogApiService(
        client: _ownedHttpClient!,
        baseUrl: AppConfig.apiBaseUrl,
      );
    }
    if (widget.database != null) {
      _database = widget.database!;
    } else {
      _ownedDatabase = SqfliteDatabaseService();
      _database = _ownedDatabase!;
    }
    _preferencesStore = widget.preferencesStore ?? SharedPreferencesStore();
    _settingsProvider = SettingsProvider(_preferencesStore)..load();
  }

  @override
  void dispose() {
    _settingsProvider.dispose();
    _ownedHttpClient?.close();
    _ownedDatabase?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: _authService),
        Provider<CatalogApi>.value(value: _catalogApi),
        Provider<LocalDatabaseRepository>.value(value: _database),
        Provider<PreferencesStore>.value(value: _preferencesStore),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: _settingsProvider,
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: 'Kasir Digital 3006',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            home: _AuthGate(authService: _authService),
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.authService});

  final AuthService authService;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late Stream<UserSession?> _authStream;

  @override
  void initState() {
    super.initState();
    _authStream = widget.authService.authStateChanges();
  }

  @override
  void didUpdateWidget(covariant _AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      _authStream = widget.authService.authStateChanges();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserSession?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        final session = snapshot.data;
        if (session == null) {
          return const LoginScreen();
        }
        return KeyedSubtree(
          key: ValueKey(session.uid),
          child: _AuthenticatedScope(session: session),
        );
      },
    );
  }
}

class _AuthenticatedScope extends StatefulWidget {
  const _AuthenticatedScope({required this.session});

  final UserSession session;

  @override
  State<_AuthenticatedScope> createState() => _AuthenticatedScopeState();
}

class _AuthenticatedScopeState extends State<_AuthenticatedScope> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final HeroController _heroController;

  @override
  void initState() {
    super.initState();
    _heroController = MaterialApp.createMaterialHeroController();
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<LocalDatabaseRepository>();
    final api = context.read<CatalogApi>();

    return MultiProvider(
      providers: [
        Provider<UserSession>.value(value: widget.session),
        ChangeNotifierProvider<StoreProvider>(
          create: (_) =>
              StoreProvider(db: db, ownerUid: widget.session.uid)..load(),
        ),
        ChangeNotifierProvider<CartProvider>(
          create: (_) => CartProvider(db: db, ownerUid: widget.session.uid),
        ),
        ChangeNotifierProvider<HistoryProvider>(
          create: (_) =>
              HistoryProvider(db: db, ownerUid: widget.session.uid)
                ..loadForDate(DateTime.now()),
        ),
        ChangeNotifierProvider<CatalogProvider>(
          create: (_) =>
              CatalogProvider(api, cacheRepository: db)..loadInitial(),
        ),
      ],
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = _navigatorKey.currentState;
          if (nav != null && await nav.maybePop()) {
            return;
          }
          await SystemNavigator.pop();
        },
        child: HeroControllerScope(
          controller: _heroController,
          child: Navigator(
            key: _navigatorKey,
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => const MainShell()),
          ),
        ),
      ),
    );
  }
}
