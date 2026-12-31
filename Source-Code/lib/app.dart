import 'package:material_ui/material_ui.dart';

import 'core/responsive.dart';
import 'screens/account_screen.dart';
import 'screens/calculator_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/history_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/register_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

class RainWaterApp extends StatefulWidget {
  const RainWaterApp({super.key, this.skipIntro = false});

  /// Allows tests or direct launches to bypass splash, onboarding, and auth.
  final bool skipIntro;

  @override
  State<RainWaterApp> createState() => _RainWaterAppState();
}

enum _AppFlow { splash, onboarding, login, register, home, account }

class _RainWaterAppState extends State<RainWaterApp> {
  final ThemeMode _themeMode = ThemeMode.system;
  final AuthService _authService = AuthService();
  int _selectedIndex = 0;
  late _AppFlow _flow;
  AuthUser? _currentUser;

  @override
  void initState() {
    super.initState();
    _flow = widget.skipIntro ? _AppFlow.home : _AppFlow.splash;
    if (!widget.skipIntro) {
      _restoreSession();
    }
  }

  Future<void> _restoreSession() async {
    final user = await _authService.currentUser();
    if (mounted) {
      setState(() => _currentUser = user);
    }
  }

  void _handleSplashFinished() {
    setState(() {
      _flow = _currentUser != null ? _AppFlow.home : _AppFlow.onboarding;
    });
  }

  void _handleAuthenticated(AuthUser user) {
    setState(() {
      _currentUser = user;
      _selectedIndex = 0;
      _flow = _AppFlow.home;
    });
  }

  Future<void> _handleLogout() async {
    await _authService.logout();
    if (!mounted) return;
    setState(() {
      _currentUser = null;
      _selectedIndex = 0;
      _flow = _AppFlow.login;
    });
  }

  static const _destinations = [
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      label: 'Home',
    ),
    (
      icon: Icons.calculate_outlined,
      selectedIcon: Icons.calculate,
      label: 'Calculate',
    ),
    (
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
      label: 'History',
    ),
    (
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book,
      label: 'Guide',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardScreen(
        onCalculate: () => setState(() => _selectedIndex = 1),
        onStartListening: () => setState(() => _selectedIndex = 1),
        onOpenAccount: _currentUser == null ? null : () => setState(() => _flow = _AppFlow.account),
        onOpenProfile: _currentUser == null ? null : () => setState(() => _flow = _AppFlow.account),
        userName: _currentUser?.name,
      ),
      const CalculatorScreen(),
      const HistoryScreen(),
      const GuideScreen(),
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
      _AppFlow.account => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() => _flow = _AppFlow.home),
            ),
            title: const Text('Account'),
          ),
          body: _currentUser == null
              ? const SizedBox.shrink()
              : AccountScreen(
                  user: _currentUser!,
                  onLogout: _handleLogout,
                  showAppBar: false,
                ),
        ),
      _AppFlow.home => _AppShell(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) => setState(() => _selectedIndex = index),
          destinations: _destinations,
          pages: pages,
        ),
    };

    return MaterialApp(
      title: 'HearMore',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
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
