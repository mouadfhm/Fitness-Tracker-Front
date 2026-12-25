// import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/foundation.dart' show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'food_cache.dart';
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter

class TokenService {
  // Secure storage for mobile (Android/iOS/desktop)
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  /// Save token (mobile → secure storage, web → localStorage)
  static Future<void> saveToken(String token) async {
    // if (kIsWeb) {
    //   html.window.localStorage['token'] = token;
    // } else {
    await _secureStorage.write(key: 'token', value: token);
    // }
  }

  /// Read token (returns null if no token found)
  ///
  /// A token that can't be read counts as no token, so the app still starts
  /// (on the sign-in screen) instead of stopping on a blank one. On Android
  /// that means the keystore key is gone, for example after the storage came
  /// back from another phone's backup, so the unreadable data is cleared. On
  /// iOS the keychain is only locked for now (the phone was not unlocked
  /// since it restarted), so the token is kept for the next launch.
  static Future<String?> getToken() async {
    // if (kIsWeb) {
    //   return html.window.localStorage['token'];
    // } else {
    try {
      return await _secureStorage.read(key: 'token');
    } catch (e) {
      debugPrint('Stored sign-in unreadable: $e');
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _secureStorage.deleteAll();
        } catch (_) {}
      }
      return null;
    }
    // }
  }

  /// Delete token (logout)
  static Future<void> deleteToken() async {
    // if (kIsWeb) {
    //   html.window.localStorage.remove('token');
    // } else {
    await _secureStorage.delete(key: 'token');
    // }
    // The saved food list holds this account's favourites and own foods.
    await FoodCache.clear();
  }
}
