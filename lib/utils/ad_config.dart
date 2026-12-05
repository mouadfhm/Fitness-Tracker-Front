import 'dart:io';

import 'package:flutter/foundation.dart';

class AdConfig {
  AdConfig._();

  // AdMob App IDs are per platform and live in the native config:
  //   Android: ca-app-pub-4974791906266394~1619455967 (AndroidManifest.xml)
  //   iOS:     ca-app-pub-4974791906266394~9686781031 (GADApplicationIdentifier in ios/Runner/Info.plist)

  // Banner ad unit IDs, used for the one banner above the tab bar.
  static const String _androidAdUnitId = 'ca-app-pub-4974791906266394/1779797786';

  // iOS has its own AdMob app and banner unit (the Android ones don't serve
  // there). Info.plist carries the iOS App ID, the tracking prompt text and
  // Google's SKAdNetwork IDs. The App Tracking Transparency prompt comes from
  // the IDFA explainer message in AdMob (Privacy & messaging), which the
  // consent flow in AdsService shows.
  static const String _iosAdUnitId = 'ca-app-pub-4974791906266394/2640871430';

  // Google's sample banner units. Debug and profile builds use them, so
  // testing the app never sends taps or views to the real units: AdMob can
  // limit an account for clicks on its own ads.
  static const String _androidTestAdUnitId = 'ca-app-pub-3940256099942544/9214589741';
  static const String _iosTestAdUnitId = 'ca-app-pub-3940256099942544/2435281174';

  /// The banner unit for this platform, or null where ads are off.
  static String? get adUnitId {
    if (kIsWeb) return null;
    if (Platform.isAndroid) {
      return kReleaseMode ? _androidAdUnitId : _androidTestAdUnitId;
    }
    if (Platform.isIOS) {
      return kReleaseMode ? _iosAdUnitId : _iosTestAdUnitId;
    }
    return null;
  }

  static bool get enabled => adUnitId != null;

  // Native ad unit ID — reserved for future native ad implementation.
  // Requires NativeAdFactory on Android (MainActivity.kt) and iOS (AppDelegate.swift).
  static const String nativeAdUnitId = 'ca-app-pub-4974791906266394/4649503708';
}
