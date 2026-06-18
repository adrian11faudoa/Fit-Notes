import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// FitForge Ad Service
/// 
/// Core rules:
/// - NEVER show ads during active workouts
/// - NEVER interrupt set logging
/// - Max 1 interstitial per 30 minutes
/// - Rewarded ads are always opt-in
/// - Free users only (check subscription first)
class AdService {
  static final AdService instance = AdService._internal();
  AdService._internal();

  // ── Ad Unit IDs ───────────────────────────────────────────
  // Production IDs come from .env — test IDs used in debug
  static String get _bannerAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/6300978111'   // Test
          : 'ca-app-pub-3940256099942544/2934735716';  // Test
    }
    return Platform.isAndroid
        ? const String.fromEnvironment('ADMOB_BANNER_ANDROID')
        : const String.fromEnvironment('ADMOB_BANNER_IOS');
  }

  static String get _interstitialAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/1033173712'
          : 'ca-app-pub-3940256099942544/4411468910';
    }
    return Platform.isAndroid
        ? const String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID')
        : const String.fromEnvironment('ADMOB_INTERSTITIAL_IOS');
  }

  static String get _rewardedAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/5224354917'
          : 'ca-app-pub-3940256099942544/1712485313';
    }
    return Platform.isAndroid
        ? const String.fromEnvironment('ADMOB_REWARDED_ANDROID')
        : const String.fromEnvironment('ADMOB_REWARDED_IOS');
  }

  static String get _nativeAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/2247696110'
          : 'ca-app-pub-3940256099942544/3986624511';
    }
    return Platform.isAndroid
        ? const String.fromEnvironment('ADMOB_NATIVE_ANDROID')
        : const String.fromEnvironment('ADMOB_NATIVE_IOS');
  }

  // ── State ─────────────────────────────────────────────────
  bool _isWorkoutActive = false;
  DateTime? _lastInterstitialShown;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  bool _isPremium = false;

  static const Duration _interstitialCooldown = Duration(minutes: 30);

  // ── Lifecycle ─────────────────────────────────────────────

  void setWorkoutActive(bool active) {
    _isWorkoutActive = active;
    if (active) _interstitialAd?.dispose();
  }

  void setPremium(bool isPremium) {
    _isPremium = isPremium;
  }

  // ── Banner Ad ─────────────────────────────────────────────

  BannerAd? createBannerAd() {
    if (_isPremium || _isWorkoutActive) return null;
    return BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner failed: ${error.message}');
          ad.dispose();
        },
      ),
    );
  }

  // ── Interstitial (after workout completion) ────────────────

  Future<void> preloadInterstitial() async {
    if (_isPremium) return;
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (error) => debugPrint('Interstitial failed: ${error.message}'),
      ),
    );
  }

  /// Show interstitial after workout. Respects cooldown.
  Future<bool> showPostWorkoutInterstitial() async {
    if (_isPremium) return false;
    if (_isWorkoutActive) return false;

    // Enforce 30-minute cooldown
    if (_lastInterstitialShown != null) {
      final elapsed = DateTime.now().difference(_lastInterstitialShown!);
      if (elapsed < _interstitialCooldown) {
        debugPrint('Interstitial skipped — cooldown ${elapsed.inMinutes}/${_interstitialCooldown.inMinutes} min');
        return false;
      }
    }

    if (_interstitialAd == null) {
      debugPrint('Interstitial not loaded');
      return false;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        preloadInterstitial(); // Preload next one
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
      },
    );

    await _interstitialAd!.show();
    _lastInterstitialShown = DateTime.now();
    return true;
  }

  // ── Rewarded Ad (unlock premium analytics) ────────────────

  Future<void> preloadRewardedAd() async {
    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) => debugPrint('Rewarded failed: ${error.message}'),
      ),
    );
  }

  /// Show rewarded ad and callback on reward earned.
  Future<void> showRewardedAd({
    required VoidCallback onRewarded,
    VoidCallback? onDismissed,
  }) async {
    if (_rewardedAd == null) {
      debugPrint('Rewarded ad not ready');
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        onDismissed?.call();
        preloadRewardedAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
      },
    );

    await _rewardedAd!.show(
      onUserEarnedReward: (_, reward) {
        debugPrint('Reward earned: ${reward.amount} ${reward.type}');
        onRewarded();
      },
    );
  }

  void dispose() {
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
  }
}

// ── Banner Ad Widget ───────────────────────────────────────────

import 'package:flutter/material.dart';

class FitForgeBannerAd extends StatefulWidget {
  const FitForgeBannerAd({super.key});

  @override
  State<FitForgeBannerAd> createState() => _FitForgeBannerAdState();
}

class _FitForgeBannerAdState extends State<FitForgeBannerAd> {
  BannerAd? _bannerAd;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _bannerAd = AdService.instance.createBannerAd();
    _bannerAd?.load().then((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _bannerAd == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      height: _bannerAd!.size.height.toDouble(),
      child: AdWidget(ad: _bannerAd!),
    );
  }
}
