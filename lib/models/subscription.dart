/// User subscription model
class UserSubscription {
  final String userId;
  final SubscriptionTier tier;
  final DateTime? expiresAt;
  final bool isTrialActive;
  final DateTime? trialEndsAt;
  final String? storeProductId;
  final DateTime? subscribedAt;

  UserSubscription({
    required this.userId,
    this.tier = SubscriptionTier.free,
    this.expiresAt,
    this.isTrialActive = false,
    this.trialEndsAt,
    this.storeProductId,
    this.subscribedAt,
  });

  /// Trial duration in days
  static const int trialDays = 7;

  /// Check if subscription is active
  bool get isActive {
    if (tier == SubscriptionTier.free) return true;
    if (expiresAt == null) return false;
    return DateTime.now().isBefore(expiresAt!);
  }

  /// Check if user has premium features
  bool get isPremium => tier == SubscriptionTier.premium && isActive;

  /// Check if user has enterprise features
  bool get isEnterprise => tier == SubscriptionTier.enterprise && isActive;

  /// Days remaining in subscription
  int get daysRemaining {
    if (expiresAt == null) return 0;
    final remaining = expiresAt!.difference(DateTime.now()).inDays;
    return remaining > 0 ? remaining : 0;
  }

  /// Days remaining in trial
  int get trialDaysRemaining {
    if (!isTrialActive || trialEndsAt == null) return 0;
    final remaining = trialEndsAt!.difference(DateTime.now()).inDays;
    return remaining > 0 ? remaining : 0;
  }

  UserSubscription copyWith({
    String? userId,
    SubscriptionTier? tier,
    DateTime? expiresAt,
    bool? isTrialActive,
    DateTime? trialEndsAt,
    String? storeProductId,
    DateTime? subscribedAt,
  }) {
    return UserSubscription(
      userId: userId ?? this.userId,
      tier: tier ?? this.tier,
      expiresAt: expiresAt ?? this.expiresAt,
      isTrialActive: isTrialActive ?? this.isTrialActive,
      trialEndsAt: trialEndsAt ?? this.trialEndsAt,
      storeProductId: storeProductId ?? this.storeProductId,
      subscribedAt: subscribedAt ?? this.subscribedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'tier': tier.name,
      'expiresAt': expiresAt?.toIso8601String(),
      'isTrialActive': isTrialActive,
      'trialEndsAt': trialEndsAt?.toIso8601String(),
      'storeProductId': storeProductId,
      'subscribedAt': subscribedAt?.toIso8601String(),
    };
  }

  factory UserSubscription.fromJson(Map<String, dynamic> json) {
    return UserSubscription(
      userId: json['userId'] ?? '',
      tier: SubscriptionTier.values.firstWhere(
        (t) => t.name == json['tier'],
        orElse: () => SubscriptionTier.free,
      ),
      expiresAt: json['expiresAt'] != null 
          ? DateTime.parse(json['expiresAt']) 
          : null,
      isTrialActive: json['isTrialActive'] ?? false,
      trialEndsAt: json['trialEndsAt'] != null 
          ? DateTime.parse(json['trialEndsAt']) 
          : null,
      storeProductId: json['storeProductId'],
      subscribedAt: json['subscribedAt'] != null 
          ? DateTime.parse(json['subscribedAt']) 
          : null,
    );
  }

  /// Create a free tier subscription
  factory UserSubscription.free(String userId) {
    return UserSubscription(userId: userId, tier: SubscriptionTier.free);
  }

  /// Create a trial subscription
  factory UserSubscription.trial(String userId) {
    final now = DateTime.now();
    return UserSubscription(
      userId: userId,
      tier: SubscriptionTier.premium,
      isTrialActive: true,
      trialEndsAt: now.add(const Duration(days: trialDays)),
      expiresAt: now.add(const Duration(days: trialDays)),
      subscribedAt: now,
    );
  }
}

/// Subscription tiers
enum SubscriptionTier {
  free,
  premium,
  enterprise,
}

extension SubscriptionTierExtension on SubscriptionTier {
  String get displayName {
    switch (this) {
      case SubscriptionTier.free:
        return 'Free';
      case SubscriptionTier.premium:
        return 'Premium';
      case SubscriptionTier.enterprise:
        return 'Enterprise';
    }
  }

  /// Features available at this tier
  List<String> get features {
    switch (this) {
      case SubscriptionTier.free:
        return [
          'Send up to 10 taps per day',
          '24-hour tap expiration',
          'Create 2 channels',
          'Subscribe to 10 channels',
          'Voice ads between taps',
        ];
      case SubscriptionTier.premium:
        return [
          'Unlimited taps',
          '7-day tap expiration',
          'Unlimited channels',
          'No voice ads',
          'Priority voice synthesis',
          'Advanced analytics',
        ];
      case SubscriptionTier.enterprise:
        return [
          'All Premium features',
          'API access',
          'Batch sending (1000 recipients)',
          'Webhook integrations',
          'Custom voice identities',
          'Dedicated support',
        ];
    }
  }
}

/// Subscription plans with pricing
enum SubscriptionPlan {
  premiumMonthly,
  premiumAnnual,
  enterpriseCustom,
}

extension SubscriptionPlanExtension on SubscriptionPlan {
  String get displayName {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
        return 'Premium Monthly';
      case SubscriptionPlan.premiumAnnual:
        return 'Premium Annual';
      case SubscriptionPlan.enterpriseCustom:
        return 'Enterprise';
    }
  }

  /// Price in USD
  double get price {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
        return 4.99;
      case SubscriptionPlan.premiumAnnual:
        return 39.99;
      case SubscriptionPlan.enterpriseCustom:
        return 0; // Custom pricing
    }
  }

  /// Price display string
  String get priceDisplay {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
        return '\$4.99/month';
      case SubscriptionPlan.premiumAnnual:
        return '\$39.99/year';
      case SubscriptionPlan.enterpriseCustom:
        return 'Contact Sales';
    }
  }

  /// Savings percentage for annual plan
  String? get savings {
    switch (this) {
      case SubscriptionPlan.premiumAnnual:
        return 'Save 33%';
      default:
        return null;
    }
  }

  /// Duration in days
  int get durationDays {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
        return 30;
      case SubscriptionPlan.premiumAnnual:
        return 365;
      case SubscriptionPlan.enterpriseCustom:
        return 365;
    }
  }

  /// App Store/Play Store product ID
  String get storeProductId {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
        return 'voicetap_premium_monthly';
      case SubscriptionPlan.premiumAnnual:
        return 'voicetap_premium_annual';
      case SubscriptionPlan.enterpriseCustom:
        return 'voicetap_enterprise';
    }
  }

  /// Corresponding subscription tier
  SubscriptionTier get tier {
    switch (this) {
      case SubscriptionPlan.premiumMonthly:
      case SubscriptionPlan.premiumAnnual:
        return SubscriptionTier.premium;
      case SubscriptionPlan.enterpriseCustom:
        return SubscriptionTier.enterprise;
    }
  }
}
