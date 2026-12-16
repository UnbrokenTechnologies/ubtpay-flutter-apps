import 'dart:typed_data';
import '../models/models.dart';

class PublicMarketingBundle {
  const PublicMarketingBundle({
    required this.categories,
    required this.offers,
    required this.coupons,
    required this.banners,
    required this.company,
  });

  final List<BillCategoryModel> categories;
  final List<OfferModel> offers;
  final List<CouponModel> coupons;
  final List<BannerModel> banners;
  final CompanySettingsModel company;
}

class RazorpayCheckoutInit {
  const RazorpayCheckoutInit({
    required this.orderId,
    required this.amount,
    required this.amountPaise,
    required this.keyId,
    required this.currency,
  });

  final String orderId;
  final double amount;
  final int amountPaise;
  final String keyId;
  final String currency;
}

class RazorpayVerificationResult {
  const RazorpayVerificationResult({
    required this.purpose,
    this.paymentId,
    this.alreadySettled = false,
    this.gatewayCaptured = true,
    this.billPaid = true,
    this.message,
  });

  final String purpose;
  final String? paymentId;
  final bool alreadySettled;
  final bool gatewayCaptured;
  final bool billPaid;
  final String? message;
}

enum SignUpOutcome { otpCodeSent, confirmationLinkSent }

abstract class AuthRepository {
  Future<AuthUserSession?> restoreSession();
  Future<AuthUserSession> signInWithMobile({
    required String mobile,
    required String password,
    required bool remember,
  });
  Future<SignUpOutcome> signUp({
    required String fullName,
    required String mobile,
    required String email,
    required String password,
    String? referralCode,
  });
  Future<AuthUserSession?> verifyEmailOtp({
    required String email,
    required String otp,
  });
  Future<void> resendEmailOtp({required String email, String? name});
  Future<void> requestPasswordReset({required String mobile});
  Future<void> updatePassword({required String newPassword});
  Future<void> signOut();
}

abstract class BillPayRepository {
  Future<PublicMarketingBundle> loadPublicMarketing();
  Future<List<ProviderModel>> loadProviders(String categoryId);
  Future<ProviderModel?> loadProviderById(String providerId);
  Future<FetchedBillModel> fetchBill({
    required String providerId,
    required String consumerNumber,
  });

  Future<ProfileModel?> loadProfile();
  Future<void> updateProfile({
    required String fullName,
    String? addressLine,
    String? city,
    String? state,
    String? pincode,
  });

  Future<WalletModel?> loadWallet();
  Future<List<WalletTxnModel>> loadWalletTransactions();
  Future<List<BillPaymentModel>> loadPayments();
  Future<BillPaymentModel?> loadPayment(String paymentId);
  Future<PaymentReceiptModel?> loadReceipt(String paymentId);

  Future<String> payBillWithWallet({
    required String providerId,
    required String consumerNumber,
    required String idempotencyKey,
  });

  Future<RazorpayCheckoutInit> createRazorpayTopupCheckout({
    required double amount,
  });
  Future<RazorpayCheckoutInit> createRazorpayBillCheckout({
    required String providerId,
    required String consumerNumber,
  });
  Future<RazorpayVerificationResult> verifyRazorpayPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  });

  Future<List<SavedBillerModel>> loadSavedBillers();
  Future<void> saveBiller({
    required String providerId,
    required String categoryId,
    required String consumerNumber,
    required String nickname,
  });
  Future<void> toggleFavoriteBiller({required String id, required bool value});
  Future<void> deleteSavedBiller(String id);

  Future<List<CashbackRuleModel>> loadCashbackRules();
  Future<List<CashbackTxnModel>> loadCashbackTransactions();
  Future<List<ReferralModel>> loadReferrals();

  Future<List<BillReminderModel>> loadReminders();
  Future<void> createReminder({
    required String categoryId,
    required String providerId,
    required String nickname,
    required String consumerNumber,
    required double amount,
    required int dueDay,
    required int remindDaysBefore,
    required bool isAutopay,
  });
  Future<void> updateReminder({
    required String id,
    bool? isAutopay,
    bool? isActive,
  });
  Future<void> deleteReminder(String id);

  Future<List<NotificationModel>> loadNotifications();
  Future<void> markAllNotificationsRead();

  Future<UserSettingsModel?> loadSettings();
  Future<void> updateSettings(UserSettingsModel next);
  Future<List<ActivityLogModel>> loadActivityLogs();
  Future<void> recordSecurityLocation({
    required String event,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
    String? provider,
    String? locality,
    String? deviceInfo,
  });

  Future<List<KycDocumentModel>> loadKycDocuments();
  Future<void> submitKycDocument({
    required KycDocType docType,
    required String documentNumber,
    required String frontFileName,
    required Uint8List frontBytes,
    String? backFileName,
    Uint8List? backBytes,
  });
  Future<void> deleteKycDocument(KycDocumentModel doc);
  Future<String> getKycSignedUrl(String path);

  Future<List<SupportTicketModel>> loadSupportTickets();
  Future<List<SupportMessageModel>> loadTicketMessages(String ticketId);
  Future<void> createSupportTicket({
    required String subject,
    required String category,
    required String message,
  });
  Future<void> replySupportTicket({
    required String ticketId,
    required String message,
  });
}

abstract class RewardsRepository {
  Future<List<CheckinRewardModel>> loadCheckinRewards();
  Future<List<SpinSegmentModel>> loadSpinSegments();
  Future<RewardSettingsModel> loadRewardSettings();
  Future<List<DailyCheckinModel>> loadCheckins();
  Future<List<SpinResultModel>> loadSpins();
  Future<List<AdCampaignModel>> loadAdCampaigns({String placement = 'checkin'});
  Future<DailyCheckinModel> performDailyCheckin({String? campaignId});
  Future<SpinResultModel> performSpinWheel();
  Future<WalletModel> redeemPoints(int points);
}
