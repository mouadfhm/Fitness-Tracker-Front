import 'package:fitness_tracker_app/models/food.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'food_details_screen.dart';
import '../l10n/app_localizations.dart';

class NewFoodScreen extends StatefulWidget {
  const NewFoodScreen({super.key});

  @override
  State<NewFoodScreen> createState() => _NewFoodScreenState();
}

class _NewFoodScreenState extends State<NewFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _fatsController = TextEditingController();

  bool _isLoading = false;
  bool _addFailed = false;
  final _apiService = ApiService();

  void _addFood() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _addFailed = false;
    });

    try {
      var food = await _apiService.addFood(
        _nameController.text.trim(),
        double.parse(_caloriesController.text.trim()),
        double.parse(_proteinController.text.trim()),
        double.parse(_carbsController.text.trim()),
        double.parse(_fatsController.text.trim()),
      );
      food = food['food'];
      final foodModel = Food.fromJson(food);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FoodDetailsScreen(food: foodModel),
        ),
      );

      _formKey.currentState!.reset();
    } catch (error) {
      setState(() {
        _addFailed = true;
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// [max] is per 100 g, the same limits as the server: pure fat is about
  /// 900 kcal, and 100 g of food can't hold more than 100 g of one nutrient.
  Widget _buildNutritionField({
    required TextEditingController controller,
    required String labelText,
    required String unit,
    required IconData icon,
    required Color color,
    required int max,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: colorScheme.primary.withValues(alpha: 0.15)),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        style: TextStyle(color: colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
          hintText: '0 $unit',
          hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
          prefixIcon: Icon(icon, color: color),
          suffixText: unit,
          suffixStyle: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.bold,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.transparent,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return l10n.appTextFieldRequired(labelText);
          }
          final number = double.tryParse(value);
          if (number == null || number < 0) {
            return l10n.newFoodInvalidNumber;
          }
          if (number > max) {
            return l10n.newFoodMaxPer100g('$max', unit);
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.newFoodTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Food Name Field
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.15)),
                    ),
                    child: TextFormField(
                      controller: _nameController,
                      style: TextStyle(color: colorScheme.onSurface),
                      decoration: InputDecoration(
                        labelText: l10n.newFoodNameLabel,
                        labelStyle:
                            TextStyle(color: colorScheme.onSurfaceVariant),
                        hintText: l10n.newFoodNameHint,
                        hintStyle:
                            TextStyle(color: colorScheme.onSurfaceVariant),
                        prefixIcon: Icon(Icons.restaurant,
                            color: colorScheme.primary),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.transparent,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return l10n.newFoodNameRequired;
                        }
                        return null;
                      },
                    ),
                  ),

                  // Every food is stored per 100 g, so the values are too.
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 2),
                    child: Text(
                      l10n.foodDetailsNutritionPer100g,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  // Nutrition Fields (macro colors are intentional semantic colors)
                  _buildNutritionField(
                    controller: _caloriesController,
                    labelText: l10n.homeMacroCalories,
                    unit: 'kcal',
                    icon: Icons.local_fire_department,
                    color: Colors.red.shade400,
                    max: 1000,
                  ),
                  _buildNutritionField(
                    controller: _proteinController,
                    labelText: l10n.homeMacroProtein,
                    unit: 'g',
                    icon: Icons.fitness_center,
                    color: Colors.blue.shade400,
                    max: 100,
                  ),
                  _buildNutritionField(
                    controller: _carbsController,
                    labelText: l10n.newFoodCarbohydrates,
                    unit: 'g',
                    icon: Icons.grain,
                    color: Colors.green.shade400,
                    max: 100,
                  ),
                  _buildNutritionField(
                    controller: _fatsController,
                    labelText: l10n.foodDetailsFatsLabel,
                    unit: 'g',
                    icon: Icons.water_drop,
                    color: Colors.orange.shade400,
                    max: 100,
                  ),

                  // Error Message
                  if (_addFailed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.newFoodAddFailed,
                          style: TextStyle(
                            color: colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _addFood,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: colorScheme.onPrimary,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            l10n.newFoodAddButton,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatsController.dispose();
    super.dispose();
  }
}
