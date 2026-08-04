import 'dart:io';
import 'package:flutter/foundation.dart';

/// Ads configuration containing official production & test AdMob IDs.
class AdsConfig {
  // Application ID
  static const String appId = 'ca-app-pub-3990640624622013~9537341561';

  // Google Test Ad Unit IDs (used during development / test mode to comply with policy)
  static const String _androidTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _iosTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';

  static const String _androidTestInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _iosTestInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/4411468910';

  static const String _androidTestNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';
  static const String _iosTestNativeAdUnitId =
      'ca-app-pub-3940256099942544/3986624511';

  // Production Ad Unit IDs provided by user
  static const String _productionBannerAdUnitId =
      'ca-app-pub-3990640624622013/8219711849';
  static const String _productionInterstitialAdUnitId =
      'ca-app-pub-3990640624622013/5545447042';
  static const String _productionNativeAdUnitId =
      'ca-app-pub-3990640624622013/1036904556';

  // Set to kDebugMode by default so development doesn't trigger invalid clicks, 
  // but uses real production IDs in release mode. Set false to test production IDs directly.
  static const bool _useTestAdsInDebug = kDebugMode;

  // Banner Ad Unit ID
  static String get bannerAdUnitId {
    if (_useTestAdsInDebug) {
      return Platform.isAndroid
          ? _androidTestBannerAdUnitId
          : _iosTestBannerAdUnitId;
    }
    return _productionBannerAdUnitId;
  }

  // Interstitial / Rewarded Interstitial Ad Unit ID
  static String get interstitialAdUnitId {
    if (_useTestAdsInDebug) {
      return Platform.isAndroid
          ? _androidTestInterstitialAdUnitId
          : _iosTestInterstitialAdUnitId;
    }
    return _productionInterstitialAdUnitId;
  }

  // Native Advanced Ad Unit ID
  static String get nativeAdUnitId {
    if (_useTestAdsInDebug) {
      return Platform.isAndroid
          ? _androidTestNativeAdUnitId
          : _iosTestNativeAdUnitId;
    }
    return _productionNativeAdUnitId;
  }

  // Maximum ad retry attempts
  static const int maxRetryAttempts = 3;
}
