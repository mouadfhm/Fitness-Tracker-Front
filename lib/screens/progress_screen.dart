// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../utils/adaptive.dart';
import '../utils/friendly_error.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';
import 'package:intl/intl.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  _ProgressScreenState createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  // Plain-language reason the log failed to load; the full sentence is
  // built in the current language when shown.
  String? _errorMessage;
  List<dynamic> _progressEntries = [];

  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchProgress();
  }

  Future<void> _fetchProgress() async {
    try {
      final data = await _apiService.getProgress();
      if (mounted) {
        setState(() {
          _progressEntries = data;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = friendlyError(error);
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _addProgress() async {
    final l10n = AppLocalizations.of(context)!;
    final date = _dateController.text.trim();
    final weightText = _weightController.text.trim();

    if (date.isEmpty || weightText.isEmpty) {
      _showSnackBar(l10n.progressFillAllFields);
      return;
    }

    // "72,5" from a French keyboard too. The range is the server's.
    final weight = double.tryParse(weightText.replaceAll(',', '.'));
    if (weight == null || weight < 20 || weight > 400) {
      _showSnackBar(l10n.progressInvalidWeight);
      return;
    }

    try {
      await _apiService.addProgress(date, weight);
      _dateController.clear();
      _weightController.clear();
      await _fetchProgress();
      _showSnackBar(l10n.progressAddedSuccess);
    } catch (error) {
      _showSnackBar(l10n.progressSaveError(friendlyError(error)));
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.secondary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  List<Map<String, dynamic>> _sortedEntries() {
    final sorted = List<Map<String, dynamic>>.from(_progressEntries)
      ..sort((a, b) => a['date'].compareTo(b['date']));
    return sorted;
  }

  List<FlSpot> _generateSpots(List<Map<String, dynamic>> sorted) {
    return sorted.asMap().entries.map((entry) {
      final index = entry.key;
      final value = entry.value;
      return FlSpot(index.toDouble(), (value['weight'] as num).toDouble());
    }).toList();
  }

  Widget _buildLineChart() {
    final sorted = _sortedEntries();
    final spots = _generateSpots(sorted);
    final colorScheme = Theme.of(context).colorScheme;
    final textColor = colorScheme.onSurfaceVariant;
    final gridColor = colorScheme.outlineVariant;
    final l10n = AppLocalizations.of(context)!;

    if (spots.isEmpty) {
      return Center(
        child: Text(
          l10n.progressNoDataAvailable,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return LineChart(
      LineChartData(
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final entry = sorted[spot.spotIndex];
                return LineTooltipItem(
                  l10n.progressTooltip(
                      '${entry['date']}', '${entry['weight']}'),
                  TextStyle(color: Theme.of(context).colorScheme.onSurface),
                );
              }).toList();
            },
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine:
              (_) => FlLine(color: gridColor, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              // About five dates across, so they don't run into each other
              // once there are more than a handful of entries.
              interval: (sorted.length / 5).ceilToDouble().clamp(1, double.infinity),
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < sorted.length) {
                  final date = sorted[index]['date'];
                  final parts = date.split('-');
                  // Day first in French (31/12), month first in English (12/31).
                  final dayFirst =
                      Localizations.localeOf(context).languageCode == 'fr';
                  final formattedDate = parts.length == 3
                      ? (dayFirst
                          ? "${parts[2]}/${parts[1]}"
                          : "${parts[1]}/${parts[2]}")
                      : date;
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      formattedDate,
                      style: TextStyle(fontSize: 12, color: textColor),
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: 1,
              getTitlesWidget:
                  (value, meta) => Text(
                    value.toStringAsFixed(0),
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
            ),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.primaryContainer,
              ],
            ),
            barWidth: 4,
            dotData: FlDotData(
              show: true,
              getDotPainter:
                  (spot, percent, barData, index) => FlDotCirclePainter(
                    color: Theme.of(context).colorScheme.primary,
                    strokeColor: Theme.of(context).colorScheme.surface,
                    strokeWidth: 2,
                    radius: 5,
                  ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
        minX: 0,
        maxX: spots.length.toDouble() - 1,
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
    );
  }

  @override
  void dispose() {
    _dateController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.progressTitle,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body:
          _isLoading
              ? Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              )
              : _errorMessage != null
              ? Center(
                child: Text(
                  l10n.progressLoadError(_errorMessage!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
              : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProgressEntryForm(),
                      const SizedBox(height: 20),
                      _buildProgressChart(),
                    ],
                  ),
                ),
              ),
    );
  }

  Widget _buildProgressEntryForm() {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.progressAddEntryTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _dateController,
              readOnly: true,
              onTap: () async {
                DateTime? pickedDate = await showAdaptiveDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2101),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(colorScheme: Theme.of(context).colorScheme),
                      child: child!,
                    );
                  },
                );
                if (pickedDate != null) {
                  String formattedDate = DateFormat(
                    'yyyy-MM-dd',
                  ).format(pickedDate);
                  setState(() {
                    _dateController.text = formattedDate;
                  });
                }
              },
              decoration: InputDecoration(
                labelText: l10n.progressDateLabel,
                labelStyle: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.8),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                ),
                prefixIcon: Icon(
                  Icons.calendar_today,
                  color: Theme.of(context).colorScheme.primary,
                ),
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _weightController,
              decoration: InputDecoration(
                labelText: l10n.onboardingWeightLabel,
                labelStyle: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.8),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                ),
                prefixIcon: Icon(
                  Icons.monitor_weight,
                  color: Theme.of(context).colorScheme.primary,
                ),
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              ),
              keyboardType: TextInputType.number,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                elevation: 0,
              ),
              onPressed: _addProgress,
              child: Text(
                l10n.progressAddYourProgress,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressChart() {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.progressChartTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(height: 250, child: _buildLineChart()),
          ],
        ),
      ),
    );
  }
}
