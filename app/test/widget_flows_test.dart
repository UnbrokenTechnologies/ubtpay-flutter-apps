import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ubtpay/app.dart';
import 'package:ubtpay/core/config/app_config.dart';
import 'package:ubtpay/core/location/security_location_service.dart';
import 'package:ubtpay/core/notifications/local_notifier.dart';
import 'package:ubtpay/core/storage/secure_storage.dart';
import 'package:ubtpay/data/models/models.dart';
import 'package:ubtpay/data/providers/app_providers.dart';
import 'package:ubtpay/data/repositories/demo_repository.dart';
import 'package:ubtpay/data/repositories/repositories.dart';
import 'package:ubtpay/features/auth/auth_screen.dart';

ProviderScope _testScope(Widget child) {
  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(
          env: AppEnv.demo,
          appName: 'UBT Pay',
          supabaseUrl: 'https://ysxklxprjhddxrdjzwsd.supabase.co',
          supabasePublishableKey: '',
          apiBaseUrl: '',
          allowDemoFallback: true,
        ),
      ),
      secureStoreProvider.overrideWithValue(MemorySecureKeyValueStore()),
      localNotificationServiceProvider.overrideWithValue(
        NoopLocalNotificationService(),
      ),
      securityLocationServiceProvider.overrideWithValue(
        NoopSecurityLocationService(),
      ),
    ],
    child: child,
  );
}

void main() {
  testWidgets(
    'AuthScreen renders on small phone (320x568) with large text without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _testScope(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
              child: AuthScreen(initialMode: AuthMode.login),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Use your registered mobile number.'), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);
    },
  );

  testWidgets('AuthScreen validates mobile number and password errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testScope(
        const MaterialApp(home: AuthScreen(initialMode: AuthMode.login)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid 10-digit Indian mobile number'),
      findsOneWidget,
    );
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });

  testWidgets('Full router boots directly to AuthScreen without DEMO badge', (
    tester,
  ) async {
    await tester.pumpWidget(_testScope(const UbtPayApp()));
    await tester.pumpAndSettle();

    expect(find.text('Use your registered mobile number.'), findsOneWidget);
    expect(find.text('DEMO'), findsNothing);
  });

  testWidgets(
    'Authenticated header displays wallet balance chip and navigates to Wallet',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_testScope(const UbtPayApp()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'User@123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      final walletChip = find.byKey(const Key('header_wallet_chip'));
      expect(walletChip, findsOneWidget);
      expect(
        find.descendant(of: walletChip, matching: find.text('₹4,250')),
        findsOneWidget,
      );

      await tester.tap(walletChip);
      await tester.pumpAndSettle();
      expect(find.text('Main balance'), findsOneWidget);
    },
  );

  testWidgets(
    'Signup confirmation-link fallback shows confirm prompt and prefills login',
    (tester) async {
      final linkRepo = _ConfirmationLinkDemoRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(
                env: AppEnv.sandbox,
                appName: 'UBT Pay',
                supabaseUrl: 'https://ysxklxprjhddxrdjzwsd.supabase.co',
                supabasePublishableKey: 'sb_publishable_test',
                apiBaseUrl: '',
                allowDemoFallback: false,
              ),
            ),
            authRepositoryProvider.overrideWithValue(linkRepo),
            secureStoreProvider.overrideWithValue(MemorySecureKeyValueStore()),
            localNotificationServiceProvider.overrideWithValue(
              NoopLocalNotificationService(),
            ),
          ],
          child: const MaterialApp(
            home: AuthScreen(initialMode: AuthMode.register),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Santu Mondal',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '8918035775',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email address'),
        'user@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'Pass@1234',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm password'),
        'Pass@1234',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Create account'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm your email'), findsOneWidget);
      expect(find.text("I've confirmed — Sign in"), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Verification code'),
        '44653810',
      );
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Email verified (user@example.com). Enter your password to sign in.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Create account auto-logs in to Dashboard when OTP returns live session',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final autoRepo = _AutoSessionSignupRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(
                env: AppEnv.sandbox,
                appName: 'UBT Pay',
                supabaseUrl: 'https://ysxklxprjhddxrdjzwsd.supabase.co',
                supabasePublishableKey: 'sb_publishable_test',
                apiBaseUrl: '',
                allowDemoFallback: false,
              ),
            ),
            authRepositoryProvider.overrideWithValue(autoRepo),
            billPayRepositoryProvider.overrideWithValue(autoRepo),
            rewardsRepositoryProvider.overrideWithValue(autoRepo),
            secureStoreProvider.overrideWithValue(MemorySecureKeyValueStore()),
            localNotificationServiceProvider.overrideWithValue(
              NoopLocalNotificationService(),
            ),
          ],
          child: const UbtPayApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Santu Mondal',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '8918035775',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email address'),
        'santu@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'TestPass@123',
      );
      await tester.pumpAndSettle();
      expect(find.text('Strong'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm password'),
        'TestPass@123',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Create account'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm your email'), findsOneWidget);
      expect(find.text('santu@example.com'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Verification code'),
        '44653810',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('header_wallet_chip')), findsOneWidget);
    },
  );

  testWidgets(
    'Authenticated session captures security location and stores it in database log',
    (tester) async {
      final repo = DemoBackendState();
      final locService = _FakeSecurityLocationService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(
                env: AppEnv.demo,
                appName: 'UBT Pay',
                supabaseUrl: 'https://ysxklxprjhddxrdjzwsd.supabase.co',
                supabasePublishableKey: '',
                apiBaseUrl: '',
                allowDemoFallback: true,
              ),
            ),
            demoBackendStateProvider.overrideWithValue(repo),
            secureStoreProvider.overrideWithValue(MemorySecureKeyValueStore()),
            localNotificationServiceProvider.overrideWithValue(
              NoopLocalNotificationService(),
            ),
            securityLocationServiceProvider.overrideWithValue(locService),
          ],
          child: const UbtPayApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'User@123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      final logs = await repo.loadActivityLogs();
      expect(logs.any((l) => l.action == 'session_location'), isTrue);
      final entry = logs.firstWhere((l) => l.action == 'session_location');
      expect(entry.detail, contains('22.57260, 88.36390'));
      expect(entry.detail, contains('Kolkata, WB, IN'));
    },
  );
}

class _FakeSecurityLocationService implements SecurityLocationService {
  @override
  Future<LocationPermissionState> checkPermission() async =>
      LocationPermissionState.granted;

  @override
  Future<LocationPermissionState> requestPermission() async =>
      LocationPermissionState.granted;

  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<SecurityLocationSnapshot?> captureLocation({
    bool requestIfNeeded = true,
  }) async => SecurityLocationSnapshot(
    latitude: 22.5726,
    longitude: 88.3639,
    accuracyMeters: 15,
    provider: 'fused',
    locality: 'Kolkata, WB, IN',
    deviceInfo: 'Android Test Device',
    capturedAt: DateTime(2026, 12, 15),
  );
}

class _ConfirmationLinkDemoRepo extends DemoBackendState {
  @override
  Future<SignUpOutcome> signUp({
    required String fullName,
    required String mobile,
    required String email,
    required String password,
    String? referralCode,
  }) async {
    await super.signUp(
      fullName: fullName,
      mobile: mobile,
      email: email,
      password: password,
      referralCode: referralCode,
    );
    return SignUpOutcome.confirmationLinkSent;
  }
}

class _AutoSessionSignupRepo extends _ConfirmationLinkDemoRepo {
  @override
  Future<AuthUserSession?> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    await super.verifyEmailOtp(email: email, otp: otp);
    return AuthUserSession(
      userId: 'demo-user-1',
      email: email,
      accessToken: 'live.signup.jwt',
    );
  }
}
