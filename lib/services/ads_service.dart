import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../utils/ad_config.dart';

/// Asks for ad consent where the law requires it, then starts the Mobile Ads
/// SDK. Banners wait for [ready] before they request an ad.
///
/// Google only serves ads in the EEA, the UK and Switzerland when the app
/// collects consent through a certified consent platform, which is what the
/// User Messaging Platform (UMP) built into google_mobile_ads is. Elsewhere
/// UMP shows nothing and [ready] turns true straight away. The message
/// itself is set up in AdMob under Privacy & messaging.
class AdsService {
  AdsService._();

  /// True once ads may be requested and the SDK is initialised.
  static final ValueNotifier<bool> ready = ValueNotifier(false);

  /// True when the user must be able to change their consent later
  /// (EEA/UK users), so Settings shows an "Ad privacy choices" row.
  static final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  static bool _started = false;

  /// Runs once per app launch. Called when the main tabs first appear, so a
  /// consent message never covers the intro or sign-in screens.
  static Future<void> start() async {
    if (_started || !AdConfig.enabled) return;
    _started = true;

    final updated = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => updated.complete(),
      (error) {
        debugPrint('[Ads] Consent info update failed: ${error.message}');
        updated.complete();
      },
    );
    await updated.future;

    // Consent given on an earlier launch still counts: start ads now rather
    // than after the form below, which shows nothing in that case anyway.
    await _initIfAllowed();

    final shown = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((error) {
      if (error != null) {
        debugPrint('[Ads] Consent form failed: ${error.message}');
      }
      shown.complete();
    });
    await shown.future;

    await _refreshPrivacyOptions();
    await _initIfAllowed();
  }

  /// Opens the consent form again, from Settings.
  static Future<void> showPrivacyOptions() async {
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) {
        debugPrint('[Ads] Privacy options failed: ${error.message}');
      }
      done.complete();
    });
    await done.future;
    await _initIfAllowed();
  }

  static Future<void> _refreshPrivacyOptions() async {
    try {
      privacyOptionsRequired.value =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
    } catch (_) {}
  }

  static Future<void> _initIfAllowed() async {
    if (ready.value) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      ready.value = true;
    } catch (e) {
      debugPrint('[Ads] Mobile Ads init failed: $e');
    }
  }
}
