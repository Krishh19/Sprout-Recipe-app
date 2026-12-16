import 'services/kitchen_ai.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:variable_blur/variable_blur.dart';

import 'core/supabase_client.dart';
import 'repositories/recipe_repository.dart';
import 'core/tutorial/tutorial_manager.dart';
import 'core/tutorial/tutorial_storage.dart';
import 'design/colors.dart';
import 'design/theme.dart';
import 'design/motion.dart';
import 'features/main_shell_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/startup/sprout_splash_screen.dart';
import 'providers/app_providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Bound image texture memory to curb gralloc & RGBA GC churn on high-DPI displays
  PaintingBinding.instance.imageCache.maximumSizeBytes = 80 << 20; // 80 MB
  PaintingBinding.instance.imageCache.maximumSize = 150;

  // Modern edge-to-edge system UI styling (Android 14/15/16 & iOS)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  runApp(const _SproutBootstrap());
}

class _SproutBootstrap extends StatefulWidget {
  const _SproutBootstrap();

  @override
  State<_SproutBootstrap> createState() => _SproutBootstrapState();
}

class _SproutBootstrapState extends State<_SproutBootstrap> {
  late Future<SharedPreferences> _startup = _load();

  Future<SharedPreferences> _load() async {
    unawaited(KitchenAi.clearLegacyAccess());
    // Browsing and AI are independent of optional account sync.
    if (const bool.fromEnvironment('SPROUT_CLOUD_SYNC')) {
      unawaited(
        SupabaseService.initialize().then(
          (_) => SupabaseService.signInAnonymouslyIfNeeded(),
        ),
      );
    }
    final prefs = await SharedPreferences.getInstance();

    final dark = switch (prefs.getString(ThemeModeNotifier.keyThemeMode)) {
      'dark' => true,
      'light' => false,
      _ =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    SproutColors.setDarkMode(dark);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(VariableBlur.precacheShaders().catchError((_) {}));
    });
    return prefs;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SharedPreferences>(
    future: _startup,
    builder: (context, snapshot) {
      final prefs = snapshot.data;
      if (prefs == null) {
        return MaterialApp(
          title: 'Sprout',
          debugShowCheckedModeBanner: false,
          theme: SproutTheme.lightTheme,
          darkTheme: SproutTheme.darkTheme,
          home: SproutSplashScreen(
            onRetry: snapshot.hasError
                ? () => setState(() => _startup = _load())
                : null,
          ),
        );
      }
      return ProviderScope(
        overrides: [
          recipeRepositoryProvider.overrideWith(
            (ref) => RecipeRepository.bundled(),
          ),
          tutorialStorageProvider.overrideWithValue(TutorialStorage(prefs)),
        ],
        child: SproutApp(
          hasCompletedOnboarding:
              prefs.getBool('sprout_has_completed_onboarding') ?? false,
        ),
      );
    },
  );
}

class SproutApp extends ConsumerStatefulWidget {
  final bool hasCompletedOnboarding;

  const SproutApp({super.key, required this.hasCompletedOnboarding});

  @override
  ConsumerState<SproutApp> createState() => _SproutAppState();
}

class _SproutAppState extends ConsumerState<SproutApp>
    with WidgetsBindingObserver {
  late bool _showMainApp;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showMainApp = widget.hasCompletedOnboarding;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    final themeMode = ref.read(themeModeProvider);
    if (themeMode == ThemeMode.system && mounted) {
      final isDark =
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
      SproutColors.setDarkMode(isDark);
      setState(() {});
    }
  }

  void _onOnboardingComplete() {
    setState(() {
      _showMainApp = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Sprout',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: SproutTheme.lightTheme,
      darkTheme: SproutTheme.darkTheme,
      builder: (context, child) {
        // Keep SproutColors dynamically synchronized with the resolved brightness
        final themeMode = ref.watch(themeModeProvider);
        final platformDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        final isDark =
            themeMode == ThemeMode.dark ||
            (themeMode == ThemeMode.system && platformDark);
        SproutColors.setDarkMode(isDark);

        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarDividerColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        );

        SystemChrome.setSystemUIOverlayStyle(overlayStyle);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child!,
        );
      },
      home: Builder(
        builder: (context) => AnimatedSwitcher(
          duration: SproutMotion.scaled(context, SproutMotion.medium),
          switchInCurve: SproutMotion.emphasized,
          child: _showMainApp
              ? const MainShellScreen(key: ValueKey('sprout_main_shell'))
              : OnboardingScreen(
                  key: const ValueKey('sprout_onboarding'),
                  onComplete: _onOnboardingComplete,
                ),
        ),
      ),
    );
  }
}
