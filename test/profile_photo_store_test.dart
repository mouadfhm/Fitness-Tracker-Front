import 'dart:io';

import 'package:fitness_tracker_app/services/profile_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory documents;
  late Directory pickerCache;

  Future<String> picked(String name) async {
    final file = File('${pickerCache.path}/$name');
    await file.writeAsBytes([1, 2, 3]);
    return file.path;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    documents = await Directory.systemTemp.createTemp('documents');
    pickerCache = await Directory.systemTemp.createTemp('picker');
    ProfilePhotoStore.directory = () async => documents;
  });

  tearDown(() async {
    await documents.delete(recursive: true);
    await pickerCache.delete(recursive: true);
  });

  test('keeps a copy of the photo for that account only', () async {
    final source = await picked('image_picker_123.jpg');
    final saved = await ProfilePhotoStore.save(1, source);

    expect(saved, startsWith('${documents.path}/profile_photos/'));
    expect(saved, endsWith('.jpg'));
    // The picker's temporary file can go; the copy stays.
    await File(source).delete();
    expect(await ProfilePhotoStore.pathFor(1), saved);
    expect(await ProfilePhotoStore.pathFor(2), isNull);
  });

  test('stores a file name, not a full path', () async {
    await ProfilePhotoStore.save(1, await picked('a.png'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('profile_picture_1'), isNot(contains('/')));
  });

  test('a new photo replaces the old file', () async {
    final first = await ProfilePhotoStore.save(1, await picked('a.jpg'));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    final second = await ProfilePhotoStore.save(1, await picked('b.jpg'));

    expect(second, isNot(first));
    expect(await File(first).exists(), isFalse);
    expect(await ProfilePhotoStore.pathFor(1), second);
  });

  test('deleting the account deletes the photo', () async {
    final saved = await ProfilePhotoStore.save(1, await picked('a.jpg'));
    await ProfilePhotoStore.remove(1);

    expect(await File(saved).exists(), isFalse);
    expect(await ProfilePhotoStore.pathFor(1), isNull);
  });

  test('a photo picked before this version goes to the first account that looks', () async {
    final source = await picked('old.jpg');
    SharedPreferences.setMockInitialValues({'profile_picture_path': source});

    final adopted = await ProfilePhotoStore.pathFor(7);
    expect(adopted, isNotNull);
    expect(adopted, startsWith('${documents.path}/profile_photos/'));
    expect(await ProfilePhotoStore.pathFor(8), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('profile_picture_path'), isFalse);
  });

  test('an old photo whose file is gone is forgotten', () async {
    SharedPreferences.setMockInitialValues({'profile_picture_path': '/tmp/gone/nothing.jpg'});
    expect(await ProfilePhotoStore.pathFor(7), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('profile_picture_path'), isFalse);
  });
}
