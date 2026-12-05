import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/ads_service.dart';
import 'ad_config.dart';

/// The app's one banner. [MainShell] shows it above the tab bar, shared by
/// all tabs, so there is only ever one banner loading and refreshing.
///
/// It uses an anchored adaptive size: as wide as the screen, with a height
/// Google picks for the device. That fills the width the fixed 320×50 size
/// left empty, and usually earns more per view.
class AdBannerWidget extends StatefulWidget {
  const AdBannerWidget({super.key});

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  /// The banner on screen, once one has loaded.
  BannerAd? _shown;

  /// A banner still loading. It replaces [_shown] when it loads.
  BannerAd? _loading;
  int? _requestedWidth;

  @override
  void initState() {
    super.initState();
    AdsService.ready.addListener(_maybeLoad);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad();
  }

  Future<void> _maybeLoad() async {
    final adUnitId = AdConfig.adUnitId;
    if (adUnitId == null || !AdsService.ready.value || !mounted) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0 || width == _requestedWidth) return;
    _requestedWidth = width;

    final size =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) return;

    _loading?.dispose();
    _loading = BannerAd(
      adUnitId: adUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || !identical(ad, _loading)) {
            ad.dispose();
            return;
          }
          final old = _shown;
          setState(() {
            _shown = ad as BannerAd;
            _loading = null;
          });
          old?.dispose();
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('[AdBanner] Failed to load: ${error.code} – ${error.message}');
          ad.dispose();
          if (identical(ad, _loading)) {
            _loading = null;
            // Let the next layout change try again.
            _requestedWidth = null;
          }
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    AdsService.ready.removeListener(_maybeLoad);
    _loading?.dispose();
    _shown?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _shown;
    if (ad == null) return const SizedBox.shrink();
    // The banner sits above the tab bar, so keep a clear gap between them.
    // Without it, people aiming for a tab tap the ad.
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
