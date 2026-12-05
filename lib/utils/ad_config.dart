import 'dart:io';

import 'package:flutter/foundation.dart';

class AdConfig {
  AdConfig._();

  // AdMob App IDs are per platform and live in the native config:
  //   Android: ca-app-pub-4974791906266394~1619455967 (AndroidManifest.xml)
  //   iOS:     GADApplicationIdentifier in ios/Runner/Info.plist

  // Banner ad unit IDs, used for the one banner above the tab bar.
  static const String _androidAdUnitId = 'ca-app-pub-4974791906266394/1779797786';

  // iOS needs its own AdMob app and ad units: the Android ones don't serve on
  // iOS. Until they exist, ads stay off on iOS. When turning them on, also
  // set GADApplicationIdentifier to the iOS app ID, add SKAdNetworkItems and
  // NSUserTrackingUsageDescription to Info.plist, and add an IDFA explainer
  // message in AdMob (Privacy & messaging), which the consent flow in
  // AdsService then shows before the App Tracking Transparency prompt.
  static const String? _iosAdUnitId = null;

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
      if (_iosAdUnitId == null) return null;
      return kReleaseMode ? _iosAdUnitId : _iosTestAdUnitId;
    }
    return null;
  }

  static bool get enabled => adUnitId != null;

  // Native ad unit ID — reserved for future native ad implementation.
  // Requires NativeAdFactory on Android (MainActivity.kt) and iOS (AppDelegate.swift).
  static const String nativeAdUnitId = 'ca-app-pub-4974791906266394/4649503708';
}
