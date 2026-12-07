import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// [value] in the app's language: "1.8" in English, "1,8" in French.
/// Whole numbers drop the decimals ("120", not "120.0").
String formatNumber(BuildContext context, num value, {int maxDecimals = 1}) {
  final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'en';
  final format = NumberFormat.decimalPattern(locale)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = maxDecimals;
  return format.format(value);
}

/// "1.8 g" / "1,8 g".
String formatGrams(BuildContext context, num value) => '${formatNumber(context, value)} g';
