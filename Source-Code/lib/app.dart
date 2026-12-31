import 'package:material_ui/material_ui.dart';

import 'core/responsive.dart';
import 'screens/account_screen.dart';
import 'screens/crowd_mode_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/hearing_test_screen.dart';
import 'screens/history_screen.dart';
import 'screens/listening_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profiles_screen.dart';
import 'screens/register_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/tv_mode_screen.dart';
import 'services/app_settings_store.dart';
import 'services/auth_service.dart';
import 'services/local_history_store.dart';
import 'services/mode_settings_store.dart';
import 'theme/app_theme.dart';
import 'widgets/app_components.dart';

class RainWaterApp extends StatefulWidget {
  const RainWaterApp({super.key, this.skipIntro = false});

  /// Allows tests or direct launches to bypass splash, onboarding, and auth.
  final bool skipIntro;

  @override
  State<RainWaterApp> createState() => _RainWaterAppState();
}

enum _AppFlow { splash, onboarding, login, register, tvMode, crowdMode, profiles, history, home }

class _RainWaterAppState extends State<RainWaterApp> {
  static const int _homeIndex = 0;
  static const int _listeningIndex = 1;
  static const int _hearingTestIndex = 2;
  static const int _profileIndex = 3;
  static const int _settingsIndex = 4;

  final AuthService _authService = AuthService();
  final ModeSettingsStore _modeSettingsStore = ModeSettingsStore();
  final LocalHistoryStore _historyStore = LocalHistoryStore();
  final AppSettingsStore _appSettingsStore = AppSettingsStore();
  ThemeMode _themeMode = ThemeMode.system;
  bool _largeText = false;
  bool _highContrast = false;
  int _selectedIndex = _homeIndex;
  final List<int> _tabHistory = [_homeIndex];
  String _activeMode = 'Conversation';
  late _AppFlow _flow;
  AuthUser? _currentUser;

  static const _destinations = [
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      label: 'Home',
    ),
    (
      icon: Icons.headset_mic_outlined,
      selectedIcon: Icons.headset_mic,
      label: 'Listening',
    ),
    (
      icon: Icons.hearing_outlined,
      selectedIcon: Icons.hearing,
      label: 'Hearing Test',
    ),
    (
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
    (
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      label: 'Settings',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _flow = widget.skipIntro ? _AppFlow.home : _AppFlow.splash;
    _restoreAccessibility();
    if (!widget.skipIntro) {
      _restoreSession();
    }
  }

  Future<void> _restoreAccessibility() async {
    final settings = await _appSettingsStore.load();
    if (!mounted) return;
    setState(() {
      _largeText = settings.largeText;
      _highContrast = settings.highContrast;
    });
  }

  Future<void> _restoreSession() async {
    final user = await _authService.currentUser();
    if (mounted) {
      setState(() => _currentUser = user);
    }
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _tabHistory.add(index);
    });
  }

  bool get _canNavigateBack => _tabHistory.length > 1;

  void _navigateBack() {
    if (_tabHistory.length <= 1) return;
    setState(() {
      _tabHistory.removeLast();
      _selectedIndex = _tabHistory.last;
    });
  }

  void _handleSplashFinished() {
    setState(() {
      _flow = _currentUser != null ? _AppFlow.home : _AppFlow.onboarding;
    });
  }

  void _handleAuthenticated(AuthUser user) {
    setState(() {
      _currentUser = user;
      _selectedIndex = _homeIndex;
      _tabHistory
        ..clear()
        ..add(_homeIndex);
      _flow = _AppFlow.home;
    });
  }

  Future<void> _handleLogout() async {
    await _authService.logout();
    if (!mounted) return;
    setState(() {
      _currentUser = null;
      _selectedIndex = _homeIndex;
      _tabHistory
        ..clear()
        ..add(_homeIndex);
      _flow = _AppFlow.login;
    });
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? backCallback = _canNavigateBack ? _navigateBack : null;

    final profilePage = _currentUser != null
        ? Scaffold(
            appBar: AppBar(
              leading: backCallback == null
                  ? null
                  : IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: backCallback,
                    ),
              title: const Text('Profile'),
            ),
            body: AccountScreen(
              user: _currentUser!,
              onLogout: _handleLogout,
              showAppBar: false,
            ),
          )
        : Scaffold(
            appBar: AppBar(
              leading: backCallback == null
                  ? null
                  : IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: backCallback,
                    ),
              title: const Text('Profile'),
            ),
            body: ResponsiveContainer(
              maxWidth: 640,
              child: Center(
                child: AppEmptyState(
                  icon: Icons.person_outline_rounded,
                  title: 'Not signed in',
                  message: 'Sign in or create a local profile to manage your account and security.',
                  actionLabel: 'Sign in',
                  onAction: () => setState(() => _flow = _AppFlow.login),
                ),
              ),
            ),
          );

    final pages = <Widget>[
      DashboardScreen(
        onCalculate: () => _selectTab(_listeningIndex),
        onStartListening: () => _selectTab(_listeningIndex),
        onOpenScreening: () => _selectTab(_hearingTestIndex),
        onOpenModes: () => _selectTab(_listeningIndex),
        onOpenTvMode: () => setState(() => _flow = _AppFlow.tvMode),
        onOpenCrowdMode: () => setState(() => _flow = _AppFlow.crowdMode),
        onOpenAudioProfiles: () => setState(() => _flow = _AppFlow.profiles),
        onOpenHistory: () => setState(() => _flow = _AppFlow.history),
        onOpenProfile: () => _selectTab(_profileIndex),
        onOpenSettings: () => _selectTab(_settingsIndex),
        userName: _currentUser?.name,
        activeMode: _activeMode,
      ),
      ListeningScreen(
        onBack: backCallback,
        selectedMode: _activeMode,
        onModeChanged: (mode) => setState(() => _activeMode = mode),
        modeSettingsStore: _modeSettingsStore,
        historyStore: _historyStore,
      ),
      HearingTestScreen(
        onBack: backCallback,
        historyStore: _historyStore,
      ),
      profilePage,
      SettingsScreen(
        themeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
        onBack: backCallback,
        settingsStore: _appSettingsStore,
        onLargeTextChanged: (v) => setState(() => _largeText = v),
        onHighContrastChanged: (v) => setState(() => _highContrast = v),
      ),
    ];

    final Widget currentScreen = switch (_flow) {
      _AppFlow.splash => SplashScreen(onFinished: _handleSplashFinished),
      _AppFlow.onboarding => OnboardingScreen(
          onComplete: () => setState(() => _flow = _AppFlow.login),
        ),
      _AppFlow.login => LoginScreen(
          authService: _authService,
          onAuthenticated: _handleAuthenticated,
          onGoToRegister: () => setState(() => _flow = _AppFlow.register),
        ),
      _AppFlow.register => RegisterScreen(
          authService: _authService,
          onAuthenticated: _handleAuthenticated,
          onGoToLogin: () => setState(() => _flow = _AppFlow.login),
        ),
      _AppFlow.tvMode => TvModeScreen(
          onBack: () => setState(() => _flow = _AppFlow.home),
          onProfileApplied: (profile) => setState(() => _activeMode = 'TV'),
          modeSettingsStore: _modeSettingsStore,
        ),
      _AppFlow.crowdMode => CrowdModeScreen(
          onBack: () => setState(() => _flow = _AppFlow.home),
          onProfileApplied: (profile) => setState(() => _activeMode = 'Crowd'),
          modeSettingsStore: _modeSettingsStore,
        ),
      _AppFlow.profiles => ProfilesScreen(
          onBack: () => setState(() => _flow = _AppFlow.home),
          onProfileSelected: (profile) => setState(() => _activeMode = profile.mode),
        ),
      _AppFlow.history => HistoryScreen(
          onBack: () => setState(() => _flow = _AppFlow.home),
          historyStore: _historyStore,
        ),
      _AppFlow.home => PopScope(
          canPop: !_canNavigateBack,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _canNavigateBack) {
              _navigateBack();
            }
          },
          child: _AppShell(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: _destinations,
            pages: pages,
          ),
        ),
    };

    return MaterialApp(
      title: 'HearMore',
      debugShowCheckedModeBanner: false,
      theme: _highContrast ? AppTheme.highContrastLight : AppTheme.light,
      darkTheme: _highContrast ? AppTheme.highContrastDark : AppTheme.dark,
      themeMode: _themeMode,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final systemScale = media.textScaler.scale(1.0);
        final targetScale = _largeText ? (systemScale < 1.2 ? 1.2 : systemScale) : systemScale;
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(targetScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: currentScreen,
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.pages,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<({IconData icon, IconData selectedIcon, String label})> destinations;
  final List<Widget> pages;

  @override
  Widget build(BuildContext context) {
    final isCompact = Responsive.isCompact(context);
    final body = IndexedStack(index: selectedIndex, children: pages);

    if (isCompact) {
      return Scaffold(
        body: body,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            destinations: [
              for (final item in destinations)
                NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: item.label,
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final item in destinations)
                NavigationRailDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: Text(item.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}
