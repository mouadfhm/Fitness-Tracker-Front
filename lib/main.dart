// lib/main.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'l10n/app_localizations.dart';
import 'providers/theme_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/food_provider.dart';
import 'providers/exercise_provider.dart';
import 'providers/achievement_provider.dart';
import 'screens/intro_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
// import 'screens/splash_screen.dart';
import 'services/token_service.dart';
import 'services/navigation_service.dart';
import 'services/api_service.dart';
import 'services/locale_service.dart';
import 'services/firebase_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'utils/ad_config.dart';
import 'utils/app_theme.dart';

/// Every HTTP call in the app goes through [LocaleHeaderClient], so the
/// backend answers in the app's language.
Future<void> main() => http.runWithClient(_main, LocaleHeaderClient.new);

Future<void> _main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AdConfig.enabled) {
    try {
      await MobileAds.instance.initialize();
    } catch (_) {}
  }
  await dotenv.load(
    fileName: kReleaseMode ? ".env.production" : ".env.development",
  );
  // Firebase needs a native config file per platform. If one is missing
  // (e.g. no GoogleService-Info.plist yet on iOS) the app must still start;
  // it just won't get push notifications.
  var firebaseReady = false;
  try {
    await initializeFirebase();
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase init failed, push notifications disabled: $e');
  }
  final token = await TokenService.getToken();
  final showIntro = token == null && await IntroScreen.shouldShow();
  if (token != null && firebaseReady) {
    setupFCM(ApiService());
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()..fetchProfile()),
        ChangeNotifierProvider(create: (_) => FoodProvider()),
        ChangeNotifierProvider(create: (_) => ExercisesProvider()),
        ChangeNotifierProvider(create: (_) => AchievementsProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ],
      child: MyApp(isLoggedIn: token != null, showIntro: showIntro),
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;

  /// First launch while logged out: open on the intro instead of the login.
  final bool showIntro;

  const MyApp({super.key, required this.isLoggedIn, this.showIntro = false});

  @override
  Widget build(BuildContext context) {
    // Use the ThemeProvider from Provider to get the current theme mode
    final themeProvider = Provider.of<ThemeProvider>(context);
    final localeProvider = Provider.of<LocaleProvider>(context);

    return MaterialApp(
      navigatorKey: NavigationService.navigatorKey,
      title: 'Fitness Tracker: Meals & Gym',
      debugShowCheckedModeBanner: false,
      locale: localeProvider.locale,
      supportedLocales: LocaleProvider.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeProvider.themeMode,
      // Keep the language used by code without a BuildContext (labels, error
      // messages) in step with the one actually on screen, including when
      // the app follows the phone's language.
      builder: (context, child) {
        LocaleService.languageCode = Localizations.localeOf(context).languageCode;
        return child!;
      },
      routes: {
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const MainShell(),
        '/workouts': (_) => const MainShell(initialIndex: 1),
        '/foods': (_) => const MainShell(initialIndex: 2),
        '/profile': (_) => const MainShell(initialIndex: 3),
      },
      // home: SplashScreen(
      //   nextScreen: isLoggedIn ? const HomeScreen() : const LoginScreen(),
      // ),
      home: isLoggedIn
          ? const MainShell()
          : showIntro
              ? const IntroScreen()
              : const LoginScreen(),
    );
  }
}
