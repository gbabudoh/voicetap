/// Voice advertisement model
class VoiceAd {
  final String id;
  final String campaignId;
  final String advertiserName;
  final String audioUrl;
  final Duration duration;
  final AdTargeting targeting;
  final bool isCharity;
  final String? charityName;
  final DateTime expiresAt;

  VoiceAd({
    required this.id,
    required this.campaignId,
    required this.advertiserName,
    required this.audioUrl,
    required this.duration,
    required this.targeting,
    this.isCharity = false,
    this.charityName,
    required this.expiresAt,
  });

  /// Minimum ad duration in seconds
  static const int minDurationSeconds = 5;
  
  /// Maximum ad duration in seconds
  static const int maxDurationSeconds = 30;
  
  /// Skip button appears after this many seconds
  static const int skipAfterSeconds = 5;

  /// Check if ad is expired
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Check if ad can be skipped at given position
  bool canSkipAt(Duration position) => position.inSeconds >= skipAfterSeconds;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'campaignId': campaignId,
      'advertiserName': advertiserName,
      'audioUrl': audioUrl,
      'duration': duration.inMilliseconds,
      'targeting': targeting.toJson(),
      'isCharity': isCharity,
      'charityName': charityName,
      'expiresAt': expiresAt.toIso8601String(),
    };
  }

  factory VoiceAd.fromJson(Map<String, dynamic> json) {
    return VoiceAd(
      id: json['id'] ?? '',
      campaignId: json['campaignId'] ?? '',
      advertiserName: json['advertiserName'] ?? 'Unknown',
      audioUrl: json['audioUrl'] ?? '',
      duration: Duration(milliseconds: json['duration'] ?? 0),
      targeting: AdTargeting.fromJson(json['targeting'] ?? {}),
      isCharity: json['isCharity'] ?? false,
      charityName: json['charityName'],
      expiresAt: DateTime.parse(json['expiresAt']),
    );
  }
}

/// Ad targeting criteria
class AdTargeting {
  final List<String>? languages;
  final List<String>? locations;
  final AgeRange? ageRange;
  final List<String>? channelInterests;

  AdTargeting({
    this.languages,
    this.locations,
    this.ageRange,
    this.channelInterests,
  });

  /// Check if targeting matches user profile
  bool matchesProfile({
    String? userLanguage,
    String? userLocation,
    int? userAge,
    List<String>? userChannelInterests,
  }) {
    // Language check
    if (languages != null && languages!.isNotEmpty) {
      if (userLanguage == null || !languages!.contains(userLanguage)) {
        return false;
      }
    }

    // Location check
    if (locations != null && locations!.isNotEmpty) {
      if (userLocation == null || !locations!.contains(userLocation)) {
        return false;
      }
    }

    // Age check
    if (ageRange != null && userAge != null) {
      if (userAge < ageRange!.min || userAge > ageRange!.max) {
        return false;
      }
    }

    // Channel interests check
    if (channelInterests != null && channelInterests!.isNotEmpty) {
      if (userChannelInterests == null || userChannelInterests.isEmpty) {
        return false;
      }
      final hasMatch = channelInterests!.any(
        (interest) => userChannelInterests.contains(interest),
      );
      if (!hasMatch) return false;
    }

    return true;
  }

  Map<String, dynamic> toJson() {
    return {
      'languages': languages,
      'locations': locations,
      'ageRange': ageRange?.toJson(),
      'channelInterests': channelInterests,
    };
  }

  factory AdTargeting.fromJson(Map<String, dynamic> json) {
    return AdTargeting(
      languages: (json['languages'] as List<dynamic>?)?.cast<String>(),
      locations: (json['locations'] as List<dynamic>?)?.cast<String>(),
      ageRange: json['ageRange'] != null 
          ? AgeRange.fromJson(json['ageRange']) 
          : null,
      channelInterests: (json['channelInterests'] as List<dynamic>?)?.cast<String>(),
    );
  }
}

/// Age range for ad targeting
class AgeRange {
  final int min;
  final int max;

  AgeRange({required this.min, required this.max});

  Map<String, dynamic> toJson() => {'min': min, 'max': max};

  factory AgeRange.fromJson(Map<String, dynamic> json) {
    return AgeRange(
      min: json['min'] ?? 0,
      max: json['max'] ?? 100,
    );
  }
}

/// Ad campaign model
class AdCampaign {
  final String id;
  final String advertiserId;
  final String name;
  final double budget;
  final double spent;
  final DateTime startDate;
  final DateTime endDate;
  final CampaignStatus status;
  final List<VoiceAd> ads;
  final CampaignMetrics metrics;
  final bool isNonProfit;

  AdCampaign({
    required this.id,
    required this.advertiserId,
    required this.name,
    required this.budget,
    this.spent = 0,
    required this.startDate,
    required this.endDate,
    this.status = CampaignStatus.draft,
    this.ads = const [],
    required this.metrics,
    this.isNonProfit = false,
  });

  /// Minimum campaign budget in USD
  static const double minBudget = 100.0;

  /// Non-profit discount percentage
  static const double nonProfitDiscount = 0.5;

  /// Check if campaign is active
  bool get isActive {
    final now = DateTime.now();
    return status == CampaignStatus.active &&
           now.isAfter(startDate) &&
           now.isBefore(endDate);
  }

  /// Remaining budget
  double get remainingBudget => budget - spent;

  /// Effective CPM (with non-profit discount if applicable)
  double get effectiveCpm {
    final baseCpm = metrics.cpm;
    return isNonProfit ? baseCpm * (1 - nonProfitDiscount) : baseCpm;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'advertiserId': advertiserId,
      'name': name,
      'budget': budget,
      'spent': spent,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'status': status.name,
      'ads': ads.map((a) => a.toJson()).toList(),
      'metrics': metrics.toJson(),
      'isNonProfit': isNonProfit,
    };
  }

  factory AdCampaign.fromJson(Map<String, dynamic> json) {
    return AdCampaign(
      id: json['id'] ?? '',
      advertiserId: json['advertiserId'] ?? '',
      name: json['name'] ?? '',
      budget: (json['budget'] ?? 0).toDouble(),
      spent: (json['spent'] ?? 0).toDouble(),
      startDate: DateTime.parse(json['startDate']),
      endDate: DateTime.parse(json['endDate']),
      status: CampaignStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => CampaignStatus.draft,
      ),
      ads: (json['ads'] as List<dynamic>?)
          ?.map((a) => VoiceAd.fromJson(a))
          .toList() ?? [],
      metrics: CampaignMetrics.fromJson(json['metrics'] ?? {}),
      isNonProfit: json['isNonProfit'] ?? false,
    );
  }
}

/// Campaign performance metrics
class CampaignMetrics {
  final int impressions;
  final int completions;
  final double completionRate;
  final double cpm;

  CampaignMetrics({
    this.impressions = 0,
    this.completions = 0,
    this.completionRate = 0,
    this.cpm = 5.0, // Default CPM
  });

  Map<String, dynamic> toJson() {
    return {
      'impressions': impressions,
      'completions': completions,
      'completionRate': completionRate,
      'cpm': cpm,
    };
  }

  factory CampaignMetrics.fromJson(Map<String, dynamic> json) {
    return CampaignMetrics(
      impressions: json['impressions'] ?? 0,
      completions: json['completions'] ?? 0,
      completionRate: (json['completionRate'] ?? 0).toDouble(),
      cpm: (json['cpm'] ?? 5.0).toDouble(),
    );
  }
}

/// Campaign status
enum CampaignStatus {
  draft,
  active,
  paused,
  completed,
  rejected,
}

extension CampaignStatusExtension on CampaignStatus {
  String get displayName {
    switch (this) {
      case CampaignStatus.draft:
        return 'Draft';
      case CampaignStatus.active:
        return 'Active';
      case CampaignStatus.paused:
        return 'Paused';
      case CampaignStatus.completed:
        return 'Completed';
      case CampaignStatus.rejected:
        return 'Rejected';
    }
  }
}
