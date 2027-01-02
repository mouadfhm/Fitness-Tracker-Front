// Walks through the App Store screens (first the ones no other app has:
// a workout story, the story layouts and repeat-a-meal) with a demo account and asks the
// "App Store screenshots" workflow (.github/workflows/app-store-screenshots.yml)
// to capture each one from the iPhone simulator.
//
// Run on a booted simulator, in English or French:
//   flutter test integration_test/app_store_screenshots_test.dart \
//     -d <simulator id> --dart-define=SCREENSHOT_LANG=fr
// Without the workflow polling, it just shows each screen and moves on.
//
// With --dart-define=APP_PREVIEW=true it plays the same screens as a ~25 s
// walk-through instead, for the App Store app preview video: the workflow
// records the simulator between the "preview/start" and "preview/end"
// signals.

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:fitness_tracker_app/main.dart';
import 'package:fitness_tracker_app/providers/achievement_provider.dart';
import 'package:fitness_tracker_app/providers/exercise_provider.dart';
import 'package:fitness_tracker_app/providers/food_provider.dart';
import 'package:fitness_tracker_app/providers/locale_provider.dart';
import 'package:fitness_tracker_app/providers/profile_provider.dart';
import 'package:fitness_tracker_app/providers/theme_provider.dart';
import 'package:fitness_tracker_app/screens/achievements_screen.dart';
import 'package:fitness_tracker_app/screens/foods_screen.dart';
import 'package:fitness_tracker_app/screens/home_screen.dart';
import 'package:fitness_tracker_app/screens/main_shell.dart';
import 'package:fitness_tracker_app/screens/progress_screen.dart';
import 'package:fitness_tracker_app/screens/repeat_meal_screen.dart';
import 'package:fitness_tracker_app/screens/widgets/bottom_nav_bar.dart';
import 'package:fitness_tracker_app/screens/widgets/notification_prompt_card.dart';
import 'package:fitness_tracker_app/screens/workout/workout_detail_screen.dart';
import 'package:fitness_tracker_app/services/navigation_service.dart';
import 'package:fitness_tracker_app/services/token_service.dart';
import 'package:fitness_tracker_app/workout_story/models/story_workout_data.dart';
import 'package:fitness_tracker_app/workout_story/screens/story_editor_screen.dart';
import 'package:fitness_tracker_app/workout_story/screens/story_template_screen.dart';
import 'package:fitness_tracker_app/workout_story/services/story_photo_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_backend.dart';
import 'demo_data.dart';

const _lang = String.fromEnvironment('SCREENSHOT_LANG', defaultValue: 'en');
const _preview = bool.fromEnvironment('APP_PREVIEW');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App Store ${_preview ? 'preview' : 'screenshots'} ($_lang)', (
    tester,
  ) async {
    final backend = await DemoBackend.start(language: _lang);
    addTearDown(backend.close);

    dotenv.loadFromString(envString: 'BASE_URL=${backend.baseUrl}');
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('language_code', _lang);
    await prefs.setString('theme_mode', 'light');
    // The weekly calendar rather than the simple activity log.
    await prefs.setString('workout_mode', 'advanced');
    await prefs.setBool(NotificationPromptCard.dismissedKey, true);
    await TokenService.saveToken('demo-token');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ProfileProvider()..fetchProfile(),
          ),
          ChangeNotifierProvider(create: (_) => FoodProvider()),
          ChangeNotifierProvider(create: (_) => ExercisesProvider()),
          ChangeNotifierProvider(create: (_) => AchievementsProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ],
        child: const MyApp(isLoggedIn: true),
      ),
    );

    /// In screenshot mode, waits for the screen and has it captured. In
    /// preview mode, shows it for a few seconds, scrolling the main list of
    /// the [screen] widget down by [scroll] pixels halfway through.
    Future<void> shoot(String name, {double scroll = 0, Type? screen}) async {
      if (!_preview) {
        await _waitUntilLoaded(tester);
        await backend.screenshot('$_lang/$name');
        return;
      }
      await _waitUntilLoaded(tester, settle: false);
      await _hold(tester, const Duration(milliseconds: 1500));
      if (scroll > 0) {
        // The vertical list with the most to scroll; other tabs' lists are
        // still in the tree, so look only inside this screen.
        final position = tester
            .stateList<ScrollableState>(
              find.descendant(
                of: find.byType(screen!),
                matching: find.byType(Scrollable),
              ),
            )
            .map((s) => s.position)
            .where((p) => p.axis == Axis.vertical)
            .reduce((a, b) => a.maxScrollExtent >= b.maxScrollExtent ? a : b);
        // Not awaited: the animation runs on frames, which _hold pumps.
        position.animateTo(
          scroll.clamp(0, position.maxScrollExtent),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeInOut,
        );
        await _hold(tester, const Duration(milliseconds: 2200));
      } else {
        await _hold(tester, const Duration(milliseconds: 1500));
      }
    }

    void selectTab(int index) {
      final bar = tester.element(
        find.byType(CustomBottomNavBar, skipOffstage: false),
      );
      MainShellScope.maybeOf(bar)!.select(index);
    }

    void open(Widget screen) {
      NavigationService.navigatorKey.currentState!.push(
        MaterialPageRoute(builder: (_) => screen),
      );
    }

    void back() => NavigationService.navigatorKey.currentState!.pop();

    if (_preview) {
      // Load the other tabs before recording, so the video doesn't show
      // them loading.
      for (final tab in [2, 1, 0]) {
        selectTab(tab);
        await _waitUntilLoaded(tester);
      }
      await backend.screenshot('preview/start');
    }

    // 1. A finished-looking story: the editor with a photo in.
    final story = _demoStory();
    late ui.Image photo;
    await tester.runAsync(() async => photo = await _demoPhoto());
    open(
      StoryEditorScreen(
        data: story,
        photoPicker: _DemoPhotoPicker(),
        decodePhoto: (_) async => photo,
      ),
    );
    await _waitUntilLoaded(tester, settle: false);
    await tester.tap(await _appear(tester, find.byIcon(Icons.add_photo_alternate_outlined)));
    await tester.tap(await _appear(tester, find.byIcon(Icons.photo_library_outlined), last: true));
    await shoot('1-story');
    back();

    // 2. The story layouts to pick from.
    open(StoryTemplateScreen(data: story));
    await shoot('2-story-layouts');
    back();

    // 3. Yesterday's lunch, ready to log again today.
    open(
      RepeatMealScreen(
        mealTime: 'lunch',
        source: _yesterdaysMeal('lunch'),
      ),
    );
    await shoot('3-repeat-meal');
    back();

    await shoot('4-today', scroll: 420, screen: HomeScreen);

    selectTab(2);
    await shoot('5-foods', scroll: 500, screen: FoodsScreen);

    selectTab(1);
    await shoot('6-week-plan');

    // Today's workout on the plan (DemoBackend always puts the first one on
    // today).
    open(const WorkoutDetailScreen(workoutId: 1));
    await shoot('7-workout', scroll: 300, screen: WorkoutDetailScreen);
    back();

    selectTab(3);
    open(const ProgressScreen());
    await shoot('8-progress');
    back();

    open(const AchievementsScreen());
    await shoot('9-achievements', scroll: 500, screen: AchievementsScreen);

    if (_preview) await backend.screenshot('preview/end');
  });
}

/// Keeps frames coming for [duration] of real time.
Future<void> _hold(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Pumps until [finder] finds something (the page or sheet has opened),
/// then returns its first (or [last]) match.
Future<Finder> _appear(WidgetTester tester, Finder finder, {bool last = false}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Never appeared: $finder');
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  // Let the open animation finish so the tap lands where it is drawn.
  await _hold(tester, const Duration(milliseconds: 600));
  return last ? finder.last : finder.first;
}

/// Pumps until nothing on screen is still loading, then (with [settle]) lets
/// animations (page transitions, the nav bar circle, charts) finish.
Future<void> _waitUntilLoaded(WidgetTester tester, {bool settle = true}) async {
  final spinner = find.byWidgetPredicate(
    (w) => w is ProgressIndicator && w.value == null,
  );
  // Give the screen time to start its requests and show its spinner first.
  await _hold(tester, Duration(milliseconds: settle ? 2000 : 300));
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (spinner.evaluate().isNotEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Still loading after 30 seconds');
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (settle) await _hold(tester, const Duration(seconds: 2));
}

/// The logged workout the story screenshots show.
StoryWorkoutData _demoStory() {
  final now = DateTime.now();
  final fr = _lang == 'fr';
  return StoryWorkoutData(
    title: fr ? 'Haut du corps' : 'Upper body',
    status: StoryWorkoutStatus.completed,
    date: DateTime(now.year, now.month, now.day),
    durationMinutes: 52,
    caloriesBurned: 340,
    category: fr ? 'Musculation' : 'Strength',
    exercises: [
      StoryExercise(name: fr ? 'Développé couché' : 'Bench press', sets: 4, reps: 8),
      StoryExercise(name: fr ? 'Tractions' : 'Pull-ups', sets: 4, reps: 6),
      StoryExercise(name: fr ? 'Développé militaire' : 'Overhead press', sets: 3, reps: 10),
      StoryExercise(name: fr ? 'Rowing barre' : 'Barbell row', sets: 3, reps: 10),
    ],
  );
}

/// The meal at [mealTime] from the demo data's last full day ("yesterday"
/// once DemoBackend has moved the dates to today).
PastMeal _yesterdaysMeal(String mealTime) {
  final data = jsonDecode(demoDataJson) as Map<String, dynamic>;
  final meals = (data[_lang]['meals'] as List)
      .where((m) => m['meal_time'] == mealTime)
      .toList()
    ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  final captured = DateTime.parse(demoDataCapturedOn);
  final yesterday = captured.subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
  final meal = meals.firstWhere(
    (m) => (m['date'] as String).startsWith(yesterday),
    orElse: () => meals.first,
  );
  final now = DateTime.now().subtract(const Duration(days: 1));
  final date =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  return PastMeal(date, meal['foods'] as List);
}

/// Hands the editor a made-up path; [_demoPhoto] is what it decodes to.
class _DemoPhotoPicker implements StoryPhotoPicker {
  @override
  Future<String?> pick(StoryPhotoSource source) async => 'demo-photo.jpg';

  @override
  Future<void> discard(Iterable<String> paths) async {}
}

/// A dark, gym-light backdrop drawn in code, so no stock photo is needed.
Future<ui.Image> _demoPhoto() {
  const size = ui.Size(1080, 1920);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    Offset.zero & size,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        const [Color(0xFF2E3B4E), Color(0xFF12161D), Color(0xFF07080A)],
        const [0, 0.55, 1],
      ),
  );
  // Soft overhead lights.
  for (final (x, y, r) in [(220.0, 260.0, 380.0), (860.0, 180.0, 300.0), (560.0, 900.0, 520.0)]) {
    canvas.drawCircle(
      Offset(x, y),
      r,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          Offset(x, y),
          r,
          const [Color(0x55FFE2B8), Color(0x00FFE2B8)],
        ),
    );
  }
  // A barbell rack silhouette along the bottom.
  final rack = ui.Paint()..color = const Color(0xFF050607);
  canvas.drawRect(const Rect.fromLTWH(0, 1500, 1080, 420), rack);
  for (final x in [140.0, 940.0]) {
    canvas.drawRect(Rect.fromLTWH(x - 18, 1080, 36, 440), rack);
  }
  canvas.drawRect(const Rect.fromLTWH(60, 1160, 960, 22), rack);
  for (final x in [90.0, 990.0]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 1171), width: 60, height: 230), const Radius.circular(14)),
      rack,
    );
  }
  return recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
}
