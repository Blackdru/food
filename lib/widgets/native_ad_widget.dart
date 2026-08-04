import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import '../config/ads_config.dart';
import '../config/app_colors.dart';
import '../providers/admob_provider.dart';
import '../providers/theme_provider.dart';

class NativeAdWidget extends StatefulWidget {
  final TemplateType templateType;

  const NativeAdWidget({
    super.key,
    this.templateType = TemplateType.small,
  });

  @override
  State<NativeAdWidget> createState() => _NativeAdWidgetState();
}

class _NativeAdWidgetState extends State<NativeAdWidget> {
  NativeAd? _nativeAd;
  bool _isLoaded = false;
  bool _isFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNativeAd();
    });
  }

  void _loadNativeAd() {
    final admobProvider = context.read<AdMobProvider>();
    if (!admobProvider.shouldShowAds) return;

    final isDarkMode = context.read<ThemeProvider>().isDarkMode;

    _nativeAd = NativeAd(
      adUnitId: AdsConfig.nativeAdUnitId,
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (mounted) {
            setState(() {
              _isLoaded = true;
            });
          }
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _isFailed = true;
              _isLoaded = false;
            });
          }
        },
      ),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: widget.templateType,
        mainBackgroundColor:
            isDarkMode ? AppColors.surfaceDark : AppColors.surfaceLight,
        cornerRadius: 12.0,
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: Colors.white,
          backgroundColor: AppColors.primary,
          style: NativeTemplateFontStyle.bold,
          size: 14.0,
        ),
        primaryTextStyle: NativeTemplateTextStyle(
          textColor: isDarkMode
              ? AppColors.textPrimaryDark
              : AppColors.textPrimaryLight,
          style: NativeTemplateFontStyle.bold,
          size: 14.0,
        ),
        secondaryTextStyle: NativeTemplateTextStyle(
          textColor: isDarkMode
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight,
          style: NativeTemplateFontStyle.normal,
          size: 12.0,
        ),
        tertiaryTextStyle: NativeTemplateTextStyle(
          textColor: isDarkMode
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight,
          style: NativeTemplateFontStyle.normal,
          size: 11.0,
        ),
      ),
    );

    _nativeAd!.load();
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final admobProvider = context.watch<AdMobProvider>();
    if (!admobProvider.shouldShowAds || _isFailed || !_isLoaded || _nativeAd == null) {
      return const SizedBox.shrink();
    }

    final double height =
        widget.templateType == TemplateType.medium ? 320.0 : 100.0;

    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: AdWidget(ad: _nativeAd!),
    );
  }
}
