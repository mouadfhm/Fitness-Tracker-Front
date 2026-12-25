import 'package:flutter/material.dart';
import 'foods_screen.dart';
import 'health_consent_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'workout_root_screen.dart';
import 'widgets/bottom_nav_bar.dart';
import '../services/ads_service.dart';
import '../services/api_service.dart';
import '../utils/add_banner.dart';

/// Holds the four bottom-nav tabs and keeps each one alive while another is
/// showing, so switching back lands where you left it (scroll position,
/// selected week, search text). This is how iOS tab bars behave; replacing
/// the route on every tap rebuilt the tab from scratch.
///
/// The shell draws the one [CustomBottomNavBar] under all tabs, so its
/// selection animates from tab to tab; the bar asks [MainShellScope] to
/// switch instead of pushing a route.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;

  /// Tabs are built the first time they are opened, not all at start-up, so
  /// launching the app doesn't fire every tab's network calls at once.
  late Set<int> _opened = {widget.initialIndex};

  /// Bumped when the app language changes, so every tab is rebuilt and
  /// reloads its data: food, activity and exercise names come from the
  /// server in the language of the request.
  int _generation = 0;
  String? _languageCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFirstFrame());
  }

  /// Ads (and the ads consent message where one is required) start only once
  /// the person is in the app, never over the intro or sign-in screens, and
  /// after the health data question, so two questions never overlap.
  Future<void> _afterFirstFrame() async {
    await _askHealthConsentIfNeeded();
    if (mounted) AdsService.start();
  }

  /// Accounts made before the sign-up form asked for consent are asked once.
  Future<void> _askHealthConsentIfNeeded() async {
    try {
      final profile = await ApiService().getProfile();
      if (!mounted || !needsHealthConsent(profile)) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => HealthConsentScreen(userId: profile['id']),
        ),
      );
    } catch (e) {
      // Offline, or the session ended: asked again next time.
      debugPrint('Health consent check skipped: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = Localizations.localeOf(context).languageCode;
    if (_languageCode != null && _languageCode != code) {
      _generation++;
      _opened = {_index};
    }
    _languageCode = code;
  }

  void _select(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _opened.add(index);
    });
  }

  static Widget _buildTab(int index) {
    switch (index) {
      case 1:
        return const WorkoutRootScreen();
      case 2:
        return const FoodsScreen();
      case 3:
        return const ProfileScreen();
      default:
        return const HomeScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MainShellScope(
      currentIndex: _index,
      select: _select,
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < 4; i++)
              _opened.contains(i)
                  // Hidden tabs keep their state but stop animating.
                  ? TickerMode(
                      key: ValueKey('$i-$_generation'),
                      enabled: i == _index,
                      child: _buildTab(i),
                    )
                  : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // One banner for the Today, Workouts and Foods tabs, kept alive
            // across tab switches. Me (profile and settings) stays ad-free.
            Offstage(offstage: _index == 3, child: const AdBannerWidget()),
            CustomBottomNavBar(currentIndex: _index),
          ],
        ),
      ),
    );
  }
}

class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.currentIndex,
    required this.select,
    required super.child,
  });

  final int currentIndex;
  final ValueChanged<int> select;

  /// The enclosing shell, or null for a tab screen shown on its own (tests,
  /// or a route pushed outside the shell).
  static MainShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MainShellScope>();

  @override
  bool updateShouldNotify(MainShellScope oldWidget) =>
      currentIndex != oldWidget.currentIndex;
}
