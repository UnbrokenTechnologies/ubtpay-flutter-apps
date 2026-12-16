import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/storage/secure_storage.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';
import 'repositories.dart';

/// Production/Sandbox repository talking to Supabase + the versioned HTTPS backend adapter (/v1/*).
/// Never embeds service_role, Razorpay secrets, or SMTP credentials.
/// Never calls unsafe direct wallet_topup RPC.
class RemoteUbtPayRepository
    implements AuthRepository, BillPayRepository, RewardsRepository {
  RemoteUbtPayRepository({
    required this.client,
    required this.config,
    required this.secureStore,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final SupabaseClient client;
  final AppConfig config;
  final SecureKeyValueStore secureStore;
  final http.Client _http;
  bool _usingCustomOtpEdge = false;

  String? get _uid => client.auth.currentUser?.id;

  Map<String, String> _authHeaders() {
    final token = client.auth.currentSession?.accessToken;
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> _postApi(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
    Map<String, String>? extraHeaders,
  }) async {
    final base = config.apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      throw Exception(
        'Backend adapter URL (API_BASE_URL) is not configured. Start ubtpay_flutter/backend or pass API_BASE_URL.',
      );
    }
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{
      if (auth) ..._authHeaders() else 'Content-Type': 'application/json',
      ...?extraHeaders,
    };
    final res = await _http
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 20));
    final parsed = res.body.isNotEmpty
        ? (jsonDecode(res.body) as Map<String, dynamic>)
        : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (parsed['error'] as String?) ?? 'Request failed (${res.statusCode})',
      );
    }
    return parsed;
  }

  Future<Map<String, dynamic>> _callBackendOrEdge(
    String apiPath,
    String edgeFn,
    Map<String, dynamic> body, {
    bool auth = true,
    Map<String, String>? extraHeaders,
  }) async {
    if (config.apiBaseUrl.trim().isNotEmpty) {
      return _postApi(apiPath, body, auth: auth, extraHeaders: extraHeaders);
    }
    try {
      final res = await client.functions.invoke(
        edgeFn,
        body: body,
        headers: extraHeaders,
      );
      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};
      if (res.status >= 400 ||
          data['ok'] == false ||
          data['success'] == false) {
        throw Exception(
          (data['error'] as String?) ??
              (data['message'] as String?) ??
              'Request failed (${res.status})',
        );
      }
      return data;
    } on FunctionException catch (e) {
      if (e.status == 404) {
        if (edgeFn == 'login-mobile') {
          throw Exception(
            'Mobile sign-in requires deploying the "login-mobile" Supabase Edge Function. Please sign in with your registered email address.',
          );
        }
        if (edgeFn == 'request-password-reset') {
          throw Exception(
            'Mobile reset requires deploying the "request-password-reset" Supabase Edge Function. Please enter your registered email address.',
          );
        }
        throw Exception(
          'Supabase Edge Function "$edgeFn" is not deployed yet on this project.',
        );
      }
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : details is Map && details['message'] != null
          ? details['message'].toString()
          : (e.reasonPhrase ?? 'Edge function request failed (${e.status})');
      throw Exception(msg);
    }
  }

  // ---------------- Auth ----------------
  @override
  Future<AuthUserSession?> restoreSession() async {
    final remember = await secureStore.read(SessionPreferences.rememberKey);
    if (remember == '0') {
      await client.auth.signOut();
      return null;
    }
    final session = client.auth.currentSession;
    if (session == null) return null;
    return AuthUserSession(
      userId: session.user.id,
      email: session.user.email ?? '',
      accessToken: session.accessToken,
    );
  }

  @override
  Future<AuthUserSession> signInWithMobile({
    required String mobile,
    required String password,
    required bool remember,
  }) async {
    final trimmed = mobile.trim();
    late final Session session;
    if (trimmed.contains('@')) {
      try {
        final authRes = await client.auth.signInWithPassword(
          email: trimmed,
          password: password,
        );
        if (authRes.session == null) {
          throw Exception('Incorrect email or password.');
        }
        session = authRes.session!;
      } on AuthException catch (e) {
        throw Exception(e.message);
      }
    } else {
      final data = await _callBackendOrEdge(
        '/v1/auth/login-mobile',
        'login-mobile',
        {
          'mobile': UbtFormatters.normalizeMobile(trimmed),
          'password': password,
        },
        auth: false,
      );
      final refreshToken = data['refresh_token'] as String?;
      if (refreshToken == null) {
        throw Exception((data['error'] as String?) ?? 'Sign in failed.');
      }
      final authRes = await client.auth.setSession(refreshToken);
      if (authRes.session == null) {
        throw Exception('Could not establish session.');
      }
      session = authRes.session!;
    }

    await secureStore.write(
      SessionPreferences.rememberKey,
      remember ? '1' : '0',
    );
    return AuthUserSession(
      userId: session.user.id,
      email: session.user.email ?? '',
      accessToken: session.accessToken,
    );
  }

  @override
  Future<SignUpOutcome> signUp({
    required String fullName,
    required String mobile,
    required String email,
    required String password,
    String? referralCode,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedMobile = UbtFormatters.normalizeMobile(mobile);
    final cleanRef = referralCode?.trim().toUpperCase();
    try {
      final res = await client.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {
          'full_name': fullName.trim(),
          'mobile_number': normalizedMobile,
          if (cleanRef != null && cleanRef.isNotEmpty)
            'referral_code': cleanRef,
        },
      );
      if (res.user == null) {
        throw Exception('Account registration failed.');
      }
      if (res.user?.identities?.isEmpty == true) {
        throw Exception(
          'An account with this email already exists. Try signing in.',
        );
      }
    } on AuthException catch (e) {
      final msg = e.message;
      if (RegExp(r'already', caseSensitive: false).hasMatch(msg)) {
        throw Exception(
          'An account with this email already exists. Try signing in.',
        );
      }
      if (RegExp(
        r'database error|duplicate|unique|mobile_number',
        caseSensitive: false,
      ).hasMatch(msg)) {
        throw Exception(
          'This mobile number or email is already registered. Try signing in.',
        );
      }
      if (RegExp(
        r'rate|too many|seconds|limit',
        caseSensitive: false,
      ).hasMatch(msg)) {
        throw Exception(
          'Too many signup attempts right now. Please wait a minute and try again.',
        );
      }
      throw Exception(msg);
    }

    try {
      await _callBackendOrEdge('/v1/auth/send-email-otp', 'send-email-otp', {
        'email': normalizedEmail,
        'name': fullName.trim(),
      }, auth: false);
      _usingCustomOtpEdge = true;
      return SignUpOutcome.otpCodeSent;
    } catch (_) {
      // Supabase Auth's built-in mailer (e.g. verify@verify.ubtpay.in) already
      // sends the confirmation email on signUp when custom OTP secrets aren't set.
      _usingCustomOtpEdge = false;
      return SignUpOutcome.confirmationLinkSent;
    }
  }

  @override
  Future<AuthUserSession?> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanOtp = otp.trim();
    if (_usingCustomOtpEdge) {
      final data = await _callBackendOrEdge(
        '/v1/auth/verify-email-otp',
        'verify-email-otp',
        {'email': cleanEmail, 'otp': cleanOtp},
        auth: false,
      );
      if (data['success'] != true) {
        throw Exception(
          (data['message'] as String?) ?? 'OTP verification failed.',
        );
      }
      final refreshToken = data['refresh_token'] as String?;
      if (refreshToken != null && refreshToken.isNotEmpty) {
        final authRes = await client.auth.setSession(refreshToken);
        final session = authRes.session ?? client.auth.currentSession;
        if (session != null) {
          await secureStore.write(SessionPreferences.rememberKey, '1');
          return AuthUserSession(
            userId: session.user.id,
            email: session.user.email ?? cleanEmail,
            accessToken: session.accessToken,
          );
        }
      }
      return null;
    }

    try {
      final res = await client.auth.verifyOTP(
        email: cleanEmail,
        token: cleanOtp,
        type: OtpType.signup,
      );
      if (res.user == null && res.session == null) {
        throw Exception('Invalid or expired verification code.');
      }
      final session = res.session ?? client.auth.currentSession;
      if (session != null) {
        await secureStore.write(SessionPreferences.rememberKey, '1');
        return AuthUserSession(
          userId: session.user.id,
          email: session.user.email ?? cleanEmail,
          accessToken: session.accessToken,
        );
      }
      return null;
    } on AuthException catch (e) {
      if (RegExp(
        r'expired|invalid|token',
        caseSensitive: false,
      ).hasMatch(e.message)) {
        throw Exception(
          'Invalid or expired verification code. Please check the code or request a new one.',
        );
      }
      throw Exception(e.message);
    }
  }

  @override
  Future<void> resendEmailOtp({required String email, String? name}) async {
    final cleanEmail = email.trim();
    if (_usingCustomOtpEdge) {
      await _callBackendOrEdge('/v1/auth/send-email-otp', 'send-email-otp', {
        'email': cleanEmail,
        if (name != null) 'name': name.trim(),
      }, auth: false);
      return;
    }

    try {
      await client.auth.resend(type: OtpType.signup, email: cleanEmail);
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  @override
  Future<void> requestPasswordReset({required String mobile}) async {
    final trimmed = mobile.trim();
    if (trimmed.contains('@')) {
      try {
        await client.auth.resetPasswordForEmail(
          trimmed,
          redirectTo: 'ubtpay://reset-password',
        );
        return;
      } on AuthException catch (e) {
        throw Exception(e.message);
      }
    }
    await _callBackendOrEdge(
      '/v1/auth/request-password-reset',
      'request-password-reset',
      {
        'mobile': UbtFormatters.normalizeMobile(trimmed),
        'redirectTo': 'ubtpay://reset-password',
      },
      auth: false,
    );
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<void> signOut() async {
    await secureStore.delete(SessionPreferences.rememberKey);
    await client.auth.signOut();
  }

  // ---------------- Public & BillPay ----------------
  @override
  Future<PublicMarketingBundle> loadPublicMarketing() async {
    final results = await Future.wait<dynamic>([
      client
          .from('bill_categories')
          .select('*')
          .eq('is_active', true)
          .order('sort_order'),
      client
          .from('offers')
          .select('*')
          .eq('is_active', true)
          .order('sort_order'),
      client
          .from('coupons')
          .select('*')
          .eq('is_active', true)
          .order('created_at'),
      client
          .from('banners')
          .select('*')
          .eq('is_active', true)
          .order('sort_order'),
      client
          .from('company_settings')
          .select('*')
          .eq('singleton', true)
          .maybeSingle(),
    ]);
    final cats = (results[0] as List<dynamic>)
        .map((e) => BillCategoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final offers = (results[1] as List<dynamic>)
        .map((e) => OfferModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final coupons = (results[2] as List<dynamic>)
        .map((e) => CouponModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final banners = (results[3] as List<dynamic>)
        .map((e) => BannerModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final companyJson =
        (results[4] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return PublicMarketingBundle(
      categories: cats,
      offers: offers,
      coupons: coupons,
      banners: banners,
      company: CompanySettingsModel.fromJson(companyJson),
    );
  }

  @override
  Future<List<ProviderModel>> loadProviders(String categoryId) async {
    final rows = await client
        .from('providers')
        .select('*, bill_categories(id, name, slug, icon, consumer_label)')
        .eq('category_id', categoryId)
        .eq('is_active', true)
        .order('name');
    return (rows as List<dynamic>)
        .map((e) => ProviderModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ProviderModel?> loadProviderById(String providerId) async {
    final row = await client
        .from('providers')
        .select('*, bill_categories(id, name, slug, icon, consumer_label)')
        .eq('id', providerId)
        .maybeSingle();
    if (row == null) return null;
    return ProviderModel.fromJson(row);
  }

  @override
  Future<FetchedBillModel> fetchBill({
    required String providerId,
    required String consumerNumber,
  }) async {
    final res = await _callBackendOrEdge('/v1/bills/fetch', 'bills-fetch', {
      'providerId': providerId,
      'consumerNumber': consumerNumber.trim().toUpperCase(),
    });
    return FetchedBillModel.fromJson(res);
  }

  @override
  Future<ProfileModel?> loadProfile() async {
    final uid = _uid;
    if (uid == null) return null;
    final row = await client
        .from('profiles')
        .select('*')
        .eq('id', uid)
        .maybeSingle();
    return row == null ? null : ProfileModel.fromJson(row);
  }

  @override
  Future<void> updateProfile({
    required String fullName,
    String? addressLine,
    String? city,
    String? state,
    String? pincode,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    await client
        .from('profiles')
        .update({
          'full_name': fullName.trim(),
          'address_line': addressLine?.trim().isEmpty == true
              ? null
              : addressLine?.trim(),
          'city': city?.trim().isEmpty == true ? null : city?.trim(),
          'state': state?.trim().isEmpty == true ? null : state?.trim(),
          'pincode': pincode?.trim().isEmpty == true ? null : pincode?.trim(),
        })
        .eq('id', uid);
  }

  @override
  Future<WalletModel?> loadWallet() async {
    final uid = _uid;
    if (uid == null) return null;
    final row = await client
        .from('wallets')
        .select('*')
        .eq('user_id', uid)
        .maybeSingle();
    return row == null ? null : WalletModel.fromJson(row);
  }

  @override
  Future<List<WalletTxnModel>> loadWalletTransactions() async {
    final rows = await client
        .from('wallet_transactions')
        .select('*')
        .order('created_at', ascending: false)
        .limit(50);
    return (rows as List<dynamic>)
        .map((e) => WalletTxnModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<BillPaymentModel>> loadPayments() async {
    final rows = await client
        .from('bill_payments')
        .select(
          '*, providers(id, name, logo_text), bill_categories(id, name, slug, icon)',
        )
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List<dynamic>)
        .map((e) => BillPaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<BillPaymentModel?> loadPayment(String paymentId) async {
    final row = await client
        .from('bill_payments')
        .select(
          '*, providers(id, name, logo_text), bill_categories(id, name, slug, icon)',
        )
        .eq('id', paymentId)
        .maybeSingle();
    return row == null ? null : BillPaymentModel.fromJson(row);
  }

  @override
  Future<PaymentReceiptModel?> loadReceipt(String paymentId) async {
    final row = await client
        .from('payment_receipts')
        .select('*')
        .eq('payment_id', paymentId)
        .maybeSingle();
    return row == null ? null : PaymentReceiptModel.fromJson(row);
  }

  @override
  Future<String> payBillWithWallet({
    required String providerId,
    required String consumerNumber,
    required String idempotencyKey,
  }) async {
    final res = await _callBackendOrEdge(
      '/v1/bills/pay-wallet',
      'bills-pay-wallet',
      {
        'providerId': providerId,
        'consumerNumber': consumerNumber.trim().toUpperCase(),
        'idempotencyKey': idempotencyKey,
      },
      extraHeaders: {'Idempotency-Key': idempotencyKey},
    );
    return res['paymentId'] as String;
  }

  @override
  Future<RazorpayCheckoutInit> createRazorpayTopupCheckout({
    required double amount,
  }) async {
    final res = await _callBackendOrEdge(
      '/v1/payments/razorpay/checkout',
      'razorpay-checkout',
      {'purpose': 'wallet_topup', 'amount': amount},
    );
    return RazorpayCheckoutInit(
      orderId: res['orderId'] as String,
      amount: (res['amount'] as num).toDouble(),
      amountPaise: (res['amountPaise'] as num).toInt(),
      keyId: res['keyId'] as String,
      currency: (res['currency'] as String?) ?? 'INR',
    );
  }

  @override
  Future<RazorpayCheckoutInit> createRazorpayBillCheckout({
    required String providerId,
    required String consumerNumber,
  }) async {
    final res = await _callBackendOrEdge(
      '/v1/payments/razorpay/checkout',
      'razorpay-checkout',
      {
        'purpose': 'bill_payment',
        'providerId': providerId,
        'consumerNumber': consumerNumber.trim().toUpperCase(),
      },
    );
    return RazorpayCheckoutInit(
      orderId: res['orderId'] as String,
      amount: (res['amount'] as num).toDouble(),
      amountPaise: (res['amountPaise'] as num).toInt(),
      keyId: res['keyId'] as String,
      currency: (res['currency'] as String?) ?? 'INR',
    );
  }

  @override
  Future<RazorpayVerificationResult> verifyRazorpayPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final res = await _callBackendOrEdge(
      '/v1/payments/razorpay/verify',
      'razorpay-verify',
      {
        'razorpayOrderId': orderId,
        'razorpayPaymentId': paymentId,
        'razorpaySignature': signature,
      },
    );
    return RazorpayVerificationResult(
      purpose: (res['purpose'] as String?) ?? 'wallet_topup',
      paymentId: res['paymentId'] as String?,
      alreadySettled: (res['alreadySettled'] as bool?) ?? false,
      gatewayCaptured: (res['gatewayCaptured'] as bool?) ?? true,
      billPaid: (res['billPaid'] as bool?) ?? true,
      message: res['message'] as String?,
    );
  }

  @override
  Future<List<SavedBillerModel>> loadSavedBillers() async {
    final rows = await client
        .from('saved_billers')
        .select(
          '*, providers(id, name, code, logo_text), bill_categories(id, name, slug, icon, consumer_label)',
        )
        .order('is_favorite', ascending: false)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => SavedBillerModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveBiller({
    required String providerId,
    required String categoryId,
    required String consumerNumber,
    required String nickname,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    await client.from('saved_billers').insert({
      'user_id': uid,
      'provider_id': providerId,
      'category_id': categoryId,
      'consumer_number': consumerNumber.trim().toUpperCase(),
      'nickname': nickname.trim(),
    });
  }

  @override
  Future<void> toggleFavoriteBiller({
    required String id,
    required bool value,
  }) async {
    await client
        .from('saved_billers')
        .update({'is_favorite': value})
        .eq('id', id);
  }

  @override
  Future<void> deleteSavedBiller(String id) async {
    await client.from('saved_billers').delete().eq('id', id);
  }

  @override
  Future<List<CashbackRuleModel>> loadCashbackRules() async {
    final rows = await client
        .from('cashback_rules')
        .select('*')
        .order('value', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => CashbackRuleModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<CashbackTxnModel>> loadCashbackTransactions() async {
    final rows = await client
        .from('cashback_transactions')
        .select('*')
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List<dynamic>)
        .map((e) => CashbackTxnModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<ReferralModel>> loadReferrals() async {
    final rows = await client
        .from('referrals')
        .select('*')
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => ReferralModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<BillReminderModel>> loadReminders() async {
    final rows = await client
        .from('bill_reminders')
        .select(
          '*, providers(id, name, logo_text), bill_categories(id, name, slug, icon, consumer_label)',
        )
        .order('due_day');
    return (rows as List<dynamic>)
        .map((e) => BillReminderModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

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
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    await client.from('bill_reminders').insert({
      'user_id': uid,
      'category_id': categoryId,
      'provider_id': providerId,
      'nickname': nickname.trim(),
      'consumer_number': consumerNumber.trim(),
      'amount': amount,
      'due_day': dueDay,
      'remind_days_before': remindDaysBefore,
      'is_autopay': isAutopay,
    });
  }

  @override
  Future<void> updateReminder({
    required String id,
    bool? isAutopay,
    bool? isActive,
  }) async {
    final patch = <String, dynamic>{};
    if (isAutopay != null) patch['is_autopay'] = isAutopay;
    if (isActive != null) patch['is_active'] = isActive;
    await client.from('bill_reminders').update(patch).eq('id', id);
  }

  @override
  Future<void> deleteReminder(String id) async {
    await client.from('bill_reminders').delete().eq('id', id);
  }

  @override
  Future<List<NotificationModel>> loadNotifications() async {
    final rows = await client
        .from('notifications')
        .select('*')
        .order('created_at', ascending: false)
        .limit(60);
    return (rows as List<dynamic>)
        .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await client
        .from('notifications')
        .update({'is_read': true})
        .eq('is_read', false);
  }

  @override
  Future<UserSettingsModel?> loadSettings() async {
    final uid = _uid;
    if (uid == null) return null;
    final row = await client
        .from('user_settings')
        .select('*')
        .eq('user_id', uid)
        .maybeSingle();
    return row == null ? null : UserSettingsModel.fromJson(row);
  }

  @override
  Future<void> updateSettings(UserSettingsModel next) async {
    await client
        .from('user_settings')
        .update({
          'inapp_enabled': next.inappEnabled,
          'email_enabled': next.emailEnabled,
          'push_enabled': next.pushEnabled,
          'marketing_enabled': next.marketingEnabled,
          'profile_visible': next.profileVisible,
        })
        .eq('user_id', next.userId);
  }

  @override
  Future<List<ActivityLogModel>> loadActivityLogs() async {
    final rows = await client
        .from('activity_logs')
        .select('*')
        .order('created_at', ascending: false)
        .limit(30);
    return (rows as List<dynamic>)
        .map((e) => ActivityLogModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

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
    final uid = _uid;
    if (uid == null) return;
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
    await client.from('activity_logs').insert({
      'user_id': uid,
      'action': event,
      'detail': detail,
      'device': deviceStr,
    });
  }

  @override
  Future<List<KycDocumentModel>> loadKycDocuments() async {
    final rows = await client
        .from('kyc_documents')
        .select('*')
        .order('submitted_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => KycDocumentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> submitKycDocument({
    required KycDocType docType,
    required String documentNumber,
    required String frontFileName,
    required Uint8List frontBytes,
    String? backFileName,
    Uint8List? backBytes,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('You must be signed in.');
    if (frontBytes.length > 5 * 1024 * 1024 ||
        (backBytes != null && backBytes.length > 5 * 1024 * 1024)) {
      throw Exception('File must be under 5 MB');
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final base = '$uid/${docType.value}-$stamp';

    String extOf(String name) =>
        name.contains('.') ? name.split('.').last.toLowerCase() : 'bin';

    final frontPath = '$base-front.${extOf(frontFileName)}';
    await client.storage
        .from('kyc-documents')
        .uploadBinary(frontPath, frontBytes);

    String? backPath;
    if (backFileName != null && backBytes != null) {
      backPath = '$base-back.${extOf(backFileName)}';
      await client.storage
          .from('kyc-documents')
          .uploadBinary(backPath, backBytes);
    }

    await client.from('kyc_documents').insert({
      'user_id': uid,
      'doc_type': docType.value,
      'document_number': documentNumber.trim().toUpperCase(),
      'front_path': frontPath,
      'back_path': backPath,
    });
  }

  @override
  Future<void> deleteKycDocument(KycDocumentModel doc) async {
    final paths = [doc.frontPath, if (doc.backPath != null) doc.backPath!];
    if (paths.isNotEmpty) {
      await client.storage.from('kyc-documents').remove(paths);
    }
    await client.from('kyc_documents').delete().eq('id', doc.id);
  }

  @override
  Future<String> getKycSignedUrl(String path) async =>
      client.storage.from('kyc-documents').createSignedUrl(path, 60);

  @override
  Future<List<SupportTicketModel>> loadSupportTickets() async {
    final rows = await client
        .from('support_tickets')
        .select('*')
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => SupportTicketModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<SupportMessageModel>> loadTicketMessages(String ticketId) async {
    final rows = await client
        .from('support_messages')
        .select('*')
        .eq('ticket_id', ticketId)
        .order('created_at');
    return (rows as List<dynamic>)
        .map((e) => SupportMessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> createSupportTicket({
    required String subject,
    required String category,
    required String message,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final ticketNumber = 'TKT${stamp.substring(stamp.length - 8)}';
    final ticket = await client
        .from('support_tickets')
        .insert({
          'user_id': uid,
          'subject': subject.trim(),
          'category': category,
          'ticket_number': ticketNumber,
        })
        .select()
        .single();
    await client.from('support_messages').insert({
      'ticket_id': ticket['id'],
      'user_id': uid,
      'sender': 'user',
      'message': message.trim(),
    });
  }

  @override
  Future<void> replySupportTicket({
    required String ticketId,
    required String message,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    await client.from('support_messages').insert({
      'ticket_id': ticketId,
      'user_id': uid,
      'sender': 'user',
      'message': message.trim(),
    });
  }

  // ---------------- Rewards ----------------
  @override
  Future<List<CheckinRewardModel>> loadCheckinRewards() async {
    final rows = await client
        .from('checkin_rewards')
        .select('*')
        .eq('is_active', true)
        .order('day_index');
    return (rows as List<dynamic>)
        .map((e) => CheckinRewardModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<SpinSegmentModel>> loadSpinSegments() async {
    final rows = await client
        .from('spin_segments')
        .select('*')
        .eq('is_active', true)
        .order('sort_order');
    return (rows as List<dynamic>)
        .map((e) => SpinSegmentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<RewardSettingsModel> loadRewardSettings() async {
    final rows = await client.from('reward_settings').select('*');
    final map = <String, int>{};
    for (final r in rows as List<dynamic>) {
      final m = r as Map<String, dynamic>;
      map[m['key'] as String] = (m['value'] as num).toInt();
    }
    return RewardSettingsModel(
      pointsPerRupee: map['points_per_rupee'] ?? 10,
      minRedeemPoints: map['min_redeem_points'] ?? 100,
    );
  }

  @override
  Future<List<DailyCheckinModel>> loadCheckins() async {
    final rows = await client
        .from('daily_checkins')
        .select('*')
        .order('checkin_date', ascending: false)
        .limit(60);
    return (rows as List<dynamic>)
        .map((e) => DailyCheckinModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<SpinResultModel>> loadSpins() async {
    final rows = await client
        .from('spin_results')
        .select('*')
        .order('created_at', ascending: false)
        .limit(30);
    return (rows as List<dynamic>)
        .map((e) => SpinResultModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<AdCampaignModel>> loadAdCampaigns({
    String placement = 'checkin',
  }) async {
    final rows = await client
        .from('ad_campaigns')
        .select('*')
        .eq('placement', placement)
        .eq('is_active', true)
        .order('sort_order');
    return (rows as List<dynamic>)
        .map((e) => AdCampaignModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<DailyCheckinModel> performDailyCheckin({String? campaignId}) async {
    final res = await client.rpc(
      'daily_checkin',
      params: {'p_campaign_id': ?campaignId},
    );
    return DailyCheckinModel.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<SpinResultModel> performSpinWheel() async {
    final res = await client.rpc('spin_wheel');
    return SpinResultModel.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<WalletModel> redeemPoints(int points) async {
    final res = await client.rpc('redeem_points', params: {'p_points': points});
    return WalletModel.fromJson(res as Map<String, dynamic>);
  }
}
