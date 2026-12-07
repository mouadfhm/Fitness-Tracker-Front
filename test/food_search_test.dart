import 'package:fitness_tracker_app/utils/food_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matches every word in any order', () {
    const name = 'Chicken (Broilers Or Fryers, Breast, Meat Only, Cooked)';
    expect(foodMatchesQuery(name, 'chicken breast'), isTrue);
    expect(foodMatchesQuery(name, 'breast chicken'), isTrue);
    expect(foodMatchesQuery(name, 'chicken thigh'), isFalse);
    expect(foodMatchesQuery(name, ''), isTrue);
  });

  test('plain foods come before baby food and partial matches', () {
    final names = [
      'Fruit Babyfood (Bananas&pnappl, Str)',
      'Banana Chips',
      'Plantains, Raw (banana family)',
      'Bananas (Raw)',
    ];
    expect(searchFoods(names, 'banana', (n) => n), [
      'Banana Chips',
      'Bananas (Raw)',
      'Plantains, Raw (banana family)',
      'Fruit Babyfood (Bananas&pnappl, Str)',
    ]);
  });

  test('baby food is not pushed down when searched for', () {
    expect(foodSearchRank('Fruit Babyfood (Pears, Str)', 'baby'), lessThan(3));
  });

  test('plain rice comes before baby food and long dishes in French', () {
    final names = [
      'Riz pomme banane pour bébé',
      'Riz au lait à la vanille, en conserve',
      'Riz blanc, cuit',
      'Céréales de riz pour bébé',
    ];
    expect(searchFoods(names, 'riz', (n) => n), [
      'Riz blanc, cuit',
      'Riz au lait à la vanille, en conserve',
      'Riz pomme banane pour bébé',
      'Céréales de riz pour bébé',
    ]);
  });

  test('favourites stay first within a rank', () {
    final names = ['Riz blanc, cuit', 'Riz basmati complet cuit maison'];
    expect(
      searchFoods(names, 'riz', (n) => n, isPreferred: (n) => n.contains('basmati')),
      ['Riz basmati complet cuit maison', 'Riz blanc, cuit'],
    );
  });
}
