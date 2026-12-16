enum KycStatus {
  notStarted('not_started'),
  pending('pending'),
  verified('verified'),
  rejected('rejected');

  const KycStatus(this.value);
  final String value;

  String get label {
    switch (this) {
      case KycStatus.notStarted:
        return 'Not started';
      case KycStatus.pending:
        return 'Under review';
      case KycStatus.verified:
        return 'Verified';
      case KycStatus.rejected:
        return 'Rejected';
    }
  }

  static KycStatus fromString(String? raw) {
    return KycStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => KycStatus.notStarted,
    );
  }
}

enum KycDocType {
  aadhaar('aadhaar', 'Aadhaar card', true),
  pan('pan', 'PAN card', false),
  passport('passport', 'Passport', true),
  drivingLicense('driving_license', 'Driving licence', true),
  voterId('voter_id', 'Voter ID', true);

  const KycDocType(this.value, this.label, this.needsBack);
  final String value;
  final String label;
  final bool needsBack;

  static KycDocType fromString(String? raw) {
    return KycDocType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => KycDocType.aadhaar,
    );
  }
}

enum PaymentStatus {
  pending('pending'),
  processing('processing'),
  success('success'),
  failed('failed'),
  refunded('refunded');

  const PaymentStatus(this.value);
  final String value;

  static PaymentStatus fromString(String? raw) {
    return PaymentStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => PaymentStatus.pending,
    );
  }
}

enum TicketStatus {
  open('open'),
  inProgress('in_progress'),
  resolved('resolved'),
  closed('closed');

  const TicketStatus(this.value);
  final String value;

  static TicketStatus fromString(String? raw) {
    return TicketStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TicketStatus.open,
    );
  }
}

class AuthUserSession {
  const AuthUserSession({
    required this.userId,
    required this.email,
    required this.accessToken,
  });

  final String userId;
  final String email;
  final String accessToken;
}

class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.fullName,
    required this.mobileNumber,
    this.email,
    this.addressLine,
    this.city,
    this.state,
    this.pincode,
    this.kycStatus = KycStatus.notStarted,
    required this.referralCode,
    this.referredBy,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String mobileNumber;
  final String? email;
  final String? addressLine;
  final String? city;
  final String? state;
  final String? pincode;
  final KycStatus kycStatus;
  final String referralCode;
  final String? referredBy;
  final DateTime createdAt;

  ProfileModel copyWith({
    String? fullName,
    String? addressLine,
    String? city,
    String? state,
    String? pincode,
    KycStatus? kycStatus,
  }) {
    return ProfileModel(
      id: id,
      fullName: fullName ?? this.fullName,
      mobileNumber: mobileNumber,
      email: email,
      addressLine: addressLine ?? this.addressLine,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      kycStatus: kycStatus ?? this.kycStatus,
      referralCode: referralCode,
      referredBy: referredBy,
      createdAt: createdAt,
    );
  }

  factory ProfileModel.fromJson(Map<String, dynamic> j) => ProfileModel(
    id: j['id'] as String,
    fullName: (j['full_name'] as String?) ?? '',
    mobileNumber: (j['mobile_number'] as String?) ?? '',
    email: j['email'] as String?,
    addressLine: j['address_line'] as String?,
    city: j['city'] as String?,
    state: j['state'] as String?,
    pincode: j['pincode'] as String?,
    kycStatus: KycStatus.fromString(j['kyc_status'] as String?),
    referralCode: (j['referral_code'] as String?) ?? '',
    referredBy: j['referred_by'] as String?,
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class WalletModel {
  const WalletModel({
    required this.id,
    required this.userId,
    required this.balance,
    required this.cashbackBalance,
    required this.rewardPoints,
  });

  final String id;
  final String userId;
  final double balance;
  final double cashbackBalance;
  final int rewardPoints;

  double get totalSpendable => balance + cashbackBalance;

  WalletModel copyWith({
    double? balance,
    double? cashbackBalance,
    int? rewardPoints,
  }) {
    return WalletModel(
      id: id,
      userId: userId,
      balance: balance ?? this.balance,
      cashbackBalance: cashbackBalance ?? this.cashbackBalance,
      rewardPoints: rewardPoints ?? this.rewardPoints,
    );
  }

  factory WalletModel.fromJson(Map<String, dynamic> j) => WalletModel(
    id: j['id'] as String,
    userId: j['user_id'] as String,
    balance: (j['balance'] as num?)?.toDouble() ?? 0,
    cashbackBalance: (j['cashback_balance'] as num?)?.toDouble() ?? 0,
    rewardPoints: (j['reward_points'] as num?)?.toInt() ?? 0,
  );
}

class WalletTxnModel {
  const WalletTxnModel({
    required this.id,
    required this.userId,
    required this.direction,
    required this.amount,
    required this.balanceAfter,
    required this.category,
    required this.description,
    this.referenceId,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String direction; // 'credit' | 'debit'
  final double amount;
  final double balanceAfter;
  final String category;
  final String description;
  final String? referenceId;
  final DateTime createdAt;

  bool get isCredit => direction == 'credit';

  factory WalletTxnModel.fromJson(Map<String, dynamic> j) => WalletTxnModel(
    id: j['id'] as String,
    userId: j['user_id'] as String,
    direction: (j['direction'] as String?) ?? 'debit',
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    balanceAfter: (j['balance_after'] as num?)?.toDouble() ?? 0,
    category: (j['category'] as String?) ?? 'general',
    description: (j['description'] as String?) ?? '',
    referenceId: j['reference_id'] as String?,
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class BillCategoryModel {
  const BillCategoryModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.icon,
    required this.accent,
    required this.consumerLabel,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String slug;
  final String name;
  final String description;
  final String icon;
  final String accent;
  final String consumerLabel;
  final int sortOrder;
  final bool isActive;

  factory BillCategoryModel.fromJson(Map<String, dynamic> j) =>
      BillCategoryModel(
        id: j['id'] as String,
        slug: (j['slug'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        icon: (j['icon'] as String?) ?? 'Zap',
        accent: (j['accent'] as String?) ?? 'primary',
        consumerLabel: (j['consumer_label'] as String?) ?? 'Consumer Number',
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        isActive: (j['is_active'] as bool?) ?? true,
      );
}

class ProviderModel {
  const ProviderModel({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.code,
    required this.logoText,
    required this.region,
    required this.isActive,
    this.categorySlug,
    this.categoryName,
    this.consumerLabel,
  });

  final String id;
  final String categoryId;
  final String name;
  final String code;
  final String logoText;
  final String region;
  final bool isActive;
  final String? categorySlug;
  final String? categoryName;
  final String? consumerLabel;

  factory ProviderModel.fromJson(Map<String, dynamic> j) {
    final cat = j['bill_categories'] as Map<String, dynamic>?;
    return ProviderModel(
      id: j['id'] as String,
      categoryId: (j['category_id'] as String?) ?? '',
      name: (j['name'] as String?) ?? '',
      code: (j['code'] as String?) ?? '',
      logoText: (j['logo_text'] as String?) ?? '',
      region: (j['region'] as String?) ?? 'India',
      isActive: (j['is_active'] as bool?) ?? true,
      categorySlug: cat?['slug'] as String?,
      categoryName: cat?['name'] as String?,
      consumerLabel: cat?['consumer_label'] as String?,
    );
  }
}

class FetchedBillModel {
  const FetchedBillModel({
    required this.billNumber,
    required this.customerName,
    required this.amount,
    required this.dueDate,
    required this.billPeriod,
    required this.providerName,
    required this.categoryName,
    required this.consumerNumber,
    this.simulated = false,
  });

  final String billNumber;
  final String customerName;
  final double amount;
  final String dueDate;
  final String billPeriod;
  final String providerName;
  final String categoryName;
  final String consumerNumber;
  final bool simulated;

  factory FetchedBillModel.fromJson(Map<String, dynamic> j) => FetchedBillModel(
    billNumber: (j['billNumber'] as String?) ?? '',
    customerName: (j['customerName'] as String?) ?? '',
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    dueDate: (j['dueDate'] as String?) ?? '',
    billPeriod: (j['billPeriod'] as String?) ?? '',
    providerName: (j['providerName'] as String?) ?? '',
    categoryName: (j['categoryName'] as String?) ?? '',
    consumerNumber: (j['consumerNumber'] as String?) ?? '',
    simulated: (j['simulated'] as bool?) ?? false,
  );
}

class SavedBillerModel {
  const SavedBillerModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.providerId,
    required this.nickname,
    required this.consumerNumber,
    required this.isFavorite,
    this.providerName,
    this.providerCode,
    this.categoryName,
    this.categorySlug,
    this.categoryIcon,
    this.consumerLabel,
  });

  final String id;
  final String userId;
  final String categoryId;
  final String providerId;
  final String nickname;
  final String consumerNumber;
  final bool isFavorite;
  final String? providerName;
  final String? providerCode;
  final String? categoryName;
  final String? categorySlug;
  final String? categoryIcon;
  final String? consumerLabel;

  SavedBillerModel copyWith({bool? isFavorite}) => SavedBillerModel(
    id: id,
    userId: userId,
    categoryId: categoryId,
    providerId: providerId,
    nickname: nickname,
    consumerNumber: consumerNumber,
    isFavorite: isFavorite ?? this.isFavorite,
    providerName: providerName,
    providerCode: providerCode,
    categoryName: categoryName,
    categorySlug: categorySlug,
    categoryIcon: categoryIcon,
    consumerLabel: consumerLabel,
  );

  factory SavedBillerModel.fromJson(Map<String, dynamic> j) {
    final p = j['providers'] as Map<String, dynamic>?;
    final c = j['bill_categories'] as Map<String, dynamic>?;
    return SavedBillerModel(
      id: j['id'] as String,
      userId: (j['user_id'] as String?) ?? '',
      categoryId: (j['category_id'] as String?) ?? '',
      providerId: (j['provider_id'] as String?) ?? '',
      nickname: (j['nickname'] as String?) ?? '',
      consumerNumber: (j['consumer_number'] as String?) ?? '',
      isFavorite: (j['is_favorite'] as bool?) ?? false,
      providerName: p?['name'] as String?,
      providerCode: p?['code'] as String?,
      categoryName: c?['name'] as String?,
      categorySlug: c?['slug'] as String?,
      categoryIcon: c?['icon'] as String?,
      consumerLabel: c?['consumer_label'] as String?,
    );
  }
}

class BillPaymentModel {
  const BillPaymentModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.providerId,
    required this.consumerNumber,
    required this.customerName,
    required this.billNumber,
    required this.amount,
    required this.cashbackAmount,
    required this.status,
    required this.paymentMethod,
    this.dueDate,
    this.paidAt,
    required this.createdAt,
    this.providerName,
    this.categoryName,
    this.categorySlug,
    this.categoryIcon,
  });

  final String id;
  final String userId;
  final String categoryId;
  final String providerId;
  final String consumerNumber;
  final String customerName;
  final String billNumber;
  final double amount;
  final double cashbackAmount;
  final PaymentStatus status;
  final String paymentMethod;
  final String? dueDate;
  final DateTime? paidAt;
  final DateTime createdAt;
  final String? providerName;
  final String? categoryName;
  final String? categorySlug;
  final String? categoryIcon;

  factory BillPaymentModel.fromJson(Map<String, dynamic> j) {
    final p = j['providers'] as Map<String, dynamic>?;
    final c = j['bill_categories'] as Map<String, dynamic>?;
    return BillPaymentModel(
      id: j['id'] as String,
      userId: (j['user_id'] as String?) ?? '',
      categoryId: (j['category_id'] as String?) ?? '',
      providerId: (j['provider_id'] as String?) ?? '',
      consumerNumber: (j['consumer_number'] as String?) ?? '',
      customerName: (j['customer_name'] as String?) ?? '',
      billNumber: (j['bill_number'] as String?) ?? '',
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      cashbackAmount: (j['cashback_amount'] as num?)?.toDouble() ?? 0,
      status: PaymentStatus.fromString(j['status'] as String?),
      paymentMethod: (j['payment_method'] as String?) ?? 'wallet',
      dueDate: j['due_date'] as String?,
      paidAt: j['paid_at'] != null
          ? DateTime.tryParse(j['paid_at'] as String)
          : null,
      createdAt:
          DateTime.tryParse((j['created_at'] as String?) ?? '') ??
          DateTime.now(),
      providerName: p?['name'] as String?,
      categoryName: c?['name'] as String?,
      categorySlug: c?['slug'] as String?,
      categoryIcon: c?['icon'] as String?,
    );
  }
}

class PaymentReceiptModel {
  const PaymentReceiptModel({
    required this.id,
    required this.paymentId,
    required this.receiptNumber,
    required this.createdAt,
  });

  final String id;
  final String paymentId;
  final String receiptNumber;
  final DateTime createdAt;

  factory PaymentReceiptModel.fromJson(Map<String, dynamic> j) =>
      PaymentReceiptModel(
        id: j['id'] as String,
        paymentId: (j['payment_id'] as String?) ?? '',
        receiptNumber: (j['receipt_number'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((j['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class OfferModel {
  const OfferModel({
    required this.id,
    required this.title,
    required this.description,
    required this.badge,
    this.categorySlug,
    this.validTill,
    required this.isActive,
    required this.sortOrder,
  });

  final String id;
  final String title;
  final String description;
  final String badge;
  final String? categorySlug;
  final String? validTill;
  final bool isActive;
  final int sortOrder;

  factory OfferModel.fromJson(Map<String, dynamic> j) => OfferModel(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    badge: (j['badge'] as String?) ?? 'Offer',
    categorySlug: j['category_slug'] as String?,
    validTill: j['valid_till'] as String?,
    isActive: (j['is_active'] as bool?) ?? true,
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
  );
}

class CouponModel {
  const CouponModel({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.cashbackType,
    required this.value,
    required this.minAmount,
    required this.maxCashback,
    required this.usageLimit,
    this.validTill,
    required this.isActive,
  });

  final String id;
  final String code;
  final String title;
  final String description;
  final String cashbackType;
  final double value;
  final double minAmount;
  final double maxCashback;
  final int usageLimit;
  final String? validTill;
  final bool isActive;

  factory CouponModel.fromJson(Map<String, dynamic> j) => CouponModel(
    id: j['id'] as String,
    code: (j['code'] as String?) ?? '',
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    cashbackType: (j['cashback_type'] as String?) ?? 'flat',
    value: (j['value'] as num?)?.toDouble() ?? 0,
    minAmount: (j['min_amount'] as num?)?.toDouble() ?? 0,
    maxCashback: (j['max_cashback'] as num?)?.toDouble() ?? 0,
    usageLimit: (j['usage_limit'] as num?)?.toInt() ?? 1,
    validTill: j['valid_till'] as String?,
    isActive: (j['is_active'] as bool?) ?? true,
  );
}

class BannerModel {
  const BannerModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.ctaLink,
    required this.placement,
    required this.accent,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String ctaLink;
  final String placement;
  final String accent;
  final int sortOrder;
  final bool isActive;

  factory BannerModel.fromJson(Map<String, dynamic> j) => BannerModel(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    subtitle: (j['subtitle'] as String?) ?? '',
    ctaLabel: (j['cta_label'] as String?) ?? 'Explore',
    ctaLink: (j['cta_link'] as String?) ?? '/offers',
    placement: (j['placement'] as String?) ?? 'home',
    accent: (j['accent'] as String?) ?? 'primary',
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
    isActive: (j['is_active'] as bool?) ?? true,
  );
}

class CompanySettingsModel {
  const CompanySettingsModel({
    required this.id,
    required this.companyName,
    required this.tagline,
    this.logoUrl,
    required this.supportEmail,
    required this.supportPhone,
    required this.whatsappNumber,
    required this.addressLine,
    required this.city,
    required this.state,
    required this.pincode,
    required this.gstin,
    required this.cin,
    required this.websiteUrl,
    required this.facebookUrl,
    required this.twitterUrl,
    required this.instagramUrl,
    required this.linkedinUrl,
    required this.youtubeUrl,
    required this.footerText,
    required this.referralRewardAmount,
    required this.minTopupAmount,
    required this.maintenanceMode,
    required this.signupsEnabled,
  });

  final String id;
  final String companyName;
  final String tagline;
  final String? logoUrl;
  final String supportEmail;
  final String supportPhone;
  final String whatsappNumber;
  final String addressLine;
  final String city;
  final String state;
  final String pincode;
  final String gstin;
  final String cin;
  final String websiteUrl;
  final String facebookUrl;
  final String twitterUrl;
  final String instagramUrl;
  final String linkedinUrl;
  final String youtubeUrl;
  final String footerText;
  final double referralRewardAmount;
  final double minTopupAmount;
  final bool maintenanceMode;
  final bool signupsEnabled;

  String get fullAddress => [
    addressLine,
    city,
    state,
    pincode,
  ].where((s) => s.trim().isNotEmpty).join(', ');

  factory CompanySettingsModel.fromJson(Map<String, dynamic> j) =>
      CompanySettingsModel(
        id: (j['id'] as String?) ?? 'singleton',
        companyName: (j['company_name'] as String?)?.trim().isNotEmpty == true
            ? (j['company_name'] as String).trim()
            : 'UBT Pay',
        tagline: (j['tagline'] as String?) ?? '',
        logoUrl: j['logo_url'] as String?,
        supportEmail: (j['support_email'] as String?)?.trim().isNotEmpty == true
            ? (j['support_email'] as String).trim()
            : 'ubtpay@gmail.com',
        supportPhone: (j['support_phone'] as String?) ?? '',
        whatsappNumber: (j['whatsapp_number'] as String?) ?? '',
        addressLine: (j['address_line'] as String?) ?? '',
        city: (j['city'] as String?) ?? '',
        state: (j['state'] as String?) ?? '',
        pincode: (j['pincode'] as String?) ?? '',
        gstin: (j['gstin'] as String?) ?? '',
        cin: (j['cin'] as String?) ?? '',
        websiteUrl: (j['website_url'] as String?) ?? '',
        facebookUrl: (j['facebook_url'] as String?) ?? '',
        twitterUrl: (j['twitter_url'] as String?) ?? '',
        instagramUrl: (j['instagram_url'] as String?) ?? '',
        linkedinUrl: (j['linkedin_url'] as String?) ?? '',
        youtubeUrl: (j['youtube_url'] as String?) ?? '',
        footerText: (j['footer_text'] as String?) ?? '',
        referralRewardAmount:
            (j['referral_reward_amount'] as num?)?.toDouble() ?? 100,
        minTopupAmount: (j['min_topup_amount'] as num?)?.toDouble() ?? 10,
        maintenanceMode: (j['maintenance_mode'] as bool?) ?? false,
        signupsEnabled: (j['signups_enabled'] as bool?) ?? true,
      );
}

class CashbackRuleModel {
  const CashbackRuleModel({
    required this.id,
    this.categoryId,
    required this.title,
    required this.cashbackType,
    required this.value,
    required this.minAmount,
    required this.maxCashback,
    required this.isActive,
  });

  final String id;
  final String? categoryId;
  final String title;
  final String cashbackType;
  final double value;
  final double minAmount;
  final double maxCashback;
  final bool isActive;

  factory CashbackRuleModel.fromJson(Map<String, dynamic> j) =>
      CashbackRuleModel(
        id: j['id'] as String,
        categoryId: j['category_id'] as String?,
        title: (j['title'] as String?) ?? '',
        cashbackType: (j['cashback_type'] as String?) ?? 'percentage',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        minAmount: (j['min_amount'] as num?)?.toDouble() ?? 0,
        maxCashback: (j['max_cashback'] as num?)?.toDouble() ?? 100,
        isActive: (j['is_active'] as bool?) ?? true,
      );
}

class CashbackTxnModel {
  const CashbackTxnModel({
    required this.id,
    required this.source,
    required this.amount,
    required this.description,
    required this.createdAt,
  });

  final String id;
  final String source;
  final double amount;
  final String description;
  final DateTime createdAt;

  factory CashbackTxnModel.fromJson(Map<String, dynamic> j) => CashbackTxnModel(
    id: j['id'] as String,
    source: (j['source'] as String?) ?? 'bill_payment',
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    description: (j['description'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class ReferralModel {
  const ReferralModel({
    required this.id,
    required this.referredName,
    required this.rewardAmount,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String referredName;
  final double rewardAmount;
  final String status;
  final DateTime createdAt;

  factory ReferralModel.fromJson(Map<String, dynamic> j) => ReferralModel(
    id: j['id'] as String,
    referredName: (j['referred_name'] as String?) ?? '',
    rewardAmount: (j['reward_amount'] as num?)?.toDouble() ?? 0,
    status: (j['status'] as String?) ?? 'pending',
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class CheckinRewardModel {
  const CheckinRewardModel({
    required this.id,
    required this.dayIndex,
    required this.points,
    required this.label,
    required this.isActive,
  });

  final String id;
  final int dayIndex;
  final int points;
  final String label;
  final bool isActive;

  factory CheckinRewardModel.fromJson(Map<String, dynamic> j) =>
      CheckinRewardModel(
        id: j['id'] as String,
        dayIndex: (j['day_index'] as num?)?.toInt() ?? 1,
        points: (j['points'] as num?)?.toInt() ?? 10,
        label: (j['label'] as String?) ?? '',
        isActive: (j['is_active'] as bool?) ?? true,
      );
}

class DailyCheckinModel {
  const DailyCheckinModel({
    required this.id,
    required this.checkinDate,
    required this.streakDay,
    required this.pointsAwarded,
  });

  final String id;
  final String checkinDate;
  final int streakDay;
  final int pointsAwarded;

  factory DailyCheckinModel.fromJson(Map<String, dynamic> j) =>
      DailyCheckinModel(
        id: j['id'] as String,
        checkinDate: (j['checkin_date'] as String?) ?? '',
        streakDay: (j['streak_day'] as num?)?.toInt() ?? 1,
        pointsAwarded: (j['points_awarded'] as num?)?.toInt() ?? 0,
      );
}

class SpinSegmentModel {
  const SpinSegmentModel({
    required this.id,
    required this.label,
    required this.points,
    required this.weight,
    required this.accent,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String label;
  final int points;
  final int weight;
  final String accent;
  final int sortOrder;
  final bool isActive;

  factory SpinSegmentModel.fromJson(Map<String, dynamic> j) => SpinSegmentModel(
    id: j['id'] as String,
    label: (j['label'] as String?) ?? '',
    points: (j['points'] as num?)?.toInt() ?? 0,
    weight: (j['weight'] as num?)?.toInt() ?? 1,
    accent: (j['accent'] as String?) ?? 'primary',
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
    isActive: (j['is_active'] as bool?) ?? true,
  );
}

class SpinResultModel {
  const SpinResultModel({
    required this.id,
    this.segmentId,
    required this.segmentLabel,
    required this.pointsAwarded,
    required this.spinDate,
    required this.createdAt,
  });

  final String id;
  final String? segmentId;
  final String segmentLabel;
  final int pointsAwarded;
  final String spinDate;
  final DateTime createdAt;

  factory SpinResultModel.fromJson(Map<String, dynamic> j) => SpinResultModel(
    id: j['id'] as String,
    segmentId: j['segment_id'] as String?,
    segmentLabel: (j['segment_label'] as String?) ?? '',
    pointsAwarded: (j['points_awarded'] as num?)?.toInt() ?? 0,
    spinDate: (j['spin_date'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class RewardSettingsModel {
  const RewardSettingsModel({
    required this.pointsPerRupee,
    required this.minRedeemPoints,
  });

  final int pointsPerRupee;
  final int minRedeemPoints;
}

class AdCampaignModel {
  const AdCampaignModel({
    required this.id,
    required this.name,
    required this.placement,
    required this.adType,
    this.adUrl,
    this.clickUrl,
    this.adClient,
    this.adSlot,
    required this.watchSeconds,
    this.pointsOverride,
    required this.weight,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String name;
  final String placement;
  final String adType;
  final String? adUrl;
  final String? clickUrl;
  final String? adClient;
  final String? adSlot;
  final int watchSeconds;
  final int? pointsOverride;
  final int weight;
  final int sortOrder;
  final bool isActive;

  bool get isConfigured {
    if (adType == 'adsense') {
      return (adClient?.trim().isNotEmpty ?? false) &&
          (adSlot?.trim().isNotEmpty ?? false);
    }
    return adUrl?.trim().isNotEmpty ?? false;
  }

  factory AdCampaignModel.fromJson(Map<String, dynamic> j) => AdCampaignModel(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    placement: (j['placement'] as String?) ?? 'checkin',
    adType: (j['ad_type'] as String?) ?? 'adsense',
    adUrl: j['ad_url'] as String?,
    clickUrl: j['click_url'] as String?,
    adClient: j['ad_client'] as String?,
    adSlot: j['ad_slot'] as String?,
    watchSeconds: (j['watch_seconds'] as num?)?.toInt() ?? 20,
    pointsOverride: (j['points_override'] as num?)?.toInt(),
    weight: (j['weight'] as num?)?.toInt() ?? 1,
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 1,
    isActive: (j['is_active'] as bool?) ?? true,
  );
}

class BillReminderModel {
  const BillReminderModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.providerId,
    required this.nickname,
    required this.consumerNumber,
    required this.amount,
    required this.dueDay,
    required this.remindDaysBefore,
    required this.isAutopay,
    required this.isActive,
    this.providerName,
    this.categoryIcon,
  });

  final String id;
  final String userId;
  final String categoryId;
  final String providerId;
  final String nickname;
  final String consumerNumber;
  final double amount;
  final int dueDay;
  final int remindDaysBefore;
  final bool isAutopay;
  final bool isActive;
  final String? providerName;
  final String? categoryIcon;

  BillReminderModel copyWith({bool? isAutopay, bool? isActive}) =>
      BillReminderModel(
        id: id,
        userId: userId,
        categoryId: categoryId,
        providerId: providerId,
        nickname: nickname,
        consumerNumber: consumerNumber,
        amount: amount,
        dueDay: dueDay,
        remindDaysBefore: remindDaysBefore,
        isAutopay: isAutopay ?? this.isAutopay,
        isActive: isActive ?? this.isActive,
        providerName: providerName,
        categoryIcon: categoryIcon,
      );

  factory BillReminderModel.fromJson(Map<String, dynamic> j) {
    final p = j['providers'] as Map<String, dynamic>?;
    final c = j['bill_categories'] as Map<String, dynamic>?;
    return BillReminderModel(
      id: j['id'] as String,
      userId: (j['user_id'] as String?) ?? '',
      categoryId: (j['category_id'] as String?) ?? '',
      providerId: (j['provider_id'] as String?) ?? '',
      nickname: (j['nickname'] as String?) ?? '',
      consumerNumber: (j['consumer_number'] as String?) ?? '',
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      dueDay: (j['due_day'] as num?)?.toInt() ?? 5,
      remindDaysBefore: (j['remind_days_before'] as num?)?.toInt() ?? 3,
      isAutopay: (j['is_autopay'] as bool?) ?? false,
      isActive: (j['is_active'] as bool?) ?? true,
      providerName: p?['name'] as String?,
      categoryIcon: c?['icon'] as String?,
    );
  }
}

class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.link,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final String? link;
  final DateTime createdAt;

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
    id: id,
    title: title,
    body: body,
    type: type,
    isRead: isRead ?? this.isRead,
    link: link,
    createdAt: createdAt,
  );

  factory NotificationModel.fromJson(Map<String, dynamic> j) =>
      NotificationModel(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        body: (j['body'] as String?) ?? '',
        type: (j['type'] as String?) ?? 'info',
        isRead: (j['is_read'] as bool?) ?? false,
        link: j['link'] as String?,
        createdAt:
            DateTime.tryParse((j['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class UserSettingsModel {
  const UserSettingsModel({
    required this.userId,
    required this.inappEnabled,
    required this.emailEnabled,
    required this.pushEnabled,
    required this.marketingEnabled,
    required this.profileVisible,
  });

  final String userId;
  final bool inappEnabled;
  final bool emailEnabled;
  final bool pushEnabled;
  final bool marketingEnabled;
  final bool profileVisible;

  UserSettingsModel copyWith({
    bool? inappEnabled,
    bool? emailEnabled,
    bool? pushEnabled,
    bool? marketingEnabled,
    bool? profileVisible,
  }) => UserSettingsModel(
    userId: userId,
    inappEnabled: inappEnabled ?? this.inappEnabled,
    emailEnabled: emailEnabled ?? this.emailEnabled,
    pushEnabled: pushEnabled ?? this.pushEnabled,
    marketingEnabled: marketingEnabled ?? this.marketingEnabled,
    profileVisible: profileVisible ?? this.profileVisible,
  );

  factory UserSettingsModel.fromJson(Map<String, dynamic> j) =>
      UserSettingsModel(
        userId: (j['user_id'] as String?) ?? '',
        inappEnabled: (j['inapp_enabled'] as bool?) ?? true,
        emailEnabled: (j['email_enabled'] as bool?) ?? true,
        pushEnabled: (j['push_enabled'] as bool?) ?? true,
        marketingEnabled: (j['marketing_enabled'] as bool?) ?? false,
        profileVisible: (j['profile_visible'] as bool?) ?? true,
      );
}

class ActivityLogModel {
  const ActivityLogModel({
    required this.id,
    required this.action,
    required this.detail,
    this.device = '',
    this.ipAddress,
    required this.createdAt,
  });

  final String id;
  final String action;
  final String detail;
  final String device;
  final String? ipAddress;
  final DateTime createdAt;

  factory ActivityLogModel.fromJson(Map<String, dynamic> j) => ActivityLogModel(
    id: j['id'] as String,
    action: (j['action'] as String?) ?? '',
    detail: (j['detail'] as String?) ?? '',
    device: (j['device'] as String?) ?? '',
    ipAddress: j['ip_address'] as String?,
    createdAt:
        DateTime.tryParse((j['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

class KycDocumentModel {
  const KycDocumentModel({
    required this.id,
    required this.userId,
    required this.docType,
    required this.documentNumber,
    required this.frontPath,
    this.backPath,
    required this.status,
    this.reviewerNote,
    required this.submittedAt,
  });

  final String id;
  final String userId;
  final KycDocType docType;
  final String documentNumber;
  final String frontPath;
  final String? backPath;
  final KycStatus status;
  final String? reviewerNote;
  final DateTime submittedAt;

  factory KycDocumentModel.fromJson(Map<String, dynamic> j) => KycDocumentModel(
    id: j['id'] as String,
    userId: (j['user_id'] as String?) ?? '',
    docType: KycDocType.fromString(j['doc_type'] as String?),
    documentNumber: (j['document_number'] as String?) ?? '',
    frontPath: (j['front_path'] as String?) ?? '',
    backPath: j['back_path'] as String?,
    status: KycStatus.fromString(j['status'] as String?),
    reviewerNote: j['reviewer_note'] as String?,
    submittedAt:
        DateTime.tryParse((j['submitted_at'] as String?) ?? '') ??
        DateTime.now(),
  );
}

class SupportTicketModel {
  const SupportTicketModel({
    required this.id,
    required this.userId,
    required this.ticketNumber,
    required this.subject,
    required this.category,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String ticketNumber;
  final String subject;
  final String category;
  final TicketStatus status;
  final DateTime createdAt;

  factory SupportTicketModel.fromJson(Map<String, dynamic> j) =>
      SupportTicketModel(
        id: j['id'] as String,
        userId: (j['user_id'] as String?) ?? '',
        ticketNumber: (j['ticket_number'] as String?) ?? '',
        subject: (j['subject'] as String?) ?? '',
        category: (j['category'] as String?) ?? 'general',
        status: TicketStatus.fromString(j['status'] as String?),
        createdAt:
            DateTime.tryParse((j['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class SupportMessageModel {
  const SupportMessageModel({
    required this.id,
    required this.ticketId,
    required this.sender,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String ticketId;
  final String sender; // 'user' | 'support'
  final String message;
  final DateTime createdAt;

  factory SupportMessageModel.fromJson(Map<String, dynamic> j) =>
      SupportMessageModel(
        id: j['id'] as String,
        ticketId: (j['ticket_id'] as String?) ?? '',
        sender: (j['sender'] as String?) ?? 'user',
        message: (j['message'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((j['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class PaymentOrderModel {
  const PaymentOrderModel({
    required this.id,
    required this.userId,
    required this.razorpayOrderId,
    this.razorpayPaymentId,
    required this.amount,
    required this.purpose,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String razorpayOrderId;
  final String? razorpayPaymentId;
  final double amount;
  final String purpose;
  final String status;
  final DateTime createdAt;

  factory PaymentOrderModel.fromJson(Map<String, dynamic> j) =>
      PaymentOrderModel(
        id: j['id'] as String,
        userId: (j['user_id'] as String?) ?? '',
        razorpayOrderId: (j['razorpay_order_id'] as String?) ?? '',
        razorpayPaymentId: j['razorpay_payment_id'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        purpose: (j['purpose'] as String?) ?? '',
        status: (j['status'] as String?) ?? 'created',
        createdAt:
            DateTime.tryParse((j['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class SeoPageModel {
  const SeoPageModel({
    required this.id,
    required this.path,
    required this.label,
    required this.title,
    required this.description,
    required this.keywords,
    required this.canonicalUrl,
    required this.ogTitle,
    required this.ogDescription,
    required this.ogImageUrl,
    required this.ogType,
    required this.twitterCard,
    required this.robots,
    required this.priority,
    required this.inSitemap,
    required this.isActive,
  });

  final String id;
  final String path;
  final String label;
  final String title;
  final String description;
  final String keywords;
  final String canonicalUrl;
  final String ogTitle;
  final String ogDescription;
  final String ogImageUrl;
  final String ogType;
  final String twitterCard;
  final String robots;
  final double priority;
  final bool inSitemap;
  final bool isActive;

  factory SeoPageModel.fromJson(Map<String, dynamic> j) => SeoPageModel(
    id: j['id'] as String,
    path: (j['path'] as String?) ?? '/',
    label: (j['label'] as String?) ?? '',
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    keywords: (j['keywords'] as String?) ?? '',
    canonicalUrl: (j['canonical_url'] as String?) ?? '',
    ogTitle: (j['og_title'] as String?) ?? '',
    ogDescription: (j['og_description'] as String?) ?? '',
    ogImageUrl: (j['og_image_url'] as String?) ?? '',
    ogType: (j['og_type'] as String?) ?? 'website',
    twitterCard: (j['twitter_card'] as String?) ?? 'summary_large_image',
    robots: (j['robots'] as String?) ?? 'index, follow',
    priority: (j['priority'] as num?)?.toDouble() ?? 0.8,
    inSitemap: (j['in_sitemap'] as bool?) ?? true,
    isActive: (j['is_active'] as bool?) ?? true,
  );
}
