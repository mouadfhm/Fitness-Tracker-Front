import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Three pages shown once, before the first login, on what sets the app
/// apart: workout stories, French and English names, and quick meal logging.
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
        art: const _StoryArt(),
        title: l10n.introStoryTitle,
        body: l10n.introStoryBody,
      ),
      _IntroPage(
        art: const _LanguageArt(),
        title: l10n.introLanguageTitle,
        body: l10n.introLanguageBody,
      ),
      _IntroPage(
        art: const _MealArt(),
        title: l10n.introMealsTitle,
        body: l10n.introMealsBody,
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
                  // Scaled down on short screens so the text always fits.
                  SizedBox(
                    height: (constraints.maxHeight * 0.5).clamp(140.0, 320.0),
                    child: FittedBox(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: art,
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

/// A small story card: dark photo-like gradient with big stats, the way an
/// exported story looks.
class _StoryArt extends StatelessWidget {
  const _StoryArt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    const condensed = 'BarlowCondensed';
    Widget stat(String value, String unit) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: condensed,
              fontWeight: FontWeight.w900,
              fontSize: 34,
              height: 1,
              color: Colors.white,
            ),
          ),
        ),
        Text(
          unit,
          style: const TextStyle(
            fontFamily: condensed,
            fontWeight: FontWeight.w500,
            fontSize: 13,
            letterSpacing: 1.2,
            color: Colors.white70,
          ),
        ),
      ],
    );

    return Transform.rotate(
      angle: -0.05,
      child: Container(
        width: 165,
        height: 293,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF3A4B5C), Color(0xFF151A22), Color(0xFF0B0D10)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 24,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.photo_camera_outlined,
              color: Colors.white38,
              size: 20,
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.introMockStoryTitle.toUpperCase(),
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: condensed,
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  height: 1,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(height: 3, width: 36, color: const Color(0xFFFC333A)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: stat('52', 'MIN')),
                Expanded(child: stat('340', 'KCAL')),
              ],
            ),
            const SizedBox(height: 10),
            stat('18', 'SETS'),
          ],
        ),
      ),
    );
  }
}

/// Two search results for the same food, one per language.
class _LanguageArt extends StatelessWidget {
  const _LanguageArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget row(String flag, String query, String result, String kcal) => Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                flag,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.search,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        query,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    result,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              kcal,
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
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
          row('FR', 'pomme', 'Pomme crue avec la peau', '52 kcal'),
          row('EN', 'apple', 'Apple, raw, with skin', '52 kcal'),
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
