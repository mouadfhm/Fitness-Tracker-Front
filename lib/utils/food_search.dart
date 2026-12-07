/// Search helpers for the food list.
///
/// The food database is mostly USDA entries, so a plain "contains" search for
/// "banana" returns baby food purées and banana chips before plain bananas,
/// and "chicken breast" finds nothing because the names read
/// "Chicken (Broilers Or Fryers, Breast, ...)".
library;

List<String> _words(String text) => text
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9à-ÿ]+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// True when every word typed appears somewhere in [name], in any order.
bool foodMatchesQuery(String name, String query) {
  final queryWords = _words(query);
  if (queryWords.isEmpty) return true;
  final lower = name.toLowerCase();
  return queryWords.every(lower.contains);
}

/// Lower is better. Names that start with the query come first, then names
/// with a word starting with it, then anything else; baby food goes last
/// unless the person searched for it.
int foodSearchRank(String name, String query) {
  final lower = name.toLowerCase();
  final q = query.trim().toLowerCase();
  int rank;
  if (q.isEmpty) {
    rank = 0;
  } else if (lower.startsWith(q)) {
    rank = 0;
  } else if (_words(name).any((w) => w.startsWith(_words(q).first))) {
    rank = 1;
  } else {
    rank = 2;
  }
  if (isBabyFood(lower) && !isBabyFood(q) && !q.contains('baby')) rank += 3;
  return rank;
}

/// Old USDA names say "Babyfood"; the plain English and French names say
/// "baby food", "for babies" or "pour bébé".
bool isBabyFood(String lowerName) =>
    lowerName.contains('babyfood') ||
    lowerName.contains('baby food') ||
    lowerName.contains('for baby') ||
    lowerName.contains('for babies') ||
    lowerName.contains('infant') ||
    lowerName.contains('bébé') ||
    lowerName.contains('nourrisson');

/// Filters [items] by [query] and orders them by [foodSearchRank], then by
/// how plain the name is (fewer words first: "Riz blanc, cuit" before "Riz
/// au lait à la vanille"), keeping the original order (favourites and most
/// used first) for names alike.
///
/// [isPreferred] puts favourites and foods the person has logged before
/// ahead of plainer names within a rank.
List<T> searchFoods<T>(
  List<T> items,
  String query,
  String Function(T) nameOf, {
  bool Function(T)? isPreferred,
}) {
  final matches = <(int, int, int, int, T)>[];
  final searching = query.trim().isNotEmpty;
  for (var i = 0; i < items.length; i++) {
    final name = nameOf(items[i]);
    if (foodMatchesQuery(name, query)) {
      final preferred = isPreferred?.call(items[i]) ?? false;
      matches.add((
        foodSearchRank(name, query),
        preferred ? 0 : 1,
        searching ? _words(name).length : 0,
        i,
        items[i],
      ));
    }
  }
  matches.sort((a, b) {
    for (final c in [a.$1.compareTo(b.$1), a.$2.compareTo(b.$2), a.$3.compareTo(b.$3)]) {
      if (c != 0) return c;
    }
    return a.$4.compareTo(b.$4);
  });
  return [for (final m in matches) m.$5];
}
