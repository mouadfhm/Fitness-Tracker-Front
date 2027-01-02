import 'dart:convert';

import 'package:fitness_tracker_app/l10n/app_localizations.dart';
import 'package:fitness_tracker_app/screens/meal_detail_screen.dart';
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

List<dynamic> _rice({Object? entryId = 9}) => [
      {
        'id': 5,
        'name': 'Rice',
        'calories': 130,
        'protein': 2.7,
        'fats': 0.3,
        'carbs': 28,
        'pivot': {'id': entryId, 'meal_id': 3, 'quantity': 100},
      },
    ];

void main() {
  setUpAll(() => dotenv.loadFromString(envString: 'BASE_URL=http://localhost/api'));
  setUp(() => FlutterSecureStorage.setMockInitialValues({'token': 'secret'}));

  testWidgets('changes the grams of a logged food', (tester) async {
    final foods = _rice();
    List<dynamic>? updated;
    http.Request? sent;
    final client = MockClient((request) async {
      sent = request;
      return http.Response(jsonEncode({'message': 'Food updated.'}), 200);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(_wrap(MealDetailScreen(
        mealTime: 'lunch',
        foods: foods,
        onFoodsUpdated: (f) => updated = f,
      )));
      expect(find.text('130 kcal'), findsWidgets);

      await tester.tap(find.byKey(const Key('edit_quantity_0')));
      await tester.pumpAndSettle();

      // Out of range: the sheet stays open and says why.
      await tester.enterText(find.byKey(const Key('quantity_field')), '0');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Enter an amount between 1 and 5,000 g.'), findsOneWidget);
      expect(sent, isNull);

      // A French keyboard types a comma.
      await tester.enterText(find.byKey(const Key('quantity_field')), '150,5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }, () => client);

    expect(sent!.method, 'PUT');
    expect(sent!.url.path, '/api/meals/3/food-entries/9');
    expect(jsonDecode(sent!.body), {'quantity': 150.5});
    expect(sent!.headers['Authorization'], 'Bearer secret');
    expect(foods.first['pivot']['quantity'], 150.5);
    expect(updated, isNotNull);
    expect(find.text('196 kcal'), findsWidgets);
  });

  testWidgets('a failed change keeps the old amount', (tester) async {
    final foods = _rice();
    final client = MockClient((_) async => http.Response('{"message":"Server Error"}', 500));

    await http.runWithClient(() async {
      await tester.pumpWidget(_wrap(MealDetailScreen(mealTime: 'lunch', foods: foods)));
      await tester.tap(find.byKey(const Key('edit_quantity_0')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('quantity_field')), '200');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }, () => client);

    expect(foods.first['pivot']['quantity'], 100);
    expect(find.textContaining("Couldn't change the amount."), findsOneWidget);
  });

  testWidgets('an entry without an id offers no edit', (tester) async {
    await tester.pumpWidget(_wrap(MealDetailScreen(mealTime: 'lunch', foods: _rice(entryId: null))));
    expect(find.byKey(const Key('edit_quantity_0')), findsNothing);
  });
}
