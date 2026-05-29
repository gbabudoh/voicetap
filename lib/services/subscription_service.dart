import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:voicetap/models/subscription.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/local_database.dart';

/// Interface for subscription management
abstract class ISubscriptionService extends ChangeNotifier {
  SubscriptionTier get currentTier;
  bool get isPremium;
  bool get isEnterprise;
  Future<void> purchaseSubscription(SubscriptionPlan plan);
  Future<void> restorePurchases();
  Future<void> cancelSubscription();
  Stream<SubscriptionTier> watchSubscriptionStatus();
}

/// Service for managing premium subscriptions
class SubscriptionService extends ChangeNotifier implements ISubscriptionService {
  static const String _premiumMonthlyId = 'voicetap_premium_monthly';
  static const String _premiumAnnualId = 'voicetap_premium_annual';
  static const Duration _trialDuration = Duration(days: 7);
  
  final LocalDatabase _localDb;
  final InAppPurchase _iap = InAppPurchase.instance;
  
  UserSubscription? _subscription;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  final _statusController = StreamController<SubscriptionTier>.broadcast();

  SubscriptionService({
    required LocalDatabase localDb,
    required String userId,
  }) : _localDb = localDb {
    _subscription = UserSubscription(
      userId: userId,
      tier: SubscriptionTier.free,
    );
    _initializePurchases();
  }

  Future<void> _initializePurchases() async {
    final available = await _iap.isAvailable();
    if (!available) return;

    // Listen for purchase updates
    _purchaseSubscription = _iap.purchaseStream.listen(
      _handlePurchaseUpdate,
      onError: (error) {
        // Handle purchase stream errors
      },
    );

    // Load cached subscription status
    await _loadCachedSubscription();
  }

  Future<void> _loadCachedSubscription() async {
    final tierStr = await _localDb.getPreference('subscription_tier');
    final expiresStr = await _localDb.getPreference('subscription_expires');
    final trialEndsStr = await _localDb.getPreference('trial_ends');

    if (tierStr != null) {
      final tier = SubscriptionTier.values.firstWhere(
        (t) => t.name == tierStr,
        orElse: () => SubscriptionTier.free,
      );
      
      DateTime? expiresAt;
      if (expiresStr != null) {
        expiresAt = DateTime.tryParse(expiresStr);
        // Check if expired
        if (expiresAt != null && expiresAt.isBefore(DateTime.now())) {
          _subscription = _subscription?.copyWith(
            tier: SubscriptionTier.free,
            expiresAt: null,
          );
          await _saveSubscription();
          notifyListeners();
          return;
        }
      }

      DateTime? trialEndsAt;
      if (trialEndsStr != null) {
        trialEndsAt = DateTime.tryParse(trialEndsStr);
      }

      _subscription = _subscription?.copyWith(
        tier: tier,
        expiresAt: expiresAt,
        trialEndsAt: trialEndsAt,
        isTrialActive: trialEndsAt != null && trialEndsAt.isAfter(DateTime.now()),
      );
      notifyListeners();
    }
  }

  Future<void> _saveSubscription() async {
    if (_subscription == null) return;
    
    await _localDb.setPreference('subscription_tier', _subscription!.tier.name);
    if (_subscription!.expiresAt != null) {
      await _localDb.setPreference('subscription_expires', _subscription!.expiresAt!.toIso8601String());
    }
    if (_subscription!.trialEndsAt != null) {
      await _localDb.setPreference('trial_ends', _subscription!.trialEndsAt!.toIso8601String());
    }
  }


  @override
  SubscriptionTier get currentTier => _subscription?.tier ?? SubscriptionTier.free;

  @override
  bool get isPremium => currentTier == SubscriptionTier.premium || currentTier == SubscriptionTier.enterprise;

  @override
  bool get isEnterprise => currentTier == SubscriptionTier.enterprise;

  bool get isTrialActive => _subscription?.isTrialActive ?? false;

  DateTime? get trialEndsAt => _subscription?.trialEndsAt;

  DateTime? get expiresAt => _subscription?.expiresAt;

  @override
  Future<void> purchaseSubscription(SubscriptionPlan plan) async {
    final available = await _iap.isAvailable();
    if (!available) {
      throw ServiceError.fromCode(ErrorCode.purchaseFailed, 'In-app purchases not available');
    }

    final productId = plan == SubscriptionPlan.premiumMonthly 
        ? _premiumMonthlyId 
        : _premiumAnnualId;

    // Query product details
    final response = await _iap.queryProductDetails({productId});
    if (response.notFoundIDs.isNotEmpty) {
      throw ServiceError.fromCode(ErrorCode.purchaseFailed, 'Product not found');
    }

    final product = response.productDetails.first;
    final purchaseParam = PurchaseParam(productDetails: product);

    // Initiate purchase
    final success = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    if (!success) {
      throw ServiceError.fromCode(ErrorCode.purchaseFailed);
    }
  }

  @override
  Future<void> restorePurchases() async {
    final available = await _iap.isAvailable();
    if (!available) {
      throw ServiceError.fromCode(ErrorCode.restoreFailed, 'In-app purchases not available');
    }

    await _iap.restorePurchases();
  }

  @override
  Future<void> cancelSubscription() async {
    // Note: Actual cancellation happens through the app store
    // This just updates local state
    _subscription = _subscription?.copyWith(
      tier: SubscriptionTier.free,
      expiresAt: null,
      isTrialActive: false,
    );
    await _saveSubscription();
    _statusController.add(SubscriptionTier.free);
    notifyListeners();
  }

  @override
  Stream<SubscriptionTier> watchSubscriptionStatus() {
    return _statusController.stream;
  }


  /// Start a free trial
  Future<void> startFreeTrial() async {
    if (_subscription?.trialEndsAt != null) {
      throw ServiceError.fromCode(ErrorCode.purchaseFailed, 'Trial already used');
    }

    final trialEnds = DateTime.now().add(_trialDuration);
    _subscription = _subscription?.copyWith(
      tier: SubscriptionTier.premium,
      isTrialActive: true,
      trialEndsAt: trialEnds,
      expiresAt: trialEnds,
    );
    
    await _saveSubscription();
    _statusController.add(SubscriptionTier.premium);
    notifyListeners();
  }

  void _handlePurchaseUpdate(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        _verifyAndDeliverPurchase(purchase);
      } else if (purchase.status == PurchaseStatus.error) {
        // Handle error
      }

      if (purchase.pendingCompletePurchase) {
        _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _verifyAndDeliverPurchase(PurchaseDetails purchase) async {
    // In production, verify the purchase with your backend
    // For now, we'll trust the purchase
    
    final isPremium = purchase.productID == _premiumMonthlyId ||
                      purchase.productID == _premiumAnnualId;
    
    if (isPremium) {
      // Calculate expiration based on product
      final duration = purchase.productID == _premiumAnnualId
          ? const Duration(days: 365)
          : const Duration(days: 30);
      
      _subscription = _subscription?.copyWith(
        tier: SubscriptionTier.premium,
        expiresAt: DateTime.now().add(duration),
        isTrialActive: false,
        storeProductId: purchase.productID,
      );
      
      await _saveSubscription();
      _statusController.add(SubscriptionTier.premium);
      notifyListeners();
    }
  }

  /// Get pricing information
  Future<Map<SubscriptionPlan, String>> getPricing() async {
    final available = await _iap.isAvailable();
    if (!available) return {};

    final response = await _iap.queryProductDetails({
      _premiumMonthlyId,
      _premiumAnnualId,
    });

    final pricing = <SubscriptionPlan, String>{};
    for (final product in response.productDetails) {
      if (product.id == _premiumMonthlyId) {
        pricing[SubscriptionPlan.premiumMonthly] = product.price;
      } else if (product.id == _premiumAnnualId) {
        pricing[SubscriptionPlan.premiumAnnual] = product.price;
      }
    }
    return pricing;
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    _statusController.close();
    super.dispose();
  }
}
