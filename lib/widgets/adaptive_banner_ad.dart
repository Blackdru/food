import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import '../config/ads_config.dart';
import '../providers/usage_provider.dart';

class AdaptiveBannerAd extends StatefulWidget {
  const AdaptiveBannerAd({super.key});

  @override
  State<AdaptiveBannerAd> createState() => _AdaptiveBannerAdState();
}

class _AdaptiveBannerAdState extends State<AdaptiveBannerAd> {
  BannerAd? _bannerAd;
  bool _isAdLoaded = false;
  bool _isLoadingAd = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isLoadingAd && _bannerAd == null) {
      _loadBannerAd();
    }
  }

  Future<void> _loadBannerAd() async {
    if (_isLoadingAd) return;

    _isLoadingAd = true;

    try {
      // Use standard banner size (320x50)
      _bannerAd = BannerAd(
        adUnitId: AdsConfig.bannerAdUnitId,
        size: AdSize.banner, // 320x50
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) {
              setState(() {
                _isAdLoaded = true;
                _isLoadingAd = false;
              });
            }
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _isAdLoaded = false;
                _isLoadingAd = false;
              });
            }
          },
        ),
      );

      await _bannerAd!.load();
    } catch (e) {
      _isLoadingAd = false;
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<UsageProvider>(
      builder: (context, usageProvider, child) {
        // Hide banner for pro users
        if (usageProvider.isPro) {
          return const SizedBox.shrink();
        }

        // Show banner only when loaded
        if (!_isAdLoaded || _bannerAd == null) {
          // Don't show anything while loading
          return const SizedBox.shrink();
        }

        return Container(
          alignment: Alignment.center,
          width: _bannerAd!.size.width.toDouble(),
          height: _bannerAd!.size.height.toDouble(),
          color: Colors.transparent,
          child: AdWidget(ad: _bannerAd!),
        );
      },
    );
  }
}
