import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ubtpay/core/config/app_config.dart';
import 'package:ubtpay/core/router/app_router.dart';
import 'package:ubtpay/core/utils/formatters.dart';
import 'package:ubtpay/data/models/models.dart';
import 'package:ubtpay/data/repositories/demo_repository.dart';

void main() {
  group('Formatting & Validation', () {
    test('Indian rupee formatting and exact paise conversion', () {
      expect(UbtFormatters.money(100000), '₹1,00,000.00');
      expect(UbtFormatters.money(500, compact: true), '₹500');
      expect(UbtFormatters.rupeesToPaise(1420.55), 142055);
      expect(UbtFormatters.paiseToRupees(142055), 1420.55);
    });

    test('Mobile and category-specific consumer number validation', () {
      expect(UbtFormatters.validateIndianMobile('9876543210'), isNull);
      expect(UbtFormatters.validateIndianMobile('1234567890'), isNotNull);

      expect(
        UbtFormatters.validateConsumerNumber(
          'AB1',
          categorySlug: 'electricity',
        ),
        isNotNull,
      );
      expect(
        UbtFormatters.validateConsumerNumber(
          'MH-12/345',
          categorySlug: 'electricity',
        ),
        isNull,
      );
      expect(
        UbtFormatters.validateConsumerNumber(
          '9876543210',
          categorySlug: 'mobile',
        ),
        isNull,
      );
      expect(
        UbtFormatters.validateConsumerNumber('12345', categorySlug: 'mobile'),
        isNotNull,
      );
      expect(
        UbtFormatters.validateConsumerNumber(
          'MH12AB1234',
          categorySlug: 'fastag',
        ),
        isNull,
      );
    });

    test('Public vs protected route classification', () {
      expect(isPublicRoutePath('/'), isFalse);
      expect(isPublicRoutePath('/services/electricity'), isTrue);
      expect(isPublicRoutePath('/auth'), isTrue);
      expect(isPublicRoutePath('/reset-password'), isTrue);
      expect(isPublicRoutePath('/dashboard'), isFalse);
      expect(isPublicRoutePath('/kyc'), isFalse);
    });

    test(
      'Default config targets Supabase project ysxklxprjhddxrdjzwsd without DEMO title',
      () {
        final cfg = AppConfig.fromEnvironment();
        expect(cfg.supabaseUrl, 'https://ysxklxprjhddxrdjzwsd.supabase.co');
        expect(cfg.appName, 'UBT Pay');
      },
    );

    test('Production config fails closed when remote keys are absent', () {
      expect(
        () => AppConfig(
          env: AppEnv.production,
          appName: 'UBT Pay',
          supabaseUrl: '',
          supabasePublishableKey: '',
          apiBaseUrl: '',
          allowDemoFallback: false,
        ),
        returnsNormally,
      );
      expect(
        const AppConfig(
          env: AppEnv.production,
          appName: 'UBT Pay',
          supabaseUrl: '',
          supabasePublishableKey: '',
          apiBaseUrl: '',
          allowDemoFallback: false,
        ).hasRemoteConfig,
        isFalse,
      );
    });
  });

  group('DemoBackendState Business Rules', () {
    test('Wallet payment enforces KYC and wallet balance shortage', () async {
      final repo = DemoBackendState();
      await repo.signInWithMobile(
        mobile: '9876543210',
        password: 'DemoPassword',
        remember: true,
      );

      // Wallet shortage check
      repo.setDemoWalletBalance(10, cashback: 0);
      await expectLater(
        repo.payBillWithWallet(
          providerId: 'prov-tp',
          consumerNumber: 'MH123456',
          idempotencyKey: 'idem-shortage-1',
        ),
        throwsException,
      );

      // KYC check
      repo.setDemoWalletBalance(10000);
      repo.setDemoKycStatus(KycStatus.pending);
      await expectLater(
        repo.payBillWithWallet(
          providerId: 'prov-tp',
          consumerNumber: 'MH123456',
          idempotencyKey: 'idem-kyc-1',
        ),
        throwsException,
      );

      // Verified + sufficient balance succeeds
      repo.setDemoKycStatus(KycStatus.verified);
      final payId = await repo.payBillWithWallet(
        providerId: 'prov-tp',
        consumerNumber: 'MH123456',
        idempotencyKey: 'idem-ok-1',
      );
      expect(payId, isNotEmpty);
    });

    test(
      'Reward limits: once-per-day checkin, spin, and redemption multiples',
      () async {
        final repo = DemoBackendState();
        await repo.signInWithMobile(
          mobile: '9876543210',
          password: 'DemoPassword',
          remember: true,
        );

        await repo.performDailyCheckin(campaignId: 'ad-1');
        await expectLater(
          repo.performDailyCheckin(campaignId: 'ad-1'),
          throwsException,
        );

        await repo.performSpinWheel();
        await expectLater(repo.performSpinWheel(), throwsException);

        await expectLater(
          repo.redeemPoints(50),
          throwsException,
        ); // below min 100
        await expectLater(
          repo.redeemPoints(105),
          throwsException,
        ); // not multiple of 10
        final updatedWallet = await repo.redeemPoints(100);
        expect(updatedWallet.cashbackBalance, greaterThan(165.50));
      },
    );

    test('Duplicate Razorpay checkout verification is idempotent', () async {
      final repo = DemoBackendState();
      await repo.signInWithMobile(
        mobile: '9876543210',
        password: 'DemoPassword',
        remember: true,
      );
      final before = (await repo.loadWallet())!.balance;
      final init = await repo.createRazorpayTopupCheckout(amount: 500);

      final v1 = await repo.verifyRazorpayPayment(
        orderId: init.orderId,
        paymentId: 'pay_1',
        signature: 'sig_1',
      );
      expect(v1.alreadySettled, isFalse);

      final v2 = await repo.verifyRazorpayPayment(
        orderId: init.orderId,
        paymentId: 'pay_1',
        signature: 'sig_1',
      );
      expect(v2.alreadySettled, isTrue);

      final after = (await repo.loadWallet())!.balance;
      expect(after, before + 500);
    });

    test('KYC file limit >5MB rejected', () async {
      final repo = DemoBackendState();
      await repo.signInWithMobile(
        mobile: '9876543210',
        password: 'DemoPassword',
        remember: true,
      );

      await expectLater(
        repo.submitKycDocument(
          docType: KycDocType.pan,
          documentNumber: 'ABCDE1234F',
          frontFileName: 'big.pdf',
          frontBytes: Uint8List(5 * 1024 * 1024 + 1),
        ),
        throwsException,
      );
    });

    test(
      'Security location recording stores coordinates and device in activityLogs',
      () async {
        final repo = DemoBackendState();
        await repo.signInWithMobile(
          mobile: '9876543210',
          password: 'DemoPassword',
          remember: true,
        );

        await repo.recordSecurityLocation(
          event: 'session_location',
          latitude: 22.5726,
          longitude: 88.3639,
          accuracyMeters: 18,
          provider: 'fused',
          locality: 'Kolkata, WB, IN',
          deviceInfo: 'Android Pixel 8',
        );

        final logs = await repo.loadActivityLogs();
        expect(logs.first.action, 'session_location');
        expect(logs.first.detail, contains('22.57260, 88.36390'));
        expect(logs.first.detail, contains('Kolkata, WB, IN'));
        expect(logs.first.device, contains('Android Pixel 8'));
        expect(logs.first.device, contains('lat:22.572600,lng:88.363900'));
      },
    );
  });
}
