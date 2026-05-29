/// Error codes for all services
enum ErrorCode {
  // General errors
  unknown,
  networkError,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  serverError,
  
  // Audio errors
  audioFileNotFound,
  audioFormatInvalid,
  audioTooShort,
  audioTooLong,
  audioCorrupted,
  
  // AI service errors
  modelNotLoaded,
  modelLoadFailed,
  processingFailed,
  insufficientSamples,
  
  // Channel errors
  channelNotFound,
  channelLimitReached,
  subscriptionLimitReached,
  invalidInviteCode,
  
  // Scheduling errors
  scheduledTimeTooSoon,
  scheduledTapNotFound,
  scheduledTapExpired,
  
  // Listen party errors
  partyNotFound,
  partyFull,
  notPartyHost,
  alreadyInParty,
  
  // Ad errors
  noAdsAvailable,
  adCacheFull,
  campaignInvalid,
  budgetInsufficient,
  
  // Subscription errors
  purchaseFailed,
  purchaseCancelled,
  subscriptionExpired,
  restoreFailed,
  
  // Biometric errors
  enrollmentIncomplete,
  voiceprintNotFound,
  authenticationFailed,
  
  // Offline errors
  offlineQueueFull,
  syncFailed,
  cacheExpired;

  String get message {
    switch (this) {
      case ErrorCode.unknown:
        return 'An unknown error occurred';
      case ErrorCode.networkError:
        return 'Network connection error';
      case ErrorCode.timeout:
        return 'Request timed out';
      case ErrorCode.unauthorized:
        return 'Authentication required';
      case ErrorCode.forbidden:
        return 'Access denied';
      case ErrorCode.notFound:
        return 'Resource not found';
      case ErrorCode.serverError:
        return 'Server error occurred';
      case ErrorCode.audioFileNotFound:
        return 'Audio file not found';
      case ErrorCode.audioFormatInvalid:
        return 'Invalid audio format';
      case ErrorCode.audioTooShort:
        return 'Audio is too short';
      case ErrorCode.audioTooLong:
        return 'Audio exceeds maximum duration';
      case ErrorCode.audioCorrupted:
        return 'Audio file is corrupted';
      case ErrorCode.modelNotLoaded:
        return 'AI model not loaded';
      case ErrorCode.modelLoadFailed:
        return 'Failed to load AI model';
      case ErrorCode.processingFailed:
        return 'Processing failed';
      case ErrorCode.insufficientSamples:
        return 'Insufficient audio samples';
      case ErrorCode.channelNotFound:
        return 'Channel not found';
      case ErrorCode.channelLimitReached:
        return 'Channel limit reached';
      case ErrorCode.subscriptionLimitReached:
        return 'Subscription limit reached';
      case ErrorCode.invalidInviteCode:
        return 'Invalid invite code';
      case ErrorCode.scheduledTimeTooSoon:
        return 'Scheduled time must be at least 5 minutes in the future';
      case ErrorCode.scheduledTapNotFound:
        return 'Scheduled tap not found';
      case ErrorCode.scheduledTapExpired:
        return 'Scheduled tap has expired';
      case ErrorCode.partyNotFound:
        return 'Listen party not found';
      case ErrorCode.partyFull:
        return 'Listen party is full';
      case ErrorCode.notPartyHost:
        return 'Only the host can perform this action';
      case ErrorCode.alreadyInParty:
        return 'Already in a listen party';
      case ErrorCode.noAdsAvailable:
        return 'No ads available';
      case ErrorCode.adCacheFull:
        return 'Ad cache is full';
      case ErrorCode.campaignInvalid:
        return 'Campaign configuration is invalid';
      case ErrorCode.budgetInsufficient:
        return 'Insufficient campaign budget';
      case ErrorCode.purchaseFailed:
        return 'Purchase failed';
      case ErrorCode.purchaseCancelled:
        return 'Purchase was cancelled';
      case ErrorCode.subscriptionExpired:
        return 'Subscription has expired';
      case ErrorCode.restoreFailed:
        return 'Failed to restore purchases';
      case ErrorCode.enrollmentIncomplete:
        return 'Voice enrollment is incomplete';
      case ErrorCode.voiceprintNotFound:
        return 'Voiceprint not found';
      case ErrorCode.authenticationFailed:
        return 'Voice authentication failed';
      case ErrorCode.offlineQueueFull:
        return 'Offline queue is full';
      case ErrorCode.syncFailed:
        return 'Sync failed';
      case ErrorCode.cacheExpired:
        return 'Cached data has expired';
    }
  }
}


/// Standardized error class for all services
class ServiceError implements Exception {
  final ErrorCode code;
  final String? details;
  final dynamic originalError;
  final StackTrace? stackTrace;

  const ServiceError({
    required this.code,
    this.details,
    this.originalError,
    this.stackTrace,
  });

  String get message => details ?? code.message;

  bool get isNetworkError => code == ErrorCode.networkError || code == ErrorCode.timeout;
  bool get isAuthError => code == ErrorCode.unauthorized || code == ErrorCode.forbidden;
  bool get isNotFoundError => code == ErrorCode.notFound;

  @override
  String toString() => 'ServiceError(${code.name}): $message';

  Map<String, dynamic> toJson() {
    return {
      'code': code.name,
      'message': message,
      'details': details,
    };
  }

  factory ServiceError.fromCode(ErrorCode code, [String? details]) {
    return ServiceError(code: code, details: details);
  }

  factory ServiceError.network([String? details]) {
    return ServiceError(code: ErrorCode.networkError, details: details);
  }

  factory ServiceError.unknown([dynamic error, StackTrace? stackTrace]) {
    return ServiceError(
      code: ErrorCode.unknown,
      originalError: error,
      stackTrace: stackTrace,
    );
  }
}
