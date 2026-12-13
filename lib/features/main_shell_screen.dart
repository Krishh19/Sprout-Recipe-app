import 'package:flutter/foundation.dart';

import '../services/notification_service.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:showcaseview/showcaseview.dart';

import '../core/tutorial/tutorial_manager.dart';
import '../design/colors.dart';
import '../design/components/sprout_glass_nav.dart';
import '../design/components/sprout_tab_accessory.dart';
import '../models/cooking_timer.dart';
import '../providers/app_providers.dart'
    show cookSessionProvider, shoppingListProvider;
import '../design/motion.dart';
import '../design/radii.dart';
import '../design/sprout_haptics.dart';
import '../providers/theme_provider.dart';
import 'cooking/cooking_screen.dart';
import 'home/home_screen.dart';
import 'pantry/pantry_screen.dart';
import 'shopping/shopping_list_screen.dart';
import 'profile/profile_screen.dart';
import 'saved/saved_screen.dart';
import 'scanner/scanner_screen.dart';
import 'search/search_screen.dart';

class MainShellScreen extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  final _visited = <int>{};
  final _collapsed = ValueNotifier(false);
  double _scrollTravel = 0;

  Stream<DateTime>? _clock;
  String? _pendingSearchQuery;
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  DateTime? _lastBackPressTime;
  bool _canPop = false;
  Timer? _exitTimer;

  void _resetExitState() {
    _exitTimer?.cancel();
    _exitTimer = null;
    _lastBackPressTime = null;
    if (mounted && _canPop) {
      setState(() {
        _canPop = false;
      });
    }
  }

  void _showExitToast() {
    SproutHaptics.light();
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();

    final textScaler = MediaQuery.textScalerOf(context);
    final toastWidth = (200.0 * textScaler.scale(1.0)).clamp(190.0, 320.0);

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Tap again to exit',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Karla',
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        width: toastWidth,
        backgroundColor: const Color(0xEB262626),
        elevation: 2,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const RoundedRectangleBorder(borderRadius: SproutRadii.card),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handlePopInvoked(bool didPop) {
    if (didPop) {
      _resetExitState();
      return;
    }

    // 1. If there is an active modal route (dialog, bottom sheet, or pushed route)
    // that can be popped, let Navigator pop it normally.
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }

    // 2. If user is on a non-home tab, navigate back to home tab (tab 0).
    if (_currentIndex != 0) {
      _onIndexChanged(0);
      _resetExitState();
      return;
    }

    // 3. User is on root/home screen. Handle double-back-to-exit.
    final now = DateTime.now();
    final isSecondPress =
        _lastBackPressTime != null &&
        now.difference(_lastBackPressTime!) <= const Duration(seconds: 2);

    if (isSecondPress) {
      _resetExitState();
      ScaffoldMessenger.of(context).clearSnackBars();
      SystemNavigator.pop();
    } else {
      _lastBackPressTime = now;
      _showExitToast();
      setState(() {
        _canPop = true;
      });
      _exitTimer?.cancel();
      _exitTimer = Timer(const Duration(seconds: 2), _resetExitState);
    }
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final service = SproutNotificationService();
        service.connect(_handleShortcut);
        ref.listenManual(shoppingListProvider, (_, items) {
          final list = items.value;
          if (list != null) {
            service.updateGroceries(list.where((e) => !e.isBought).length);
          }
        }, fireImmediately: true);
      });
    }
    _currentIndex = widget.initialIndex;
    _visited.add(_currentIndex);
    _fadeController = AnimationController(
      vsync: this,
      duration: SproutMotion.medium,
      value: 1.0,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: SproutMotion.emphasized,
    );

    ShowcaseView.register(
      disableBarrierInteraction: true,
      overlayOpacity: 0.58,
      onFinish: () {
        ref.read(tutorialManagerProvider).onTourFinished();
      },
    );
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    final service = SproutNotificationService();
    if (service.onOpen == _handleShortcut) {
      service.onOpen = null;
      kitchenChannel.setMethodCallHandler(null);
    }
    _collapsed.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _handleShortcut(String action) async {
    if (!mounted) return;
    if (action == 'cooking') {
      final session = await ref.read(cookSessionProvider.future);
      if (!mounted ||
          session == null ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              CookingScreen(recipe: session.recipe, session: session),
        ),
      );
      return;
    }
    if (!const ['scan', 'explore', 'groceries'].contains(action)) return;
    Navigator.of(context)
        .popUntil((route) => route == ModalRoute.of(context) || route.isFirst);
    _showTabs();
    if (action == 'groceries') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ShoppingListScreen()),
      );
    } else {
      _onIndexChanged(action == 'scan' ? 2 : 1);
    }
  }

  void _onIndexChanged(int index) {
    if (index == _currentIndex) return;
    _resetExitState();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (index != 1) _pendingSearchQuery = null;
      _currentIndex = index;
      _visited.add(index);
      _collapsed.value = false;
      _scrollTravel = 0;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _fadeController.value = 1;
    } else {
      _fadeController.forward(from: 0);
    }
  }

  void _handleSearchTrigger(String query) {
    _resetExitState();
    setState(() {
      _pendingSearchQuery = query;
      _collapsed.value = false;
      _scrollTravel = 0;
      _currentIndex = 1; // Explore / Search tab
      _visited.add(1);
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _fadeController.value = 1;
    } else {
      _fadeController.forward(from: 0);
    }
  }

  void _showTabs() {
    _collapsed.value = false;
    _scrollTravel = 0;
  }

  bool _handleScroll(ScrollNotification n) {
    final m = n.metrics;
    if (n.depth > 1 || m.axis != Axis.vertical) return false;
    if (m.pixels <= 12) {
      _showTabs();
      return false;
    }
    if (m.pixels >= m.maxScrollExtent || n is! ScrollUpdateNotification) {
      return false;
    }
    final delta = n.scrollDelta ?? 0;
    if (delta == 0) return false;
    if (delta.sign != _scrollTravel.sign) _scrollTravel = 0;
    _scrollTravel += delta;
    if (_scrollTravel >= 24) {
      _collapsed.value = true;
      _scrollTravel = 0;
    }
    if (_scrollTravel <= -16) _showTabs();
    return false;
  }

  Widget _buildAccessory() {
    final session = ref.watch(cookSessionProvider).value;
    final shopping = ref.watch(shoppingListProvider).value ?? [];
    final left = shopping.where((item) => !item.isBought).length;

    if (session == null) {
      _clock = null;
      final hasList = left > 0;
      return SproutTabAccessory(
        icon: hasList ? Icons.shopping_basket_outlined : Icons.kitchen_outlined,
        label: hasList ? 'Groceries · $left left' : 'Manage pantry',
        onOpen: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => hasList
                ? const ShoppingListScreen()
                : PantryScreen(onFindRecipes: _handleSearchTrigger),
          ),
        ),
        onShowTabs: null,
      );
    }

    final timers =
        [
            session.stepTimer,
            ...session.timers,
          ].nonNulls.where((timer) => timer.deadline != null).toList()
          ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
    Widget resume(DateTime now) {
      final timer = _nextTimer(timers, now);
      final seconds = timer?.remainingAt(now);
      final label = seconds == null
          ? 'Resume ${session.recipe.displayTitle}'
          : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} · ${timer!.label}';
      return SproutTabAccessory(
        icon: timer == null ? Icons.play_arrow_rounded : Icons.timer_outlined,
        label: label,
        onOpen: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                CookingScreen(recipe: session.recipe, session: session),
          ),
        ),
        onShowTabs: null,
      );
    }

    final now = DateTime.now();
    if (_nextTimer(timers, now) == null) {
      _clock = null;
      return resume(now);
    }
    return StreamBuilder<DateTime>(
      stream: _clock ??= Stream<DateTime>.periodic(
        const Duration(seconds: 1),
        (_) => DateTime.now(),
      ),
      initialData: now,
      builder: (context, snapshot) => resume(snapshot.data ?? now),
    );
  }

  CookingTimer? _nextTimer(List<CookingTimer> timers, DateTime now) {
    for (final timer in timers) {
      if (timer.remainingAt(now) > 0) return timer;
    }
    return null;
  }

  Widget _tab(int index, Widget child) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    final active = _currentIndex == index;
    return TickerMode(
      enabled: active,
      child: HeroMode(
        enabled: active && !MediaQuery.disableAnimationsOf(context),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch themeMode to synchronize theme transitions instantly across all shell components
    final themeMode = ref.watch(themeModeProvider);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && platformDark);
    SproutColors.setDarkMode(isDark);

    final isAndroid = Theme.of(context).platform == TargetPlatform.android;

    return PopScope(
      canPop: !isAndroid || _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (isAndroid) {
          _handlePopInvoked(didPop);
        }
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isDark
              ? SproutColors.nightSkyBackgroundGradient
              : SproutColors.lightSkyBackgroundGradient,
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          // Let content scroll beneath the translucent glass nav bar and behind status bar
          extendBody: true,
          extendBodyBehindAppBar: true,
          body: NotificationListener<ScrollNotification>(
            onNotification: _handleScroll,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, .016),
                  end: Offset.zero,
                ).animate(_fadeAnimation),
                child: IndexedStack(
                  index: _currentIndex,
                  children: [
                    _tab(
                      0,
                      HomeScreen(
                        onSearchTriggered: _handleSearchTrigger,
                        onExploreTriggered: () => _onIndexChanged(1),
                        onScanTriggered: () => _onIndexChanged(2),
                      ),
                    ),
                    _tab(1, SearchScreen(initialQuery: _pendingSearchQuery)),
                    _tab(2, ScannerScreen(isTabActive: _currentIndex == 2)),
                    _tab(
                      3,
                      SavedScreen(onExploreTap: () => _onIndexChanged(1)),
                    ),
                    _tab(4, ProfileScreen(onTabSwitch: _onIndexChanged)),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: SproutGlassNav(
            accessory:
                ref.watch(cookSessionProvider).value != null ||
                    (ref.watch(shoppingListProvider).value ?? []).any(
                      (item) => !item.isBought,
                    )
                ? _buildAccessory()
                : null,
            currentIndex: _currentIndex,
            isCollapsed: _collapsed,
            onIndexChanged: (i) {
              _showTabs();
              _onIndexChanged(i);
            },
            onScanTap: () {
              _showTabs();
              _onIndexChanged(2);
            },
          ),
        ),
      ),
    );
  }
}
