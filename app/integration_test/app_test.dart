import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ubtpay/app.dart';
import 'package:ubtpay/core/notifications/local_notifier.dart';
import 'package:ubtpay/core/storage/secure_storage.dart';
import 'package:ubtpay/data/providers/app_providers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('End-to-end app boots to Auth and signs in to Dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStoreProvider.overrideWithValue(MemorySecureKeyValueStore()),
          localNotificationServiceProvider.overrideWithValue(
            NoopLocalNotificationService(),
          ),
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

    expect(find.text('Wallet balance'), findsOneWidget);
  });
}
