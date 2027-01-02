import 'package:fitness_tracker_app/l10n/app_localizations.dart';
import 'package:fitness_tracker_app/screens/intro_screen.dart';
import 'package:fitness_tracker_app/screens/login_screen.dart';
import 'package:fitness_tracker_app/screens/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Runs [body] ignoring layout overflow outside the intro: the login and
/// registration screens it opens are laid out with the test font, which is
/// much wider than the real one, and their layout isn't what these tests
/// check.
Future<void> _ignoringOtherOverflow(Future<void> Function() body) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final overflow = details.exceptionAsString().contains('overflowed');
    final fromIntro = details.toString().contains('intro_screen.dart');
    if (overflow && !fromIntro) return;
    previous?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
}

/// An iPhone-sized screen, like the ones the intro is made for.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _app() => const MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: IntroScreen(),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(envString: 'BASE_URL=http://localhost/api');
  });

  testWidgets('shows on first launch only', (tester) async {
    expect(await IntroScreen.shouldShow(), isTrue);
    SharedPreferences.setMockInitialValues({IntroScreen.seenKey: true});
    expect(await IntroScreen.shouldShow(), isFalse);
  });

  testWidgets('walks the three pages, then opens registration', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    expect(find.text('Your daily calorie goal'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Log meals in seconds'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Track your workouts'), findsOneWidget);
    expect(find.text('Create my account'), findsOneWidget);

    await _ignoringOtherOverflow(() async {
      await tester.tap(find.byKey(const ValueKey('intro-next')));
      await tester.pumpAndSettle();
    });
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.byType(IntroScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(IntroScreen.seenKey), isTrue);
  });

  testWidgets('no story page, and no picture at 200% text size',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: _app(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('story'), findsNothing);
    // At very large text the picture is left out, so the words fit.
    expect(find.byType(FittedBox), findsNothing);
    expect(find.text('Your daily calorie goal'), findsOneWidget);
  });

  testWidgets('skip goes to the login screen', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await _ignoringOtherOverflow(() async {
      await tester.tap(find.byKey(const ValueKey('intro-skip')));
      await tester.pumpAndSettle();
    });
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(RegisterScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(IntroScreen.seenKey), isTrue);
  });
}
