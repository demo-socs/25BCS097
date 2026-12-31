import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/account_screen.dart';
import 'package:rainwater_calculator/screens/login_screen.dart';
import 'package:rainwater_calculator/screens/register_screen.dart';
import 'package:rainwater_calculator/services/auth_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  group('AuthValidators', () {
    test('validates names, emails, and passwords', () {
      expect(AuthValidators.validateName(''), isNotNull);
      expect(AuthValidators.validateName('A'), isNotNull);
      expect(AuthValidators.validateName('Maya Lin'), isNull);

      expect(AuthValidators.validateEmail('not-an-email'), isNotNull);
      expect(AuthValidators.validateEmail('maya@example.com'), isNull);

      expect(AuthValidators.validateNewPassword('weak'), isNotNull);
      expect(AuthValidators.validateNewPassword('NoSymbol123'), isNotNull);
      expect(AuthValidators.validateNewPassword('Strong!123'), isNull);
      expect(AuthValidators.passwordStrength('Strong!123'), 4);

      expect(AuthValidators.validateConfirmPassword('Mismatch!1', 'Strong!123'), isNotNull);
      expect(AuthValidators.validateConfirmPassword('Strong!123', 'Strong!123'), isNull);
    });
  });

  group('AuthService', () {
    test('registers, authenticates, rate-limits, and logs out safely', () async {
      final service = AuthService(maxFailedAttempts: 3, lockoutDuration: const Duration(seconds: 30));

      final reg = await service.register(
        name: 'Maya Lin',
        email: 'maya@example.com',
        password: 'Strong!123',
        confirmPassword: 'Strong!123',
      );
      expect(reg.success, isTrue);
      expect(reg.user?.email, 'maya@example.com');

      await service.logout();
      expect(await service.currentUser(), isNull);

      final goodLogin = await service.login(
        email: 'maya@example.com',
        password: 'Strong!123',
      );
      expect(goodLogin.success, isTrue);

      await service.logout();
      final badLogin = await service.login(
        email: 'maya@example.com',
        password: 'Wrong!123',
      );
      expect(badLogin.success, isFalse);
      expect(badLogin.errorMessage, 'Invalid email or password.');

      await service.login(email: 'maya@example.com', password: 'Wrong!123');
      await service.login(email: 'maya@example.com', password: 'Wrong!123');
      final locked = await service.login(email: 'maya@example.com', password: 'Strong!123');
      expect(locked.success, isFalse);
      expect(locked.errorMessage, contains('Too many attempts'));
    });
  });

  testWidgets('LoginScreen validates empty fields and switches to register', (tester) async {
    var wentToRegister = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(
          authService: AuthService(),
          onAuthenticated: (_) {},
          onGoToRegister: () => wentToRegister = true,
        ),
      ),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Please enter your email address.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);

    await tester.tap(find.text('Create account'));
    expect(wentToRegister, isTrue);
  });

  testWidgets('RegisterScreen renders password requirements', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RegisterScreen(
          authService: AuthService(),
          onAuthenticated: (_) {},
          onGoToLogin: () {},
        ),
      ),
    );

    expect(find.text('Password requirements'), findsOneWidget);
    expect(find.text('8+ chars'), findsOneWidget);
    expect(find.text('Upper & lower'), findsOneWidget);
    expect(find.text('Number'), findsOneWidget);
    expect(find.text('Symbol'), findsOneWidget);
  });

  testWidgets('AccountScreen confirms logout before calling callback', (tester) async {
    var loggedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AccountScreen(
          user: const AuthUser(name: 'Maya Lin', email: 'maya@example.com'),
          onLogout: () => loggedOut = true,
        ),
      ),
    );

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log out of HearMore?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
  });
}
