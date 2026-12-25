import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The profile photo, kept on the phone only (it is not uploaded).
///
/// The picker hands back a file in a temporary folder that the system empties
/// when it wants, so the photo is copied into the app's own documents folder.
/// It is saved per account, so someone else signing in on the same phone
/// doesn't get the previous person's photo. Only the file name is stored:
/// on iOS the full path to the app's folder changes with app updates.
class ProfilePhotoStore {
  ProfilePhotoStore._();

  /// The key used before photos were saved per account: an absolute path to
  /// the picker's temporary file.
  static const _legacyKey = 'profile_picture_path';

  static String _key(Object userId) => 'profile_picture_$userId';

  /// For tests: where the photos go instead of the documents folder.
  @visibleForTesting
  static Future<Directory> Function() directory = getApplicationDocumentsDirectory;

  static Future<Directory> _folder() async {
    final folder = Directory('${(await directory()).path}/profile_photos');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  /// The saved photo of [userId], or null when there is none.
  static Future<String?> pathFor(Object userId) async {
    final prefs = await SharedPreferences.getInstance();
    await _adoptLegacy(prefs, userId);
    final name = prefs.getString(_key(userId));
    if (name == null || name.isEmpty) return null;
    final file = File('${(await _folder()).path}/$name');
    if (await file.exists()) return file.path;
    await prefs.remove(_key(userId));
    return null;
  }

  /// Copies the picked image in as [userId]'s photo and returns its path.
  /// Each save gets a new name, so the image cache can't show the old one.
  static Future<String> save(Object userId, String pickedPath) async {
    final prefs = await SharedPreferences.getInstance();
    final folder = await _folder();
    final dot = pickedPath.lastIndexOf('.');
    final slash = pickedPath.lastIndexOf(RegExp(r'[/\\]'));
    final extension = dot > slash ? pickedPath.substring(dot) : '.jpg';
    final name = 'user_${userId}_${DateTime.now().millisecondsSinceEpoch}$extension';
    final saved = await File(pickedPath).copy('${folder.path}/$name');
    await _deleteFile(folder, prefs.getString(_key(userId)));
    await prefs.setString(_key(userId), name);
    return saved.path;
  }

  /// Deletes [userId]'s photo, when the account is deleted.
  static Future<void> remove(Object userId) async {
    final prefs = await SharedPreferences.getInstance();
    await _deleteFile(await _folder(), prefs.getString(_key(userId)));
    await prefs.remove(_key(userId));
  }

  static Future<void> _deleteFile(Directory folder, String? name) async {
    if (name == null || name.isEmpty) return;
    try {
      final file = File('${folder.path}/$name');
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Could not delete old profile photo: $e');
    }
  }

  /// A photo picked before this version belongs to whoever opens their
  /// profile first; it is copied in while the temporary file still exists.
  static Future<void> _adoptLegacy(SharedPreferences prefs, Object userId) async {
    final legacy = prefs.getString(_legacyKey);
    if (legacy == null) return;
    await prefs.remove(_legacyKey);
    if (prefs.containsKey(_key(userId)) || legacy.isEmpty) return;
    try {
      if (await File(legacy).exists()) await save(userId, legacy);
    } catch (e) {
      debugPrint('Could not keep the earlier profile photo: $e');
    }
  }
}
