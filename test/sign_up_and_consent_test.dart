import 'dart:convert';

import 'package:fitness_tracker_app/l10n/app_localizations.dart';
import 'package:fitness_tracker_app/screens/health_consent_screen.dart';
import 'package:fitness_tracker_app/screens/register_screen.dart';
import 'package:fitness_tracker_app/services/api_service.dart';
import 'package:fitness_tracker_app/utils/age_gate.dart';
import 'package:fitness_tracker_app/utils/friendly_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

class _FakeApi extends ApiService {
  int consents = 0;

  @override
  Future<void> giveHealthConsent() async => consents++;
}

void main() {
  setUpAll(() => dotenv.loadFromString(envString: 'BASE_URL=http://localhost/api'));
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('age gate', () {
    final today = DateTime(2026, 12, 25);

    test('the latest allowed birthday is 16 years ago today', () {
      expect(minimumAge, 16);
      expect(latestAllowedBirthDate(today), DateTime(2010, 12, 25));
    });

    test('turning 16 today is old enough, tomorrow is not', () {
      expect(isOldEnough(DateTime(2010, 12, 25), today), isTrue);
      expect(isOldEnough(DateTime(2010, 12, 26), today), isFalse);
      expect(isOldEnough(DateTime(1990, 4, 12), today), isTrue);
    });

    test('a leap-day birthday counts from the 29th', () {
      expect(isOldEnough(DateTime(2008, 2, 29), DateTime(2024, 2, 28)), isFalse);
      expect(isOldEnough(DateTime(2008, 2, 29), DateTime(2024, 2, 29)), isTrue);
    });

    test('the time of day does not matter', () {
      expect(isOldEnough(DateTime(2010, 12, 25, 23, 59), DateTime(2026, 12, 25, 0, 1)), isTrue);
    });
  });

  group('sign-up form', () {
    testWidgets('asks for a birthday and the consent before calling the server', (tester) async {
      await tester.pumpWidget(_wrap(const RegisterScreen()));
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.pump();

      expect(find.text('Please enter your date of birth.'), findsOneWidget);
      expect(find.textContaining('Please agree to continue.'), findsOneWidget);
    });

    testWidgets('refuses someone younger than 16', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(const RegisterScreen()));

      await tester.ensureVisible(find.byKey(const Key('register_birth_date_field')));
      await tester.tap(find.byKey(const Key('register_birth_date_field')));
      await tester.pumpAndSettle();
      // The picker opens on the year grid; five years old is always too young.
      await tester.tap(find.text('${DateTime.now().year - 5}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.pump();

      expect(find.text('You must be at least 16 to use Fitness Tracker.'), findsOneWidget);
    });

    testWidgets('ticking the box clears its error', (tester) async {
      await tester.pumpWidget(_wrap(const RegisterScreen()));
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.pump();
      expect(find.textContaining('Please agree to continue.'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('register_health_consent')));
      await tester.tap(find.byKey(const Key('register_health_consent')));
      await tester.pump();
      expect(find.textContaining('Please agree to continue.'), findsNothing);
    });
  });

  group('register call', () {
    test('sends the birthday and the consent', () async {
      Map<String, dynamic>? sent;
      final client = MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'access_token': 'abc', 'user': {'id': 1}}), 201);
      });
      await http.runWithClient(
        () => ApiService().register('Sam', 'sam@example.com', 'password1', 'password1',
            birthDate: DateTime(2000, 3, 4), healthDataConsent: true),
        () => client,
      );
      expect(sent!['birth_date'], '2000-03-04');
      expect(sent!['health_data_consent'], isTrue);
    });

    Future<String> errorFor(Map<String, dynamic> errors) async {
      final client = MockClient((_) async => http.Response(jsonEncode({'errors': errors}), 422));
      try {
        await http.runWithClient(
          () => ApiService().register('Sam', 'sam@example.com', 'password1', 'password1',
              birthDate: DateTime(2015, 1, 1), healthDataConsent: true),
          () => client,
        );
      } on UserFacingException catch (e) {
        return e.message;
      }
      fail('register did not fail');
    }

    test('explains the server refusing the age', () async {
      expect(
        await errorFor({'birth_date': ['You must be at least 16 to use the app.']}),
        'You must be at least 16 to use Fitness Tracker.',
      );
    });

    test('explains an email that already has an account', () async {
      expect(
        await errorFor({'email': ['The email has already been taken.']}),
        'An account with this email already exists. Try logging in.',
      );
    });
  });

  group('health consent', () {
    test('only accounts that never answered are asked', () {
      expect(needsHealthConsent({'id': 1, 'health_data_consent_at': null}), isTrue);
      expect(needsHealthConsent({'id': 1, 'health_data_consent_at': '2026-12-25T20:00:00Z'}), isFalse);
      // A server without the field yet asks nothing.
      expect(needsHealthConsent({'id': 1}), isFalse);
    });

    testWidgets('agreeing saves the consent and closes the screen', (tester) async {
      final api = _FakeApi();
      bool? result;
      await tester.pumpWidget(_wrap(Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => HealthConsentScreen(apiService: api)),
            );
          },
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Your health data'), findsOneWidget);

      await tester.tap(find.byKey(const Key('health_consent_agree')));
      await tester.pumpAndSettle();

      expect(api.consents, 1);
      expect(result, isTrue);
      expect(find.text('Your health data'), findsNothing);
    });

    testWidgets('declining offers to log out or delete the account', (tester) async {
      await tester.pumpWidget(_wrap(HealthConsentScreen(apiService: _FakeApi())));

      await tester.tap(find.byKey(const Key('health_consent_decline')));
      await tester.pumpAndSettle();

      expect(find.text('Without your consent'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);

      await tester.tap(find.text('Go back'));
      await tester.pumpAndSettle();
      expect(find.text('Without your consent'), findsNothing);
      expect(find.text('Your health data'), findsOneWidget);
    });
  });
}
