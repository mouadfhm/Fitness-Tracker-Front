import 'package:fitness_tracker_app/services/api_service.dart';
import 'package:flutter/material.dart';
import '../utils/number_format.dart';
import '../utils/adaptive.dart';
import '../utils/labels.dart';
import '../utils/friendly_error.dart';
import '../utils/l10n.dart';
import '../l10n/app_localizations.dart';

class MealDetailScreen extends StatefulWidget {
  final String mealTime;
  final List<dynamic> foods;
  final Function(List<dynamic>)? onFoodsUpdated;

  const MealDetailScreen({
    super.key,
    required this.mealTime,
    required this.foods,
    this.onFoodsUpdated,
  });

  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> {
  late List<dynamic> _foods;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _foods = List.from(widget.foods);
  }

  void _deleteFood(int index) async {
    final pivot = _foods[index]['pivot'];
    final mealId = pivot['meal_id'];
    // A repeated meal is logged as one meal holding several foods, so only
    // this food's entry goes. A meal with one food (how single foods are
    // logged) is deleted whole, which works on older servers too.
    final sharesMeal = _foods.where((f) => f['pivot']['meal_id'] == mealId).length > 1;
    if (sharesMeal && pivot['id'] != null) {
      await _apiService.removeFoodEntry(mealId, pivot['id']);
    } else {
      await _apiService.removeFoodFromMeal(mealId);
    }

    setState(() {
      _foods.removeAt(index);
    });

    // Notify parent about the update
    if (widget.onFoodsUpdated != null) {
      widget.onFoodsUpdated!(_foods);
    }

    // Check if no foods left
    if (_foods.isEmpty && mounted) {
      // Return to previous screen if no foods left
      Navigator.of(context).pop();
    }
  }

  /// Changes the grams of one logged food. The new amount is written into
  /// the same food map the previous screen holds, so it shows there too.
  Future<void> _editQuantity(int index) async {
    final food = _foods[index];
    final pivot = food['pivot'];
    final entryId = pivot['id'];
    if (entryId == null) return;
    final quantity = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _QuantitySheet(
        foodName: localizedName(food),
        initial: (pivot['quantity'] as num).toDouble(),
      ),
    );
    if (quantity == null || !mounted) return;
    try {
      await _apiService.updateFoodEntry(
        (pivot['meal_id'] as num).toInt(),
        (entryId as num).toInt(),
        quantity,
      );
      if (!mounted) return;
      setState(() => pivot['quantity'] = quantity);
      widget.onFoodsUpdated?.call(_foods);
    } catch (e) {
      if (!mounted) return;
      final colorScheme = Theme.of(context).colorScheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.mealDetailUpdateFailed(friendlyError(e)),
            style: TextStyle(color: colorScheme.onError),
          ),
          backgroundColor: colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    // Calculate total nutritional values
    final totalCalories = _foods.fold(0.0, (sum, food) {
      final quantity = (food['pivot']['quantity'] as num).toDouble();
      return sum + ((food['calories'] as num).toDouble() * quantity / 100);
    });

    final totalProtein = _foods.fold(0.0, (sum, food) {
      final quantity = (food['pivot']['quantity'] as num).toDouble();
      return sum + ((food['protein'] as num).toDouble() * quantity / 100);
    });

    final totalFat = _foods.fold(0.0, (sum, food) {
      final quantity = (food['pivot']['quantity'] as num).toDouble();
      return sum + ((food['fats'] as num).toDouble() * quantity / 100);
    });

    final totalCarbs = _foods.fold(0.0, (sum, food) {
      final quantity = (food['pivot']['quantity'] as num).toDouble();
      return sum + ((food['carbs'] as num).toDouble() * quantity / 100);
    });

    // Optimized colors that work well in both light and dark mode
    final redColor = isDark ? Colors.red.shade300 : Colors.red;
    final blueColor = isDark ? Colors.blue.shade300 : Colors.blue;
    final greenColor = isDark ? Colors.green.shade300 : Colors.green;
    final orangeColor = isDark ? Colors.orange.shade300 : Colors.orange;
    final purpleColor = isDark ? Colors.purple.shade300 : Colors.purple;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          l10n.mealDetailTitle(mealTimeLabel(widget.mealTime)),
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
        foregroundColor: theme.colorScheme.onSurface,
      ),
      body: Column(
        children: [
          // Meal Summary Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border:
                  isDark
                      ? Border.all(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
                        width: 1,
                      )
                      : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _nutritionSummaryItem(
                  Icons.local_fire_department,
                  l10n.homeMacroCalories,
                  '${totalCalories.round()}',
                  redColor,
                ),
                _nutritionSummaryItem(
                  Icons.fitness_center,
                  l10n.homeMacroProtein,
                  formatGrams(context, totalProtein),
                  blueColor,
                ),
                _nutritionSummaryItem(
                  Icons.grain,
                  l10n.homeMacroCarbs,
                  formatGrams(context, totalCarbs),
                  greenColor,
                ),
                _nutritionSummaryItem(
                  Icons.water_drop,
                  l10n.homeMacroFat,
                  formatGrams(context, totalFat),
                  orangeColor,
                ),
              ],
            ),
          ),

          // Food List
          Expanded(
            child:
                _foods.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.no_food,
                            size: 64,
                            color: theme.disabledColor,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.mealDetailNoFoods,
                            style: TextStyle(
                              fontSize: 18,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _foods.length,
                      itemBuilder: (context, index) {
                        final food = _foods[index];
                        final quantity =
                            (food['pivot']['quantity'] as num).toDouble();
                        final foodCalories =
                            (food['calories'] as num).toDouble() *
                            quantity /
                            100;
                        final foodProtein =
                            (food['protein'] as num).toDouble() *
                            quantity /
                            100;
                        final foodFat =
                            (food['fats'] as num).toDouble() * quantity / 100;
                        final foodCarbs =
                            (food['carbs'] as num).toDouble() * quantity / 100;

                        return Dismissible(
                          key: Key(food['id'].toString() + index.toString()),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.error,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.delete,
                              color: theme.colorScheme.onError,
                            ),
                          ),
                          confirmDismiss: (direction) async {
                            return await showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog.adaptive(
                                  backgroundColor: theme.colorScheme.surface,
                                  title: Text(
                                    l10n.mealDetailRemoveFoodTitle,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  content: Text(
                                    l10n.mealDetailRemoveFoodConfirm(localizedName(food)),
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  actions: [
                                    AdaptiveDialogAction(
                                      onPressed:
                                          () =>
                                              Navigator.of(context).pop(false),
                                      child: Text(
                                        l10n.cancel,
                                        style: TextStyle(
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    AdaptiveDialogAction(isDestructive: true,
                                      onPressed:
                                          () => Navigator.of(context).pop(true),
                                      child: Text(
                                        l10n.mealDetailRemoveAction,
                                        style: TextStyle(color: redColor),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                          onDismissed: (direction) {
                            _deleteFood(index);
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  isDark
                                      ? Border.all(
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.08),
                                        width: 1,
                                      )
                                      : null,
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(12),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      localizedName(food),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurface,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                  if (food['pivot']['id'] != null)
                                    IconButton(
                                      key: Key('edit_quantity_$index'),
                                      tooltip: l10n.mealDetailEditTooltip,
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        color: theme.colorScheme.onSurfaceVariant,
                                        size: 22,
                                      ),
                                      onPressed: () => _editQuantity(index),
                                    ),
                                  IconButton(
                                    tooltip: l10n.mealDetailRemoveFoodTooltip,
                                    icon: Icon(
                                      Icons.delete,
                                      color: redColor.withValues(alpha: 0.8),
                                      size: 22,
                                    ),
                                    onPressed: () async {
                                      final confirmed = await showDialog(
                                        context: context,
                                        builder: (BuildContext context) {
                                          return AlertDialog.adaptive(
                                            backgroundColor:
                                                theme.colorScheme.surface,
                                            title: Text(
                                              l10n.mealDetailRemoveFoodTitle,
                                              style: TextStyle(
                                                color:
                                                    theme.colorScheme.onSurface,
                                              ),
                                            ),
                                            content: Text(
                                              l10n.mealDetailRemoveFoodConfirm(localizedName(food)),
                                              style: TextStyle(
                                                color:
                                                    theme.colorScheme.onSurface,
                                              ),
                                            ),
                                            actions: [
                                              AdaptiveDialogAction(
                                                onPressed:
                                                    () => Navigator.of(
                                                      context,
                                                    ).pop(false),
                                                child: Text(
                                                  l10n.cancel,
                                                  style: TextStyle(
                                                    color:
                                                        isDark
                                                            ? Colors
                                                                .grey
                                                                .shade300
                                                            : Colors
                                                                .grey
                                                                .shade800,
                                                  ),
                                                ),
                                              ),
                                              AdaptiveDialogAction(isDestructive: true,
                                                onPressed:
                                                    () => Navigator.of(
                                                      context,
                                                    ).pop(true),
                                                child: Text(
                                                  l10n.mealDetailRemoveAction,
                                                  style: TextStyle(
                                                    color: redColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      );

                                      if (confirmed == true) {
                                        _deleteFood(index);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 8),
                                  Divider(
                                    color: theme.dividerColor.withValues(alpha: 
                                      isDark ? 0.2 : 0.1,
                                    ),
                                    thickness: 1,
                                  ),
                                  const SizedBox(height: 4),
                                  _nutritionDetailRow(
                                    Icons.local_fire_department,
                                    l10n.homeMacroCalories,
                                    "${foodCalories.round()} kcal",
                                    redColor,
                                  ),
                                  _nutritionDetailRow(
                                    Icons.fitness_center,
                                    l10n.homeMacroProtein,
                                    formatGrams(context, foodProtein),
                                    blueColor,
                                  ),
                                  _nutritionDetailRow(
                                    Icons.grain,
                                    l10n.homeMacroCarbs,
                                    formatGrams(context, foodCarbs),
                                    greenColor,
                                  ),
                                  _nutritionDetailRow(
                                    Icons.water_drop,
                                    l10n.homeMacroFat,
                                    formatGrams(context, foodFat),
                                    orangeColor,
                                  ),
                                  _nutritionDetailRow(
                                    Icons.scale,
                                    l10n.mealDetailQuantityLabel,
                                    formatGrams(context, quantity),
                                    purpleColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _nutritionSummaryItem(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.3 : 0.2),
            borderRadius: BorderRadius.circular(12),
            border:
                isDark
                    ? Border.all(color: color.withValues(alpha: 0.5), width: 1)
                    : null,
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 16,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _nutritionDetailRow(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.2 : 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 8),
          Text(
            "$label: ",
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for a new amount in grams; pops with it, or with nothing on cancel.
/// A bottom sheet rather than a dialog: the iOS-style dialog has no Material
/// ancestor for a text field.
class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({required this.foodName, required this.initial});

  final String foodName;
  final double initial;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  late final TextEditingController _controller;
  String? _error;

  /// The same range the server accepts for one food in a meal.
  static const double _min = 1;
  static const double _max = 5000;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _controller = TextEditingController(
      text: initial == initial.roundToDouble() ? initial.toInt().toString() : initial.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    // "12,5" as typed on a French keyboard, or "12.5".
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (value == null || value < _min || value > _max) {
      setState(() => _error = AppLocalizations.of(context)!.mealDetailGramsRange);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.foodName,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('quantity_field'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: l10n.mealDetailQuantityLabel,
              suffixText: 'g',
              errorText: _error,
              errorMaxLines: 2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(l10n.mealDetailSaveAmount, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
