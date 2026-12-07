import 'package:flutter/material.dart';
import '../utils/friendly_error.dart';
import '../services/api_service.dart';

class ExercisesProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<dynamic> _allWorkouts = [];
  List<dynamic> get allWorkouts => _allWorkouts;

  List<dynamic> _filteredWorkouts = [];
  List<dynamic> get filteredWorkouts => _filteredWorkouts;

  List<String> _categories = [];
  List<String> get categories => _categories;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // Filtering parameters
  String _selectedCategory = 'All';
  String get selectedCategory => _selectedCategory;

  /// Category (the English name the filter matches on) -> the name in the
  /// app's language, from the backend's display_category.
  final Map<String, String> _categoryLabels = {};
  String categoryLabel(String category) => _categoryLabels[category] ?? category;

  /// The group an activity is filtered by. Older servers have no `category`;
  /// their activity name was the group.
  static String categoryOf(dynamic workout) =>
      (workout['category'] ?? workout['name'])?.toString() ?? 'Other';

  /// [categoryOf] in the app's language.
  static String categoryLabelOf(dynamic workout) {
    final label = workout['display_category'] ?? workout['display_name'];
    return label is String && label.isNotEmpty ? label : categoryOf(workout);
  }

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  Future<void> fetchWorkouts() async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final workouts = await _apiService.getExercices();

      // Extract unique categories from workouts
      final Set<String> categorySet = {'All'};
      _categoryLabels.clear();
      for (var workout in workouts) {
        final category = categoryOf(workout);
        if (category.isNotEmpty) {
          categorySet.add(category);
          _categoryLabels.putIfAbsent(category, () => categoryLabelOf(workout));
        }
      }

      _allWorkouts = workouts;
      _categories = categorySet.toList();
      _applyFilters();
      _isLoading = false;
      notifyListeners();
    } catch (error) {
      _errorMessage = friendlyError(error);
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshWorkouts() async {
    await fetchWorkouts();
  }

  void _applyFilters() {
    List<dynamic> temp = [];
    // Filter by category first
    if (_selectedCategory == 'All') {
      temp = _allWorkouts;
    } else {
      temp =
          _allWorkouts.where((workout) {
            return categoryOf(workout).toLowerCase() ==
                _selectedCategory.toLowerCase();
          }).toList();
    }
    // Then filter by search query if any
    if (_searchQuery.isNotEmpty) {
      temp =
          temp.where((workout) {
            final name = workout['name']?.toString().toLowerCase() ?? '';
            final description =
                workout['description']?.toString().toLowerCase() ?? '';
            final displayName =
                workout['display_name']?.toString().toLowerCase() ?? '';
            return name.contains(_searchQuery.toLowerCase()) ||
                description.contains(_searchQuery.toLowerCase()) ||
                displayName.contains(_searchQuery.toLowerCase());
          }).toList();
      // Names that start with the search come first: "course" lists
      // "Course à pied" before "Cyclisme, course".
      final q = _searchQuery.toLowerCase().trim();
      int rank(dynamic workout) {
        final shown = (workout['display_name'] ?? workout['name'])?.toString().toLowerCase() ?? '';
        if (shown.startsWith(q)) return 0;
        if (RegExp('(^|[^\\p{L}])${RegExp.escape(q)}', unicode: true).hasMatch(shown)) return 1;
        if (shown.contains(q)) return 2;
        return 3;
      }
      final ranks = {for (final w in temp) w: rank(w)};
      final order = {for (var i = 0; i < temp.length; i++) temp[i]: i};
      temp.sort((a, b) {
        final byRank = ranks[a]!.compareTo(ranks[b]!);
        return byRank != 0 ? byRank : order[a]!.compareTo(order[b]!);
      });
    }
    _filteredWorkouts = temp;
  }

  // Update category filter and re-filter workouts
  void updateCategory(String category) {
    _selectedCategory = category;
    _applyFilters();
    notifyListeners();
  }

  // Update search query and re-filter workouts
  void updateSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }
}
