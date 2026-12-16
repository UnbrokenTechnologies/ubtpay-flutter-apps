import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/location/security_location_service.dart';
import '../../core/notifications/local_notifier.dart';
import '../../core/storage/secure_storage.dart';
import '../models/models.dart';
import '../repositories/demo_repository.dart';
import '../repositories/repositories.dart';
import '../repositories/remote_repository.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final secureStoreProvider = Provider<SecureKeyValueStore>(
  (ref) => kIsWeb ? MemorySecureKeyValueStore() : FlutterSecureKeyValueStore(),
);

final localNotificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => kIsWeb
      ? NoopLocalNotificationService()
      : AndroidLocalNotificationService(),
);

final securityLocationServiceProvider = Provider<SecurityLocationService>(
  (ref) =>
      kIsWeb ? NoopSecurityLocationService() : AndroidSecurityLocationService(),
);

final demoBackendStateProvider = Provider<DemoBackendState>(
  (ref) => DemoBackendState(),
);

final _remoteRepositoryProvider = Provider<RemoteUbtPayRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  final store = ref.watch(secureStoreProvider);
  return RemoteUbtPayRepository(
    client: Supabase.instance.client,
    config: cfg,
    secureStore: store,
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  if (cfg.isDemo || (!cfg.hasSupabaseConfig && cfg.allowDemoFallback)) {
    return ref.watch(demoBackendStateProvider);
  }
  return ref.watch(_remoteRepositoryProvider);
});

final billPayRepositoryProvider = Provider<BillPayRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  if (cfg.isDemo || (!cfg.hasSupabaseConfig && cfg.allowDemoFallback)) {
    return ref.watch(demoBackendStateProvider);
  }
  return ref.watch(_remoteRepositoryProvider);
});

final rewardsRepositoryProvider = Provider<RewardsRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  if (cfg.isDemo || (!cfg.hasSupabaseConfig && cfg.allowDemoFallback)) {
    return ref.watch(demoBackendStateProvider);
  }
  return ref.watch(_remoteRepositoryProvider);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._store) : super(ThemeMode.system) {
    _load();
  }

  final SecureKeyValueStore _store;

  Future<void> _load() async {
    final saved = await _store.read(SessionPreferences.themeModeKey);
    if (saved == 'light') state = ThemeMode.light;
    if (saved == 'dark') state = ThemeMode.dark;
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _store.write(SessionPreferences.themeModeKey, mode.name);
  }

  Future<void> toggle() async {
    await setMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(ref.watch(secureStoreProvider)),
);

class AuthState {
  const AuthState({
    this.session,
    this.initialized = false,
    this.isRecoverySession = false,
  });

  final AuthUserSession? session;
  final bool initialized;
  final bool isRecoverySession;

  bool get isAuthenticated => session != null;

  AuthState copyWith({
    AuthUserSession? session,
    bool clearSession = false,
    bool? initialized,
    bool? isRecoverySession,
  }) {
    return AuthState(
      session: clearSession ? null : (session ?? this.session),
      initialized: initialized ?? this.initialized,
      isRecoverySession: isRecoverySession ?? this.isRecoverySession,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref) : super(const AuthState()) {
    restore();
  }

  final Ref _ref;

  Future<void> restore() async {
    try {
      final session = await _ref.read(authRepositoryProvider).restoreSession();
      state = AuthState(session: session, initialized: true);
    } catch (_) {
      state = const AuthState(session: null, initialized: true);
    }
  }

  Future<void> signInWithMobile({
    required String mobile,
    required String password,
    required bool remember,
  }) async {
    final session = await _ref
        .read(authRepositoryProvider)
        .signInWithMobile(
          mobile: mobile,
          password: password,
          remember: remember,
        );
    state = AuthState(session: session, initialized: true);
  }

  void setAuthenticatedSession(AuthUserSession session) {
    state = AuthState(
      session: session,
      initialized: true,
      isRecoverySession: false,
    );
  }

  void markRecoveryReady() {
    state = state.copyWith(isRecoverySession: true, initialized: true);
  }

  Future<void> signOut() async {
    await _ref.read(authRepositoryProvider).signOut();
    state = const AuthState(
      session: null,
      initialized: true,
      isRecoverySession: false,
    );
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref),
);

// Public data
final publicMarketingProvider = FutureProvider<PublicMarketingBundle>(
  (ref) => ref.watch(billPayRepositoryProvider).loadPublicMarketing(),
);

final providersByCategoryProvider =
    FutureProvider.family<List<ProviderModel>, String>(
      (ref, categoryId) =>
          ref.watch(billPayRepositoryProvider).loadProviders(categoryId),
    );

final providerDetailProvider = FutureProvider.family<ProviderModel?, String>(
  (ref, providerId) =>
      ref.watch(billPayRepositoryProvider).loadProviderById(providerId),
);

// Authenticated private data (cleared on logout)
final profileProvider = FutureProvider<ProfileModel?>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return null;
  return ref.watch(billPayRepositoryProvider).loadProfile();
});

final walletProvider = FutureProvider<WalletModel?>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return null;
  return ref.watch(billPayRepositoryProvider).loadWallet();
});

final walletTxnsProvider = FutureProvider<List<WalletTxnModel>>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadWalletTransactions();
});

final paymentsProvider = FutureProvider<List<BillPaymentModel>>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadPayments();
});

final paymentDetailProvider = FutureProvider.family<BillPaymentModel?, String>((
  ref,
  id,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return null;
  return ref.watch(billPayRepositoryProvider).loadPayment(id);
});

final receiptDetailProvider =
    FutureProvider.family<PaymentReceiptModel?, String>((ref, id) async {
      if (!ref.watch(authControllerProvider).isAuthenticated) return null;
      return ref.watch(billPayRepositoryProvider).loadReceipt(id);
    });

final savedBillersProvider = FutureProvider<List<SavedBillerModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadSavedBillers();
});

final cashbackRulesProvider = FutureProvider<List<CashbackRuleModel>>(
  (ref) => ref.watch(billPayRepositoryProvider).loadCashbackRules(),
);

final cashbackTxnsProvider = FutureProvider<List<CashbackTxnModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadCashbackTransactions();
});

final referralsProvider = FutureProvider<List<ReferralModel>>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadReferrals();
});

final remindersProvider = FutureProvider<List<BillReminderModel>>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadReminders();
});

final notificationsProvider = FutureProvider<List<NotificationModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadNotifications();
});

final settingsProvider = FutureProvider<UserSettingsModel?>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return null;
  return ref.watch(billPayRepositoryProvider).loadSettings();
});

final activityLogsProvider = FutureProvider<List<ActivityLogModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadActivityLogs();
});

final kycDocumentsProvider = FutureProvider<List<KycDocumentModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadKycDocuments();
});

final supportTicketsProvider = FutureProvider<List<SupportTicketModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(billPayRepositoryProvider).loadSupportTickets();
});

// Rewards
final checkinRewardsProvider = FutureProvider<List<CheckinRewardModel>>(
  (ref) => ref.watch(rewardsRepositoryProvider).loadCheckinRewards(),
);

final spinSegmentsProvider = FutureProvider<List<SpinSegmentModel>>(
  (ref) => ref.watch(rewardsRepositoryProvider).loadSpinSegments(),
);

final rewardSettingsProvider = FutureProvider<RewardSettingsModel>(
  (ref) => ref.watch(rewardsRepositoryProvider).loadRewardSettings(),
);

final dailyCheckinsProvider = FutureProvider<List<DailyCheckinModel>>((
  ref,
) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(rewardsRepositoryProvider).loadCheckins();
});

final spinResultsProvider = FutureProvider<List<SpinResultModel>>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return [];
  return ref.watch(rewardsRepositoryProvider).loadSpins();
});

final adCampaignsProvider = FutureProvider<List<AdCampaignModel>>(
  (ref) => ref
      .watch(rewardsRepositoryProvider)
      .loadAdCampaigns(placement: 'checkin'),
);

class SecurityLocationTracker {
  SecurityLocationTracker(this._ref);

  final Ref _ref;
  bool _inFlight = false;
  bool _askedThisSession = false;
  DateTime? _lastCapturedAt;

  void resetSession() {
    _askedThisSession = false;
    _lastCapturedAt = null;
  }

  Future<SecurityLocationSnapshot?> captureAndStore({
    String event = 'security_location',
    bool force = false,
    bool requestPermission = false,
  }) async {
    if (!_ref.read(authControllerProvider).isAuthenticated) return null;
    if (!force &&
        _lastCapturedAt != null &&
        DateTime.now().difference(_lastCapturedAt!) <
            const Duration(minutes: 10)) {
      return null;
    }
    if (_inFlight) return null;
    _inFlight = true;
    try {
      final shouldRequest = requestPermission && (force || !_askedThisSession);
      if (requestPermission && !force) {
        _askedThisSession = true;
      }
      final snap = await _ref
          .read(securityLocationServiceProvider)
          .captureLocation(requestIfNeeded: shouldRequest);
      if (snap == null) return null;
      _lastCapturedAt = DateTime.now();
      await _ref
          .read(billPayRepositoryProvider)
          .recordSecurityLocation(
            event: event,
            latitude: snap.latitude,
            longitude: snap.longitude,
            accuracyMeters: snap.accuracyMeters,
            provider: snap.provider,
            locality: snap.locality,
            deviceInfo: snap.deviceInfo,
          );
      _ref.invalidate(activityLogsProvider);
      return snap;
    } catch (_) {
      return null;
    } finally {
      _inFlight = false;
    }
  }
}

final securityLocationTrackerProvider = Provider<SecurityLocationTracker>(
  (ref) => SecurityLocationTracker(ref),
);
