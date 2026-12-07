import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Three pages shown once, before the first login, on the app's main jobs:
/// the daily calorie goal, logging meals, and tracking workouts.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  /// Set once the user leaves the intro, whichever way.
  static const seenKey = 'intro_seen';

  /// Whether the intro should open the app (not seen yet).
  static Future<bool> shouldShow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return !(prefs.getBool(seenKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static const _pageCount = 3;
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool register}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(IntroScreen.seenKey, true);
    } catch (_) {}
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (register) {
      navigator.push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
    }
  }

  void _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final last = _page == _pageCount - 1;

    final pages = [
      _IntroPage(
        art: const _GoalArt(),
        title: l10n.introGoalTitle,
        body: l10n.introGoalBody,
      ),
      _IntroPage(
        art: const _MealArt(),
        title: l10n.introMealsTitle,
        body: l10n.introMealsBody,
      ),
      _IntroPage(
        art: const _WorkoutArt(),
        title: l10n.introWorkoutsTitle,
        body: l10n.introWorkoutsBody,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: TextButton(
                  key: const ValueKey('intro-skip'),
                  onPressed: () => _finish(register: false),
                  child: Text(l10n.introSkip),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (page) => setState(() => _page = page),
                children: pages,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pageCount; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color:
                          i == _page ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('intro-next'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: last ? () => _finish(register: true) : _next,
                  child: Text(last ? l10n.introGetStarted : l10n.introNext),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextButton(
                onPressed: () => _finish(register: false),
                child: Text(l10n.introHaveAccount),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.art,
    required this.title,
    required this.body,
  });

  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder:
          (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Scaled down on short screens and with large text, and
                  // left out at very large text sizes, so the words always
                  // fit above the page dots (at 200% the last line used to
                  // sit under them). The art is a picture: its own text
                  // doesn't follow the text size.
                  if (MediaQuery.textScalerOf(context).scale(1) < 1.6)
                    SizedBox(
                      height: (constraints.maxHeight *
                              0.5 /
                              MediaQuery.textScalerOf(context).scale(1))
                          .clamp(96.0, 320.0),
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: MediaQuery.withNoTextScaling(child: art),
                        ),
                      ),
                    ),
                  const SizedBox(height: 28),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// The Today ring: calories left, with the three macro bars.
class _GoalArt extends StatelessWidget {
  const _GoalArt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    Widget bar(String label, double value, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: value,
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );

    return SizedBox(
      width: 300,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: 0.62,
                        strokeWidth: 12,
                        strokeCap: StrokeCap.round,
                        color: scheme.primary,
                        backgroundColor: scheme.primaryContainer,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '1 240',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          l10n.introMockKcalLeft,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              bar(l10n.homeMacroProtein, 0.55, Colors.blue.shade700),
              bar(l10n.homeMacroCarbs, 0.4, Colors.green.shade700),
              bar(l10n.homeMacroFat, 0.3, Colors.orange.shade700),
            ],
          ),
        ),
      ),
    );
  }
}

/// A week plan: three planned workouts, the first one done.
class _WorkoutArt extends StatelessWidget {
  const _WorkoutArt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();
    // Monday, Wednesday and Friday of any week, named in the app's language.
    String day(int weekday) =>
        DateFormat.E(locale).format(DateTime(2024, 1, weekday));
    Widget row(int weekday, IconData icon, String name, bool done) => Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(
                day(weekday),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? scheme.primary : scheme.outlineVariant,
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row(1, Icons.fitness_center, l10n.introMockWorkoutPush, true),
          row(3, Icons.directions_run, l10n.introMockWorkoutRun, false),
          row(5, Icons.fitness_center, l10n.introMockWorkoutLegs, false),
        ],
      ),
    );
  }
}

/// A past meal card with its "repeat today" action.
class _MealArt extends StatelessWidget {
  const _MealArt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    Widget food(IconData emoji, String grams) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(emoji, size: 22, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(grams, style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );

    return SizedBox(
      width: 300,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.introMockBreakfast,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 10),
              food(Icons.breakfast_dining_outlined, '60 g'),
              food(Icons.egg_alt_outlined, '120 g'),
              food(Icons.local_cafe_outlined, '200 g'),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: null,
                  style: FilledButton.styleFrom(
                    disabledBackgroundColor: scheme.primaryContainer,
                    disabledForegroundColor: scheme.onPrimaryContainer,
                  ),
                  icon: const Icon(Icons.replay),
                  label: Text(l10n.introMockRepeat),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
