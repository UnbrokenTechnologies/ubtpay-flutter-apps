import 'dart:math';
import 'dart:typed_data';
import '../../core/utils/formatters.dart';
import '../models/models.dart';
import 'repositories.dart';

/// Isolated stateful Demo implementation.
/// Uses deterministic bill derivation (ported from D:\ubtpay\src\lib\bills.server.ts).
/// Never moves real money or touches production Supabase.
class DemoBackendState
    implements AuthRepository, BillPayRepository, RewardsRepository {
  DemoBackendState() {
    _seed();
  }

  AuthUserSession? _session;
  final String _currentUserId = 'demo-user-1';

  late CompanySettingsModel _company;
  final List<BillCategoryModel> _categories = [];
  final List<ProviderModel> _providers = [];
  final List<OfferModel> _offers = [];
  final List<CouponModel> _coupons = [];
  final List<BannerModel> _banners = [];
  final List<CashbackRuleModel> _cashbackRules = [];
  final List<CheckinRewardModel> _checkinRewards = [];
  final List<SpinSegmentModel> _spinSegments = [];
  final List<AdCampaignModel> _adCampaigns = [];

  final Map<String, ProfileModel> _profiles = {};
  final Map<String, WalletModel> _wallets = {};
  final List<WalletTxnModel> _walletTxns = [];
  final List<BillPaymentModel> _payments = [];
  final Map<String, PaymentReceiptModel> _receipts = {};
  final List<SavedBillerModel> _savedBillers = [];
  final List<CashbackTxnModel> _cashbackTxns = [];
  final List<ReferralModel> _referrals = [];
  final List<BillReminderModel> _reminders = [];
  final List<NotificationModel> _notifications = [];
  final Map<String, UserSettingsModel> _settings = {};
  final List<ActivityLogModel> _activityLogs = [];
  final List<KycDocumentModel> _kycDocs = [];
  final List<SupportTicketModel> _tickets = [];
  final List<SupportMessageModel> _ticketMessages = [];
  final List<PaymentOrderModel> _paymentOrders = [];
  final List<DailyCheckinModel> _checkins = [];
  final List<SpinResultModel> _spins = [];
  final Set<String> _settledOrderIds = {};
  final Set<String> _idempotencyKeys = {};

  final int _pointsPerRupee = 10;
  final int _minRedeemPoints = 100;
  int _seq = 100;

  String _nextId(String prefix) => '$prefix-${++_seq}';

  void _seed() {
    _company = const CompanySettingsModel(
      id: 'singleton',
      companyName: 'UBT Pay',
      tagline:
          'One secure account for every household bill — with instant cashback.',
      supportEmail: 'ubtpay@gmail.com',
      supportPhone: '+91 1800 000 000',
      whatsappNumber: '919876543210',
      addressLine: '2nd Floor, Fintech Tower, Sector 62',
      city: 'Noida',
      state: 'Uttar Pradesh',
      pincode: '201301',
      gstin: '09AABCU9603R1ZM',
      cin: 'U72900UP2026PTC000001',
      websiteUrl: 'https://www.ubtpay.in',
      facebookUrl: 'https://facebook.com/ubtpay',
      twitterUrl: 'https://x.com/ubtpay',
      instagramUrl: 'https://instagram.com/ubtpay',
      linkedinUrl: 'https://linkedin.com/company/ubtpay',
      youtubeUrl: 'https://youtube.com/@ubtpay',
      footerText:
          'UBT Pay (Demo Mode) — Simulated local data for offline UI verification and walkthroughs.',
      referralRewardAmount: 100,
      minTopupAmount: 10,
      maintenanceMode: false,
      signupsEnabled: true,
    );

    const rawCats = [
      (
        'cat-elec',
        'electricity',
        'Electricity',
        'Pay your power bills instantly',
        'Zap',
        'primary',
        'Consumer Number',
        1,
      ),
      (
        'cat-water',
        'water',
        'Water',
        'Municipal water bill payments',
        'Droplets',
        'accent',
        'Connection ID',
        2,
      ),
      (
        'cat-gas',
        'gas',
        'Gas',
        'Piped & cylinder gas bookings',
        'Flame',
        'primary',
        'Customer ID',
        3,
      ),
      (
        'cat-bb',
        'broadband',
        'Broadband',
        'Internet & landline bills',
        'Wifi',
        'accent',
        'Account Number',
        4,
      ),
      (
        'cat-mob',
        'mobile',
        'Mobile Recharge',
        'Prepaid & postpaid recharges',
        'Smartphone',
        'primary',
        'Mobile Number',
        5,
      ),
      (
        'cat-dth',
        'dth',
        'DTH',
        'Recharge your TV connection',
        'Tv',
        'accent',
        'Subscriber ID',
        6,
      ),
      (
        'cat-ft',
        'fastag',
        'FASTag',
        'Top up your toll tag',
        'Car',
        'primary',
        'Vehicle Number',
        7,
      ),
      (
        'cat-ins',
        'insurance',
        'Insurance',
        'Renew policy premiums',
        'ShieldCheck',
        'accent',
        'Policy Number',
        8,
      ),
      (
        'cat-cc',
        'credit-card',
        'Credit Card',
        'Pay your card outstanding',
        'CreditCard',
        'primary',
        'Card Number',
        9,
      ),
      (
        'cat-tax',
        'municipal-tax',
        'Municipal Tax',
        'Property & civic taxes',
        'Building2',
        'accent',
        'Property ID',
        10,
      ),
      (
        'cat-edu',
        'education',
        'Education Fee',
        'School & college fees',
        'GraduationCap',
        'primary',
        'Student ID',
        11,
      ),
    ];
    for (final c in rawCats) {
      _categories.add(
        BillCategoryModel(
          id: c.$1,
          slug: c.$2,
          name: c.$3,
          description: c.$4,
          icon: c.$5,
          accent: c.$6,
          consumerLabel: c.$7,
          sortOrder: c.$8,
          isActive: true,
        ),
      );
    }

    const rawProviders = [
      (
        'prov-tp',
        'cat-elec',
        'electricity',
        'Electricity',
        'Consumer Number',
        'Tata Power',
        'TATAPOWER',
        'TP',
        'Mumbai',
      ),
      (
        'prov-ae',
        'cat-elec',
        'electricity',
        'Electricity',
        'Consumer Number',
        'Adani Electricity',
        'ADANIELEC',
        'AE',
        'Mumbai',
      ),
      (
        'prov-ms',
        'cat-elec',
        'electricity',
        'Electricity',
        'Consumer Number',
        'MSEDCL Mahavitaran',
        'MSEDCL',
        'MS',
        'Maharashtra',
      ),
      (
        'prov-djb',
        'cat-water',
        'water',
        'Water',
        'Connection ID',
        'Delhi Jal Board',
        'DJB',
        'DJ',
        'Delhi',
      ),
      (
        'prov-ind',
        'cat-gas',
        'gas',
        'Gas',
        'Customer ID',
        'Indane Gas',
        'INDANE',
        'IN',
        'India',
      ),
      (
        'prov-jiof',
        'cat-bb',
        'broadband',
        'Broadband',
        'Account Number',
        'JioFiber',
        'JIOFIBER',
        'JF',
        'India',
      ),
      (
        'prov-air',
        'cat-mob',
        'mobile',
        'Mobile Recharge',
        'Mobile Number',
        'Airtel Prepaid',
        'AIRTELPRE',
        'AT',
        'India',
      ),
      (
        'prov-tp-dth',
        'cat-dth',
        'dth',
        'DTH',
        'Subscriber ID',
        'Tata Play',
        'TATAPLAY',
        'TP',
        'India',
      ),
      (
        'prov-icici-ft',
        'cat-ft',
        'fastag',
        'FASTag',
        'Vehicle Number',
        'ICICI FASTag',
        'ICICIFT',
        'IF',
        'India',
      ),
      (
        'prov-lic',
        'cat-ins',
        'insurance',
        'Insurance',
        'Policy Number',
        'LIC of India',
        'LICIN',
        'LI',
        'India',
      ),
      (
        'prov-hdfc-cc',
        'cat-cc',
        'credit-card',
        'Credit Card',
        'Card Number',
        'HDFC Bank Card',
        'HDFCCC',
        'HD',
        'India',
      ),
      (
        'prov-bbmp',
        'cat-tax',
        'municipal-tax',
        'Municipal Tax',
        'Property ID',
        'BBMP Property Tax',
        'BBMPTAX',
        'BB',
        'Bangalore',
      ),
      (
        'prov-dps',
        'cat-edu',
        'education',
        'Education Fee',
        'Student ID',
        'Delhi Public School',
        'DPSFEE',
        'DP',
        'India',
      ),
    ];
    for (final p in rawProviders) {
      _providers.add(
        ProviderModel(
          id: p.$1,
          categoryId: p.$2,
          categorySlug: p.$3,
          categoryName: p.$4,
          consumerLabel: p.$5,
          name: p.$6,
          code: p.$7,
          logoText: p.$8,
          region: p.$9,
          isActive: true,
        ),
      );
    }

    _offers.addAll([
      const OfferModel(
        id: 'off-1',
        title: 'Flat ₹75 back on mobile recharge',
        description:
            'Recharge above ₹199 with wallet and get up to ₹75 instant cashback.',
        badge: 'Cashback',
        categorySlug: 'mobile',
        validTill: '2026-12-31',
        isActive: true,
        sortOrder: 1,
      ),
      const OfferModel(
        id: 'off-2',
        title: '2% back on every electricity bill',
        description:
            'Pay your power bill before due date and earn up to ₹150 cashback.',
        badge: 'Popular',
        categorySlug: 'electricity',
        validTill: '2026-12-31',
        isActive: true,
        sortOrder: 2,
      ),
      const OfferModel(
        id: 'off-3',
        title: '₹30 off on DTH recharge',
        description: 'Flat ₹30 cashback on DTH recharges of ₹300 and above.',
        badge: 'Limited',
        categorySlug: 'dth',
        validTill: '2026-12-31',
        isActive: true,
        sortOrder: 3,
      ),
    ]);

    _coupons.addAll([
      const CouponModel(
        id: 'cp-1',
        code: 'WELCOME50',
        title: 'Welcome bonus',
        description: 'Flat ₹50 cashback on your first bill payment above ₹500.',
        cashbackType: 'flat',
        value: 50,
        minAmount: 500,
        maxCashback: 50,
        usageLimit: 1,
        validTill: '2026-12-31',
        isActive: true,
      ),
      const CouponModel(
        id: 'cp-2',
        code: 'POWER10',
        title: 'Electricity boost',
        description: '10% extra cashback on electricity bills above ₹1,000.',
        cashbackType: 'percentage',
        value: 10,
        minAmount: 1000,
        maxCashback: 200,
        usageLimit: 3,
        validTill: '2026-12-31',
        isActive: true,
      ),
    ]);

    _banners.addAll([
      const BannerModel(
        id: 'ban-1',
        title: 'Pay every bill in one place',
        subtitle:
            'Electricity, water, gas, broadband and more — with instant cashback.',
        ctaLabel: 'Pay a bill',
        ctaLink: '/pay',
        placement: 'home',
        accent: 'primary',
        sortOrder: 1,
        isActive: true,
      ),
      const BannerModel(
        id: 'ban-2',
        title: 'Earn up to ₹150 cashback',
        subtitle:
            'Cashback credits to your wallet the moment your payment succeeds.',
        ctaLabel: 'See offers',
        ctaLink: '/offers',
        placement: 'home',
        accent: 'accent',
        sortOrder: 2,
        isActive: true,
      ),
      const BannerModel(
        id: 'ban-3',
        title: 'Invite friends, earn ₹100 each',
        subtitle: 'Share your referral code and both of you get rewarded.',
        ctaLabel: 'Invite now',
        ctaLink: '/referral',
        placement: 'home',
        accent: 'primary',
        sortOrder: 3,
        isActive: true,
      ),
    ]);

    _cashbackRules.addAll([
      const CashbackRuleModel(
        id: 'rule-1',
        categoryId: 'cat-elec',
        title: '2% cashback on electricity bills',
        cashbackType: 'percentage',
        value: 2,
        minAmount: 500,
        maxCashback: 150,
        isActive: true,
      ),
      const CashbackRuleModel(
        id: 'rule-2',
        categoryId: 'cat-mob',
        title: '5% cashback on mobile recharge',
        cashbackType: 'percentage',
        value: 5,
        minAmount: 199,
        maxCashback: 75,
        isActive: true,
      ),
      const CashbackRuleModel(
        id: 'rule-3',
        categoryId: null,
        title: 'Flat 1% cashback on every bill',
        cashbackType: 'percentage',
        value: 1,
        minAmount: 100,
        maxCashback: 50,
        isActive: true,
      ),
    ]);

    _checkinRewards.addAll([
      const CheckinRewardModel(
        id: 'ck-1',
        dayIndex: 1,
        points: 10,
        label: 'Day 1',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-2',
        dayIndex: 2,
        points: 15,
        label: 'Day 2',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-3',
        dayIndex: 3,
        points: 20,
        label: 'Day 3',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-4',
        dayIndex: 4,
        points: 25,
        label: 'Day 4',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-5',
        dayIndex: 5,
        points: 30,
        label: 'Day 5',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-6',
        dayIndex: 6,
        points: 40,
        label: 'Day 6',
        isActive: true,
      ),
      const CheckinRewardModel(
        id: 'ck-7',
        dayIndex: 7,
        points: 100,
        label: 'Day 7 bonus',
        isActive: true,
      ),
    ]);

    _spinSegments.addAll([
      const SpinSegmentModel(
        id: 'sp-1',
        label: '5 points',
        points: 5,
        weight: 30,
        accent: 'muted',
        sortOrder: 1,
        isActive: true,
      ),
      const SpinSegmentModel(
        id: 'sp-2',
        label: '10 points',
        points: 10,
        weight: 24,
        accent: 'primary',
        sortOrder: 2,
        isActive: true,
      ),
      const SpinSegmentModel(
        id: 'sp-3',
        label: '20 points',
        points: 20,
        weight: 18,
        accent: 'accent',
        sortOrder: 3,
        isActive: true,
      ),
      const SpinSegmentModel(
        id: 'sp-4',
        label: '50 points',
        points: 50,
        weight: 12,
        accent: 'primary',
        sortOrder: 4,
        isActive: true,
      ),
      const SpinSegmentModel(
        id: 'sp-5',
        label: 'Better luck',
        points: 0,
        weight: 10,
        accent: 'muted',
        sortOrder: 5,
        isActive: true,
      ),
      const SpinSegmentModel(
        id: 'sp-6',
        label: '100 points',
        points: 100,
        weight: 5,
        accent: 'accent',
        sortOrder: 6,
        isActive: true,
      ),
    ]);

    _adCampaigns.add(
      const AdCampaignModel(
        id: 'ad-1',
        name: 'UBT Pay Demo Partner Promo',
        placement: 'checkin',
        adType: 'image',
        adUrl: 'demo://partner-banner',
        watchSeconds: 5,
        pointsOverride: 15,
        weight: 1,
        sortOrder: 1,
        isActive: true,
      ),
    );

    // Seed demo customer
    _profiles['demo-user-1'] = ProfileModel(
      id: 'demo-user-1',
      fullName: 'Aarav Sharma',
      mobileNumber: '9876543210',
      email: 'aarav.demo@ubtpay.in',
      addressLine: '12, MG Road',
      city: 'Pune',
      state: 'Maharashtra',
      pincode: '411001',
      kycStatus: KycStatus.verified,
      referralCode: 'PAYAARAV1',
      createdAt: DateTime.now().subtract(const Duration(days: 45)),
    );

    _wallets['demo-user-1'] = const WalletModel(
      id: 'w-1',
      userId: 'demo-user-1',
      balance: 4250.00,
      cashbackBalance: 165.50,
      rewardPoints: 240,
    );

    _settings['demo-user-1'] = const UserSettingsModel(
      userId: 'demo-user-1',
      inappEnabled: true,
      emailEnabled: true,
      pushEnabled: true,
      marketingEnabled: true,
      profileVisible: true,
    );

    _savedBillers.addAll([
      const SavedBillerModel(
        id: 'sb-1',
        userId: 'demo-user-1',
        categoryId: 'cat-elec',
        providerId: 'prov-tp',
        nickname: 'Home Electricity',
        consumerNumber: 'MH90012345',
        isFavorite: true,
        providerName: 'Tata Power',
        providerCode: 'TATAPOWER',
        categoryName: 'Electricity',
        categorySlug: 'electricity',
        categoryIcon: 'Zap',
        consumerLabel: 'Consumer Number',
      ),
      const SavedBillerModel(
        id: 'sb-2',
        userId: 'demo-user-1',
        categoryId: 'cat-bb',
        providerId: 'prov-jiof',
        nickname: 'Home Wi-Fi',
        consumerNumber: 'JF77889900',
        isFavorite: false,
        providerName: 'JioFiber',
        providerCode: 'JIOFIBER',
        categoryName: 'Broadband',
        categorySlug: 'broadband',
        categoryIcon: 'Wifi',
        consumerLabel: 'Account Number',
      ),
    ]);

    final initialPayId = 'pay-demo-1';
    _payments.add(
      BillPaymentModel(
        id: initialPayId,
        userId: 'demo-user-1',
        categoryId: 'cat-elec',
        providerId: 'prov-tp',
        consumerNumber: 'MH90012345',
        customerName: 'Aarav Sharma',
        billNumber: 'TATA0091827',
        amount: 1450.00,
        cashbackAmount: 29.00,
        status: PaymentStatus.success,
        paymentMethod: 'wallet',
        dueDate: DateTime.now()
            .add(const Duration(days: 5))
            .toIso8601String()
            .substring(0, 10),
        paidAt: DateTime.now().subtract(const Duration(days: 2)),
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        providerName: 'Tata Power',
        categoryName: 'Electricity',
        categorySlug: 'electricity',
        categoryIcon: 'Zap',
      ),
    );
    _receipts[initialPayId] = PaymentReceiptModel(
      id: 'rcp-1',
      paymentId: initialPayId,
      receiptNumber: 'RCP26121101',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    );

    _walletTxns.addAll([
      WalletTxnModel(
        id: 'wt-1',
        userId: 'demo-user-1',
        direction: 'credit',
        amount: 5000,
        balanceAfter: 5700,
        category: 'topup',
        description: 'Razorpay top-up • pay_init',
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
      WalletTxnModel(
        id: 'wt-2',
        userId: 'demo-user-1',
        direction: 'debit',
        amount: 1450,
        balanceAfter: 4250,
        category: 'bill_payment',
        description: 'Electricity bill payment',
        referenceId: initialPayId,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ]);

    _cashbackTxns.add(
      CashbackTxnModel(
        id: 'cb-1',
        source: 'bill_payment',
        amount: 29.00,
        description: '2% cashback on electricity bills',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    );

    _referrals.add(
      ReferralModel(
        id: 'ref-1',
        referredName: 'Diya Patel',
        rewardAmount: 100,
        status: 'credited',
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
      ),
    );

    _reminders.add(
      const BillReminderModel(
        id: 'rem-1',
        userId: 'demo-user-1',
        categoryId: 'cat-elec',
        providerId: 'prov-tp',
        nickname: 'Home Electricity',
        consumerNumber: 'MH90012345',
        amount: 1450,
        dueDay: 18,
        remindDaysBefore: 3,
        isAutopay: true,
        isActive: true,
        providerName: 'Tata Power',
        categoryIcon: 'Zap',
      ),
    );

    _notifications.addAll([
      NotificationModel(
        id: 'notif-1',
        title: 'Payment successful',
        body: '₹1,450.00 paid for Electricity. Cashback ₹29.00 credited.',
        type: 'payment',
        isRead: false,
        link: '/transactions',
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
      NotificationModel(
        id: 'notif-2',
        title: 'Welcome to UBT Pay',
        body: 'Manage bills, wallet and rewards in one place.',
        type: 'welcome',
        isRead: true,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ]);

    _activityLogs.add(
      ActivityLogModel(
        id: 'act-1',
        action: 'bill_payment',
        detail: 'Electricity • ₹1,450.00',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    );

    _kycDocs.add(
      KycDocumentModel(
        id: 'kyc-1',
        userId: 'demo-user-1',
        docType: KycDocType.pan,
        documentNumber: 'ABCDE1234F',
        frontPath: 'demo-user-1/pan-front.jpg',
        status: KycStatus.verified,
        reviewerNote: 'Demo verified sample document',
        submittedAt: DateTime.now().subtract(const Duration(days: 20)),
      ),
    );

    _tickets.add(
      SupportTicketModel(
        id: 'tkt-1',
        userId: 'demo-user-1',
        ticketNumber: 'TKT26120001',
        subject: 'Sample cashback query',
        category: 'cashback',
        status: TicketStatus.inProgress,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    );
    _ticketMessages.addAll([
      SupportMessageModel(
        id: 'msg-1',
        ticketId: 'tkt-1',
        sender: 'user',
        message:
            'Checking how quickly cashback reflects after electricity payment.',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      SupportMessageModel(
        id: 'msg-2',
        ticketId: 'tkt-1',
        sender: 'support',
        message: 'Cashback credits immediately once the bill payment settles.',
        createdAt: DateTime.now().subtract(const Duration(hours: 18)),
      ),
    ]);
  }

  /// Helper for unit tests to inspect or adjust KYC/wallet state in demo.
  void setDemoKycStatus(KycStatus status) {
    final p = _profiles[_currentUserId];
    if (p != null) _profiles[_currentUserId] = p.copyWith(kycStatus: status);
  }

  void setDemoWalletBalance(double balance, {double cashback = 0}) {
    final w = _wallets[_currentUserId];
    if (w != null) {
      _wallets[_currentUserId] = w.copyWith(
        balance: balance,
        cashbackBalance: cashback,
      );
    }
  }

  // ---------------- Auth ----------------
  @override
  Future<AuthUserSession?> restoreSession() async => _session;

  @override
  Future<AuthUserSession> signInWithMobile({
    required String mobile,
    required String password,
    required bool remember,
  }) async {
    final normalized = UbtFormatters.normalizeMobile(mobile);
    if (normalized.length != 10 || password.length < 6) {
      throw Exception('Incorrect mobile number or password.');
    }
    final p = _profiles[_currentUserId]!;
    _session = AuthUserSession(
      userId: p.id,
      email: p.email ?? 'demo@ubtpay.in',
      accessToken: 'demo.jwt.token',
    );
    return _session!;
  }

  @override
  Future<SignUpOutcome> signUp({
    required String fullName,
    required String mobile,
    required String email,
    required String password,
    String? referralCode,
  }) async {
    if (fullName.trim().length < 2) throw Exception('Enter your full name');
    return SignUpOutcome.otpCodeSent;
  }

  @override
  Future<AuthUserSession?> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    if (!RegExp(r'^\d{6,8}$').hasMatch(otp.trim())) {
      throw Exception('Please enter the 6–8 digit verification code.');
    }
    return null;
  }

  @override
  Future<void> resendEmailOtp({required String email, String? name}) async {}

  @override
  Future<void> requestPasswordReset({required String mobile}) async {}

  @override
  Future<void> updatePassword({required String newPassword}) async {
    if (newPassword.length < 8) throw Exception('Use at least 8 characters');
  }

  @override
  Future<void> signOut() async {
    _session = null;
  }

  // ---------------- Public & BillPay ----------------
  @override
  Future<PublicMarketingBundle> loadPublicMarketing() async =>
      PublicMarketingBundle(
        categories: List.unmodifiable(_categories),
        offers: List.unmodifiable(_offers),
        coupons: List.unmodifiable(_coupons),
        banners: List.unmodifiable(_banners),
        company: _company,
      );

  @override
  Future<List<ProviderModel>> loadProviders(String categoryId) async =>
      _providers
          .where((p) => p.categoryId == categoryId && p.isActive)
          .toList();

  @override
  Future<ProviderModel?> loadProviderById(String providerId) async {
    for (final p in _providers) {
      if (p.id == providerId) return p;
    }
    return null;
  }

  @override
  Future<FetchedBillModel> fetchBill({
    required String providerId,
    required String consumerNumber,
  }) async {
    final provider = await loadProviderById(providerId);
    if (provider == null) throw Exception('We could not reach that biller.');
    final err = UbtFormatters.validateConsumerNumber(
      consumerNumber,
      categorySlug: provider.categorySlug,
    );
    if (err != null) throw Exception(err);

    // Deterministic FNV-1a hash matching D:\ubtpay\src\lib\bills.server.ts
    final normalized = consumerNumber.trim().toUpperCase();
    final key = '${provider.code}:$normalized';
    var h = 2166136261;
    for (final unit in key.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0x7fffffff;
    }
    final seed = h.abs();
    const first = [
      'Aarav',
      'Diya',
      'Rohan',
      'Meera',
      'Kabir',
      'Ananya',
      'Vikram',
      'Isha',
      'Arjun',
      'Neha',
    ];
    const last = [
      'Sharma',
      'Iyer',
      'Nair',
      'Patel',
      'Gupta',
      'Reddy',
      'Bose',
      'Kulkarni',
      'Singh',
      'Menon',
    ];
    const ranges = <String, (int, int)>{
      'electricity': (640, 3800),
      'water': (180, 1200),
      'gas': (420, 1600),
      'broadband': (499, 2199),
      'mobile': (199, 1199),
      'dth': (299, 999),
      'fastag': (200, 2000),
      'insurance': (1200, 9500),
      'credit-card': (1500, 24000),
      'municipal-tax': (900, 12000),
      'education': (2500, 45000),
    };
    final (minA, maxA) = ranges[provider.categorySlug] ?? (300, 2500);
    final amount =
        ((minA + (seed % (maxA - minA)) + (seed % 97)) * 100).round() / 100.0;
    final due = DateTime.now().add(Duration(days: (seed % 18) - 4));
    return FetchedBillModel(
      billNumber:
          '${provider.code.substring(0, min(4, provider.code.length))}${(seed % 10000000).toString().padLeft(7, '0')}',
      customerName:
          '${first[seed % first.length]} ${last[(seed >> 3) % last.length]}',
      amount: amount,
      dueDate: due.toIso8601String().substring(0, 10),
      billPeriod: '01 Nov – 30 Nov',
      providerName: provider.name,
      categoryName: provider.categoryName ?? 'Utility',
      consumerNumber: normalized,
      simulated: true,
    );
  }

  @override
  Future<ProfileModel?> loadProfile() async => _profiles[_currentUserId];

  @override
  Future<void> updateProfile({
    required String fullName,
    String? addressLine,
    String? city,
    String? state,
    String? pincode,
  }) async {
    final current = _profiles[_currentUserId]!;
    _profiles[_currentUserId] = current.copyWith(
      fullName: fullName.trim(),
      addressLine: addressLine?.trim(),
      city: city?.trim(),
      state: state?.trim(),
      pincode: pincode?.trim(),
    );
  }

  @override
  Future<WalletModel?> loadWallet() async => _wallets[_currentUserId];

  @override
  Future<List<WalletTxnModel>> loadWalletTransactions() async =>
      _walletTxns.where((t) => t.userId == _currentUserId).toList();

  @override
  Future<List<BillPaymentModel>> loadPayments() async =>
      _payments.where((p) => p.userId == _currentUserId).toList();

  @override
  Future<BillPaymentModel?> loadPayment(String paymentId) async {
    for (final p in _payments) {
      if (p.id == paymentId) return p;
    }
    return null;
  }

  @override
  Future<PaymentReceiptModel?> loadReceipt(String paymentId) async =>
      _receipts[paymentId];

  @override
  Future<String> payBillWithWallet({
    required String providerId,
    required String consumerNumber,
    required String idempotencyKey,
  }) async {
    if (_idempotencyKeys.contains(idempotencyKey)) {
      return _payments.first.id;
    }
    final profile = _profiles[_currentUserId]!;
    if (profile.kycStatus != KycStatus.verified) {
      throw Exception('KYC verification required to pay from wallet');
    }
    final provider = await loadProviderById(providerId);
    if (provider == null) throw Exception('Unknown provider');
    final bill = await fetchBill(
      providerId: providerId,
      consumerNumber: consumerNumber,
    );
    final wallet = _wallets[_currentUserId]!;
    if (wallet.totalSpendable < bill.amount) {
      throw Exception('Insufficient wallet balance');
    }
    _idempotencyKeys.add(idempotencyKey);

    final fromBalance = min(wallet.balance, bill.amount);
    final fromCashback = bill.amount - fromBalance;
    final cashback = ((bill.amount * 0.02) * 100).round() / 100.0;
    final earnedPoints = (bill.amount / 100).floor();

    final newBal = wallet.balance - fromBalance;
    final newCb = wallet.cashbackBalance - fromCashback + cashback;
    _wallets[_currentUserId] = wallet.copyWith(
      balance: newBal,
      cashbackBalance: newCb,
      rewardPoints: wallet.rewardPoints + earnedPoints,
    );

    final payId = _nextId('pay');
    _payments.insert(
      0,
      BillPaymentModel(
        id: payId,
        userId: _currentUserId,
        categoryId: provider.categoryId,
        providerId: provider.id,
        consumerNumber: bill.consumerNumber,
        customerName: bill.customerName,
        billNumber: bill.billNumber,
        amount: bill.amount,
        cashbackAmount: cashback,
        status: PaymentStatus.success,
        paymentMethod: 'wallet',
        dueDate: bill.dueDate,
        paidAt: DateTime.now(),
        createdAt: DateTime.now(),
        providerName: provider.name,
        categoryName: provider.categoryName,
        categorySlug: provider.categorySlug,
      ),
    );
    _receipts[payId] = PaymentReceiptModel(
      id: _nextId('rcp'),
      paymentId: payId,
      receiptNumber: 'RCP${payId.toUpperCase()}',
      createdAt: DateTime.now(),
    );
    _walletTxns.insert(
      0,
      WalletTxnModel(
        id: _nextId('wt'),
        userId: _currentUserId,
        direction: 'debit',
        amount: bill.amount,
        balanceAfter: newBal,
        category: 'bill_payment',
        description: '${provider.categoryName} bill payment',
        referenceId: payId,
        createdAt: DateTime.now(),
      ),
    );
    if (cashback > 0) {
      _cashbackTxns.insert(
        0,
        CashbackTxnModel(
          id: _nextId('cb'),
          source: 'bill_payment',
          amount: cashback,
          description: 'Cashback on ${provider.name}',
          createdAt: DateTime.now(),
        ),
      );
    }
    _notifications.insert(
      0,
      NotificationModel(
        id: _nextId('notif'),
        title: 'Payment successful',
        body: '${UbtFormatters.money(bill.amount)} paid to ${provider.name}.',
        type: 'payment',
        isRead: false,
        createdAt: DateTime.now(),
      ),
    );
    return payId;
  }

  @override
  Future<RazorpayCheckoutInit> createRazorpayTopupCheckout({
    required double amount,
  }) async {
    if (amount < _company.minTopupAmount || amount > 100000) {
      throw Exception(
        'Amount must be between ₹${_company.minTopupAmount} and ₹1,00,000.',
      );
    }
    final orderId = _nextId('order_demo');
    _paymentOrders.insert(
      0,
      PaymentOrderModel(
        id: _nextId('po'),
        userId: _currentUserId,
        razorpayOrderId: orderId,
        amount: amount,
        purpose: 'wallet_topup',
        status: 'created',
        createdAt: DateTime.now(),
      ),
    );
    return RazorpayCheckoutInit(
      orderId: orderId,
      amount: amount,
      amountPaise: UbtFormatters.rupeesToPaise(amount),
      keyId: 'rzp_demo_only',
      currency: 'INR',
    );
  }

  @override
  Future<RazorpayCheckoutInit> createRazorpayBillCheckout({
    required String providerId,
    required String consumerNumber,
  }) async {
    final bill = await fetchBill(
      providerId: providerId,
      consumerNumber: consumerNumber,
    );
    final orderId = _nextId('order_bill_demo');
    _paymentOrders.insert(
      0,
      PaymentOrderModel(
        id: _nextId('po'),
        userId: _currentUserId,
        razorpayOrderId: orderId,
        amount: bill.amount,
        purpose: 'bill_payment',
        status: 'created',
        createdAt: DateTime.now(),
      ),
    );
    return RazorpayCheckoutInit(
      orderId: orderId,
      amount: bill.amount,
      amountPaise: UbtFormatters.rupeesToPaise(bill.amount),
      keyId: 'rzp_demo_only',
      currency: 'INR',
    );
  }

  @override
  Future<RazorpayVerificationResult> verifyRazorpayPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    if (_settledOrderIds.contains(orderId)) {
      return RazorpayVerificationResult(
        purpose: 'wallet_topup',
        alreadySettled: true,
      );
    }
    final idx = _paymentOrders.indexWhere((o) => o.razorpayOrderId == orderId);
    if (idx < 0) throw Exception('Payment order not found.');
    final order = _paymentOrders[idx];
    _settledOrderIds.add(orderId);
    _paymentOrders[idx] = PaymentOrderModel(
      id: order.id,
      userId: order.userId,
      razorpayOrderId: order.razorpayOrderId,
      razorpayPaymentId: paymentId,
      amount: order.amount,
      purpose: order.purpose,
      status: 'paid',
      createdAt: order.createdAt,
    );

    final wallet = _wallets[_currentUserId]!;
    final newBal = wallet.balance + order.amount;
    _wallets[_currentUserId] = wallet.copyWith(balance: newBal);
    _walletTxns.insert(
      0,
      WalletTxnModel(
        id: _nextId('wt'),
        userId: _currentUserId,
        direction: 'credit',
        amount: order.amount,
        balanceAfter: newBal,
        category: 'topup',
        description: 'Demo Razorpay • $paymentId',
        createdAt: DateTime.now(),
      ),
    );
    return RazorpayVerificationResult(
      purpose: order.purpose,
      paymentId: null,
      alreadySettled: false,
      gatewayCaptured: true,
      billPaid: true,
    );
  }

  @override
  Future<List<SavedBillerModel>> loadSavedBillers() async =>
      _savedBillers.where((b) => b.userId == _currentUserId).toList();

  @override
  Future<void> saveBiller({
    required String providerId,
    required String categoryId,
    required String consumerNumber,
    required String nickname,
  }) async {
    final p = await loadProviderById(providerId);
    _savedBillers.add(
      SavedBillerModel(
        id: _nextId('sb'),
        userId: _currentUserId,
        categoryId: categoryId,
        providerId: providerId,
        nickname: nickname,
        consumerNumber: consumerNumber,
        isFavorite: false,
        providerName: p?.name,
        providerCode: p?.code,
        categoryName: p?.categoryName,
        categorySlug: p?.categorySlug,
        consumerLabel: p?.consumerLabel,
      ),
    );
  }

  @override
  Future<void> toggleFavoriteBiller({
    required String id,
    required bool value,
  }) async {
    final i = _savedBillers.indexWhere((b) => b.id == id);
    if (i >= 0) _savedBillers[i] = _savedBillers[i].copyWith(isFavorite: value);
  }

  @override
  Future<void> deleteSavedBiller(String id) async {
    _savedBillers.removeWhere((b) => b.id == id);
  }

  @override
  Future<List<CashbackRuleModel>> loadCashbackRules() async =>
      List.unmodifiable(_cashbackRules);

  @override
  Future<List<CashbackTxnModel>> loadCashbackTransactions() async =>
      List.unmodifiable(_cashbackTxns);

  @override
  Future<List<ReferralModel>> loadReferrals() async =>
      List.unmodifiable(_referrals);

  @override
  Future<List<BillReminderModel>> loadReminders() async =>
      _reminders.where((r) => r.userId == _currentUserId).toList();

  @override
  Future<void> createReminder({
    required String categoryId,
    required String providerId,
    required String nickname,
    required String consumerNumber,
    required double amount,
    required int dueDay,
    required int remindDaysBefore,
    required bool isAutopay,
  }) async {
    final p = await loadProviderById(providerId);
    _reminders.add(
      BillReminderModel(
        id: _nextId('rem'),
        userId: _currentUserId,
        categoryId: categoryId,
        providerId: providerId,
        nickname: nickname,
        consumerNumber: consumerNumber,
        amount: amount,
        dueDay: dueDay,
        remindDaysBefore: remindDaysBefore,
        isAutopay: isAutopay,
        isActive: true,
        providerName: p?.name,
      ),
    );
  }

  @override
  Future<void> updateReminder({
    required String id,
    bool? isAutopay,
    bool? isActive,
  }) async {
    final i = _reminders.indexWhere((r) => r.id == id);
    if (i >= 0) {
      _reminders[i] = _reminders[i].copyWith(
        isAutopay: isAutopay,
        isActive: isActive,
      );
    }
  }

  @override
  Future<void> deleteReminder(String id) async {
    _reminders.removeWhere((r) => r.id == id);
  }

  @override
  Future<List<NotificationModel>> loadNotifications() async =>
      List.unmodifiable(_notifications);

  @override
  Future<void> markAllNotificationsRead() async {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
  }

  @override
  Future<UserSettingsModel?> loadSettings() async => _settings[_currentUserId];

  @override
  Future<void> updateSettings(UserSettingsModel next) async {
    _settings[_currentUserId] = next;
  }

  @override
  Future<List<ActivityLogModel>> loadActivityLogs() async =>
      List.unmodifiable(_activityLogs);

  @override
  Future<void> recordSecurityLocation({
    required String event,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
    String? provider,
    String? locality,
    String? deviceInfo,
  }) async {
    final accText = accuracyMeters != null
        ? ' (±${accuracyMeters.round()}m)'
        : '';
    final locText = (locality != null && locality.trim().isNotEmpty)
        ? ' • ${locality.trim()}'
        : '';
    final detail =
        '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}$accText$locText';
    final deviceStr =
        '${deviceInfo ?? 'Android'} | lat:${latitude.toStringAsFixed(6)},lng:${longitude.toStringAsFixed(6)}'
        '${provider != null ? ' [$provider]' : ''}';
    _activityLogs.insert(
      0,
      ActivityLogModel(
        id: _nextId('act'),
        action: event,
        detail: detail,
        device: deviceStr,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<KycDocumentModel>> loadKycDocuments() async =>
      _kycDocs.where((d) => d.userId == _currentUserId).toList();

  @override
  Future<void> submitKycDocument({
    required KycDocType docType,
    required String documentNumber,
    required String frontFileName,
    required Uint8List frontBytes,
    String? backFileName,
    Uint8List? backBytes,
  }) async {
    if (frontBytes.length > 5 * 1024 * 1024) {
      throw Exception('File must be under 5 MB');
    }
    _kycDocs.insert(
      0,
      KycDocumentModel(
        id: _nextId('kyc'),
        userId: _currentUserId,
        docType: docType,
        documentNumber: documentNumber.trim().toUpperCase(),
        frontPath: '$_currentUserId/$frontFileName',
        backPath: backFileName != null ? '$_currentUserId/$backFileName' : null,
        status: KycStatus.pending,
        submittedAt: DateTime.now(),
      ),
    );
    final p = _profiles[_currentUserId]!;
    if (p.kycStatus == KycStatus.notStarted ||
        p.kycStatus == KycStatus.rejected) {
      _profiles[_currentUserId] = p.copyWith(kycStatus: KycStatus.pending);
    }
  }

  @override
  Future<void> deleteKycDocument(KycDocumentModel doc) async {
    if (doc.status != KycStatus.pending) {
      throw Exception('Only pending documents can be removed.');
    }
    _kycDocs.removeWhere((d) => d.id == doc.id);
  }

  @override
  Future<String> getKycSignedUrl(String path) async =>
      'https://demo.ubtpay.local/kyc/$path';

  @override
  Future<List<SupportTicketModel>> loadSupportTickets() async =>
      _tickets.where((t) => t.userId == _currentUserId).toList();

  @override
  Future<List<SupportMessageModel>> loadTicketMessages(String ticketId) async =>
      _ticketMessages.where((m) => m.ticketId == ticketId).toList();

  @override
  Future<void> createSupportTicket({
    required String subject,
    required String category,
    required String message,
  }) async {
    final tId = _nextId('tkt');
    _tickets.insert(
      0,
      SupportTicketModel(
        id: tId,
        userId: _currentUserId,
        ticketNumber:
            'TKT${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}',
        subject: subject.trim(),
        category: category,
        status: TicketStatus.open,
        createdAt: DateTime.now(),
      ),
    );
    _ticketMessages.add(
      SupportMessageModel(
        id: _nextId('msg'),
        ticketId: tId,
        sender: 'user',
        message: message.trim(),
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> replySupportTicket({
    required String ticketId,
    required String message,
  }) async {
    _ticketMessages.add(
      SupportMessageModel(
        id: _nextId('msg'),
        ticketId: ticketId,
        sender: 'user',
        message: message.trim(),
        createdAt: DateTime.now(),
      ),
    );
  }

  // ---------------- Rewards ----------------
  @override
  Future<List<CheckinRewardModel>> loadCheckinRewards() async =>
      List.unmodifiable(_checkinRewards);

  @override
  Future<List<SpinSegmentModel>> loadSpinSegments() async =>
      List.unmodifiable(_spinSegments);

  @override
  Future<RewardSettingsModel> loadRewardSettings() async => RewardSettingsModel(
    pointsPerRupee: _pointsPerRupee,
    minRedeemPoints: _minRedeemPoints,
  );

  @override
  Future<List<DailyCheckinModel>> loadCheckins() async =>
      List.unmodifiable(_checkins);

  @override
  Future<List<SpinResultModel>> loadSpins() async => List.unmodifiable(_spins);

  @override
  Future<List<AdCampaignModel>> loadAdCampaigns({
    String placement = 'checkin',
  }) async => _adCampaigns
      .where((a) => a.placement == placement && a.isActive)
      .toList();

  @override
  Future<DailyCheckinModel> performDailyCheckin({String? campaignId}) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (_checkins.any((c) => c.checkinDate == today)) {
      throw Exception('Already checked in today');
    }
    final nextDay = _checkins.isEmpty
        ? 1
        : ((_checkins.first.streakDay % 7) + 1);
    var points = _checkinRewards
        .firstWhere((r) => r.dayIndex == nextDay)
        .points;
    if (campaignId != null) {
      final ad = _adCampaigns
          .where((a) => a.id == campaignId && a.isActive)
          .firstOrNull;
      if (ad == null) throw Exception('Ad campaign unavailable');
      if ((ad.pointsOverride ?? 0) > 0) points = ad.pointsOverride!;
    }
    final row = DailyCheckinModel(
      id: _nextId('dck'),
      checkinDate: today,
      streakDay: nextDay,
      pointsAwarded: points,
    );
    _checkins.insert(0, row);
    final w = _wallets[_currentUserId]!;
    _wallets[_currentUserId] = w.copyWith(
      rewardPoints: w.rewardPoints + points,
    );
    return row;
  }

  @override
  Future<SpinResultModel> performSpinWheel() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (_spins.any((s) => s.spinDate == today)) {
      throw Exception("You have already used today's spin");
    }
    final total = _spinSegments.fold<int>(0, (s, e) => s + e.weight);
    var pick = Random().nextInt(total);
    var chosen = _spinSegments.first;
    for (final seg in _spinSegments) {
      pick -= seg.weight;
      if (pick < 0) {
        chosen = seg;
        break;
      }
    }
    final row = SpinResultModel(
      id: _nextId('spn'),
      segmentId: chosen.id,
      segmentLabel: chosen.label,
      pointsAwarded: chosen.points,
      spinDate: today,
      createdAt: DateTime.now(),
    );
    _spins.insert(0, row);
    if (chosen.points > 0) {
      final w = _wallets[_currentUserId]!;
      _wallets[_currentUserId] = w.copyWith(
        rewardPoints: w.rewardPoints + chosen.points,
      );
    }
    return row;
  }

  @override
  Future<WalletModel> redeemPoints(int points) async {
    if (points < _minRedeemPoints) {
      throw Exception('Minimum $_minRedeemPoints points required');
    }
    if (points % _pointsPerRupee != 0) {
      throw Exception('Redeem in multiples of $_pointsPerRupee');
    }
    final w = _wallets[_currentUserId]!;
    if (w.rewardPoints < points) throw Exception('Not enough reward points');
    final rupees = points / _pointsPerRupee;
    final next = w.copyWith(
      rewardPoints: w.rewardPoints - points,
      cashbackBalance: w.cashbackBalance + rupees,
    );
    _wallets[_currentUserId] = next;
    _cashbackTxns.insert(
      0,
      CashbackTxnModel(
        id: _nextId('cb'),
        source: 'reward_points',
        amount: rupees,
        description: '$points reward points redeemed',
        createdAt: DateTime.now(),
      ),
    );
    return next;
  }
}
