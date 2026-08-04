import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/ads_config.dart';
import 'usage_provider.dart';

/// AdMob provider managing banner, interstitial, and native ad policies.
class AdMobProvider extends ChangeNotifier {
  InterstitialAd? _interstitialAd;
  bool _isInterstitialAdLoaded = false;
  bool _isLoadingAd = false;
  int _retryCount = 0;

  bool _isAdShowing = false;
  UsageProvider? _usageProvider;

  // Getters
  bool get isInterstitialAdLoaded => _isInterstitialAdLoaded;
  bool get isLoadingAd => _isLoadingAd;

  AdMobProvider() {
    loadInterstitialAd();
  }

  // Set usage provider reference
  void setUsageProvider(UsageProvider usageProvider) {
    _usageProvider = usageProvider;
  }

  // Check if ads should be shown (free users only)
  bool get shouldShowAds {
    return _usageProvider?.isPro != true;
  }

  // Load interstitial ad
  Future<void> loadInterstitialAd() async {
    if (_isLoadingAd || _isInterstitialAdLoaded) return;

    _isLoadingAd = true;
    notifyListeners();

    try {
      await InterstitialAd.load(
        adUnitId: AdsConfig.interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _isInterstitialAdLoaded = true;
            _isLoadingAd = false;
            _retryCount = 0;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _isLoadingAd = false;
            _isInterstitialAdLoaded = false;
            _interstitialAd = null;
            notifyListeners();

            if (_retryCount < AdsConfig.maxRetryAttempts) {
              _retryCount++;
              Future.delayed(
                Duration(seconds: _retryCount * 4),
                loadInterstitialAd,
              );
            }
          },
        ),
      );
    } catch (e) {
      _isLoadingAd = false;
      _interstitialAd = null;
      notifyListeners();
    }
  }

  /// Shows the interstitial ad after a food image scan succeeds.
  /// Executes [onComplete] after the ad is dismissed or if ad fails/is unavailable.
  void showFoodResultInterstitial({required VoidCallback onComplete}) {
    if (!shouldShowAds || !_isInterstitialAdLoaded || _interstitialAd == null || _isAdShowing) {
      onComplete();
      // Ensure we attempt to load an ad for the next scan if not already loaded
      if (!_isInterstitialAdLoaded && !_isLoadingAd) {
        loadInterstitialAd();
      }
      return;
    }

    bool hasCompleted = false;
    void safeComplete() {
      if (!hasCompleted) {
        hasCompleted = true;
        onComplete();
      }
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        _isAdShowing = true;
      },
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialAdLoaded = false;
        _isAdShowing = false;
        notifyListeners();
        safeComplete();
        loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialAdLoaded = false;
        _isAdShowing = false;
        notifyListeners();
        safeComplete();
        loadInterstitialAd();
      },
    );

    try {
      _interstitialAd!.show();
    } catch (e) {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _isInterstitialAdLoaded = false;
      _isAdShowing = false;
      notifyListeners();
      safeComplete();
      loadInterstitialAd();
    }
  }

  Future<void> showInterstitialOnAnalysisEntry() async {
    // Retained for backward compatibility
  }

  // Deprecated helper compatibility
  void incrementActionCount() {
    // Retained for backward compatibility
  }

  @override
  void dispose() {
    _interstitialAd?.dispose();
    super.dispose();
  }
}
