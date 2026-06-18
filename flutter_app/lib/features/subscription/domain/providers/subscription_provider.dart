import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ── Subscription Tiers ─────────────────────────────────────────

enum SubscriptionTier { free, proMonthly, proYearly, lifetime }

extension SubscriptionTierX on SubscriptionTier {
  bool get isPremium => this != SubscriptionTier.free;
  
  String get displayName => switch (this) {
    SubscriptionTier.free => 'Free',
    SubscriptionTier.proMonthly => 'Pro Monthly',
    SubscriptionTier.proYearly => 'Pro Yearly',
    SubscriptionTier.lifetime => 'Lifetime',
  };

  String get description => switch (this) {
    SubscriptionTier.free => 'Basic workout tracking',
    SubscriptionTier.proMonthly => 'Full access, billed monthly',
    SubscriptionTier.proYearly => 'Full access, save 40% vs monthly',
    SubscriptionTier.lifetime => 'One-time payment, forever',
  };
}

// ── Product IDs (match RevenueCat dashboard) ──────────────────

class RevenueCatIds {
  static const String proMonthly = 'fitforge_pro_monthly';
  static const String proYearly = 'fitforge_pro_yearly';
  static const String lifetime = 'fitforge_lifetime';
  static const String entitlement = 'pro';  // RevenueCat entitlement ID
}

// ── Subscription State ─────────────────────────────────────────

class SubscriptionState {
  final SubscriptionTier tier;
  final DateTime? expiresAt;
  final bool isLoading;
  final String? error;
  final List<Package> availablePackages;

  const SubscriptionState({
    this.tier = SubscriptionTier.free,
    this.expiresAt,
    this.isLoading = false,
    this.error,
    this.availablePackages = const [],
  });

  bool get isPremium => tier.isPremium;

  SubscriptionState copyWith({
    SubscriptionTier? tier,
    DateTime? expiresAt,
    bool? isLoading,
    String? error,
    List<Package>? availablePackages,
  }) {
    return SubscriptionState(
      tier: tier ?? this.tier,
      expiresAt: expiresAt ?? this.expiresAt,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      availablePackages: availablePackages ?? this.availablePackages,
    );
  }
}

// ── Subscription Notifier ──────────────────────────────────────

class SubscriptionNotifier extends StateNotifier<SubscriptionState> {
  SubscriptionNotifier() : super(const SubscriptionState()) {
    _init();
  }

  Future<void> _init() async {
    state = state.copyWith(isLoading: true);
    try {
      await _refreshCustomerInfo();
      await _loadOfferings();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _refreshCustomerInfo() async {
    final info = await Purchases.getCustomerInfo();
    _updateFromCustomerInfo(info);
  }

  void _updateFromCustomerInfo(CustomerInfo info) {
    final entitlement = info.entitlements.active[RevenueCatIds.entitlement];
    if (entitlement == null) {
      state = state.copyWith(tier: SubscriptionTier.free, expiresAt: null);
      return;
    }

    // Determine tier from product identifier
    final productId = entitlement.productIdentifier;
    final tier = switch (productId) {
      RevenueCatIds.proMonthly => SubscriptionTier.proMonthly,
      RevenueCatIds.proYearly => SubscriptionTier.proYearly,
      RevenueCatIds.lifetime => SubscriptionTier.lifetime,
      _ => SubscriptionTier.proMonthly,
    };

    final expiresAt = entitlement.expirationDate != null
        ? DateTime.tryParse(entitlement.expirationDate!)
        : null;

    state = state.copyWith(tier: tier, expiresAt: expiresAt);
  }

  Future<void> _loadOfferings() async {
    try {
      final offerings = await Purchases.getOfferings();
      final current = offerings.current;
      if (current != null) {
        state = state.copyWith(availablePackages: current.availablePackages);
      }
    } catch (e) {
      debugPrint('Failed to load offerings: $e');
    }
  }

  // ── Purchase ─────────────────────────────────────────────

  Future<bool> purchase(Package package) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await Purchases.purchasePackage(package);
      _updateFromCustomerInfo(result);
      return true;
    } on PurchasesErrorCode catch (e) {
      if (e == PurchasesErrorCode.purchaseCancelledError) {
        // User cancelled — not an error
        state = state.copyWith(isLoading: false);
        return false;
      }
      state = state.copyWith(error: _purchaseErrorMessage(e));
      return false;
    } catch (e) {
      state = state.copyWith(error: 'Purchase failed. Please try again.');
      return false;
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> restorePurchases() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final info = await Purchases.restorePurchases();
      _updateFromCustomerInfo(info);
      final restored = info.entitlements.active.containsKey(RevenueCatIds.entitlement);
      if (!restored) {
        state = state.copyWith(error: 'No purchases found to restore.');
      }
      return restored;
    } catch (e) {
      state = state.copyWith(error: 'Restore failed. Please try again.');
      return false;
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  String _purchaseErrorMessage(PurchasesErrorCode code) => switch (code) {
    PurchasesErrorCode.networkError => 'Network error. Please check your connection.',
    PurchasesErrorCode.purchaseNotAllowedError => 'Purchases are not allowed on this device.',
    PurchasesErrorCode.purchaseInvalidError => 'Invalid purchase. Please try again.',
    _ => 'Something went wrong. Please try again.',
  };
}

// ── Providers ─────────────────────────────────────────────────

final subscriptionProvider =
    StateNotifierProvider<SubscriptionNotifier, SubscriptionState>(
  (ref) => SubscriptionNotifier(),
);

final isPremiumProvider = Provider<bool>(
  (ref) => ref.watch(subscriptionProvider).isPremium,
);

// ── Premium Feature Guard ──────────────────────────────────────

/// Use this to gate premium features in UI:
/// 
/// ```dart
/// ref.watch(premiumGuardProvider('ai_coaching'))
///     ? AiCoachingWidget()
///     : UpgradePromptWidget(feature: 'ai_coaching')
/// ```
final premiumGuardProvider = Provider.family<bool, String>(
  (ref, featureId) => ref.watch(isPremiumProvider),
);
