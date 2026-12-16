import '../../services/kitchen_ai.dart';
import '../../design/components/living_sprout.dart';
import '../../design/components/sprout_illustration.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:wakelock_plus/wakelock_plus.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_bouncy_tap.dart';
import '../../design/components/sprout_button.dart';
import '../../design/radii.dart';
import '../../design/sprout_assets.dart';
import '../../design/sprout_haptics.dart';
import '../../design/typography.dart';
import '../../design/sprout_ingredient_formatter.dart';
import '../../design/motion.dart';
import '../../design/sprout_ingredient_scaler.dart';
import '../../models/cook_session.dart';
import '../../models/cooking_timer.dart';
import '../../models/recipe.dart';
import '../../providers/app_providers.dart';
import '../../services/notification_service.dart';
import '../../services/in_app_review_service.dart';
import '../../services/recipe_translation_service.dart';
import '../recipes/widgets/recipe_share_card_sheet.dart';
import 'widgets/multi_timer_drawer.dart';

class CookingScreen extends ConsumerStatefulWidget {
  final Recipe recipe;

  final int? servings;
  final CookSession? session;

  const CookingScreen({
    super.key,
    required this.recipe,
    this.servings,
    this.session,
  });

  @override
  ConsumerState<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends ConsumerState<CookingScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentStep = 0;

  // Active Translated Recipe & Bilingual Mode
  late Recipe _activeRecipe;
  String _currentLanguage = 'en'; // 'en' or 'hi'
  bool _isTranslating = false;

  // Smart Contextual Timer State (isolated via ValueNotifiers to avoid 1Hz full-screen rebuilds)
  Timer? _countdownTimer;
  CookingTimer? _stepTimer;
  bool _offeredExactAlerts = false;
  late final int _servings;
  final ValueNotifier<int> _timerSecondsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isTimerRunningNotifier = ValueNotifier<bool>(
    false,
  );
  int get _timerSecondsRemaining => _timerSecondsNotifier.value;
  set _timerSecondsRemaining(int value) => _timerSecondsNotifier.value = value;
  int _timerTotalSeconds = 0;
  bool get _isTimerRunning => _isTimerRunningNotifier.value;
  set _isTimerRunning(bool value) => _isTimerRunningNotifier.value = value;
  bool get _isLowLight => SproutColors.isDarkMode;
  bool _isTimerMorphedToTop = false;

  late final MultiTimerController _multiTimerController;

  @override
  void initState() {
    super.initState();
    // Keep screen awake during cooking
    unawaited(_setAwake(true));
    WidgetsBinding.instance.addObserver(this);

    final saved =
        widget.session ??
        (widget.servings == null ? ref.read(cookSessionProvider).value : null);
    final session = saved?.recipe.id == widget.recipe.id ? saved : null;
    _servings = (widget.servings ?? session?.servings ?? widget.recipe.servings)
        .clamp(1, 24);
    _activeRecipe = _withServings(widget.recipe);
    _multiTimerController = MultiTimerController(
      recipeTitle: widget.recipe.title,
      onChanged: _saveSession,
    );
    if (session != null) _restoreSession(session);
    final isSourceHindi = RecipeTranslationService.isRecipeHindi(widget.recipe);
    _currentLanguage = isSourceHindi ? 'hi' : 'en';

    if (_stepTimer == null) _checkForSmartTimer(_currentStep);
    SproutNotificationService().initialize();
  }

  Future<void> _setAwake(bool enabled) async {
    try {
      await WakelockPlus.toggle(enable: enabled);
    } on PlatformException catch (e) {
      debugPrint('Screen wake unavailable: ${e.code}');
    } on MissingPluginException {
      debugPrint('Screen wake unavailable');
    }
  }

  @override
  void dispose() {
    unawaited(_setAwake(false));
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _multiTimerController.dispose();
    _timerSecondsNotifier.dispose();
    _isTimerRunningNotifier.dispose();
    SproutNotificationService().cancel(1001);
    _pageController.dispose();
    super.dispose();
  }

  // Persist step when the app is backgrounded so cooking can resume.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveSession();
    } else if (state == AppLifecycleState.resumed) {
      _refreshStepTimer();
      _multiTimerController.tickOnce();
    }
  }

  Future<void> _toggleLanguage() async {
    final newLang = _currentLanguage == 'hi' ? 'en' : 'hi';
    setState(() => _isTranslating = true);
    SproutHaptics.selection();
    try {
      final translated = await RecipeTranslationService().translateRecipe(
        widget.recipe,
        targetLanguage: newLang,
      );
      if (mounted) {
        setState(() {
          _currentLanguage = newLang;
          _activeRecipe = _withServings(translated);
          _isTranslating = false;
        });
        _checkForSmartTimer(_currentStep);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is KitchenAiError
                  ? e.message
                  : 'Could not translate this recipe. Try again.',
            ),
          ),
        );
      }
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  Recipe _withServings(Recipe recipe) {
    final scale = _servings / (recipe.servings > 0 ? recipe.servings : 1);
    return recipe.copyWith(
      servings: _servings,
      ingredients: recipe.ingredients
          .map((ingredient) => SproutIngredientScaler.scale(ingredient, scale))
          .toList(),
    );
  }

  void _saveSession() {
    unawaited(
      ref
          .read(cookSessionProvider.notifier)
          .saveProgress(
            CookSession(
              recipe: widget.recipe,
              currentStep: _currentStep,
              servings: _servings,
              stepTimer: _stepTimer,
              timers: _multiTimerController.snapshots,
            ),
          ),
    );
  }

  void _restoreSession(CookSession session) {
    if (widget.recipe.instructions.isNotEmpty) {
      _currentStep = session.currentStep.clamp(
        0,
        widget.recipe.instructions.length - 1,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients) {
          _pageController.jumpToPage(_currentStep);
        }
      });
    }
    _multiTimerController.restore(session.timers);
    _stepTimer = session.stepTimer;
    final timer = _stepTimer;
    if (timer != null) {
      _isTimerMorphedToTop = true;
      _timerTotalSeconds = timer.totalSeconds;
      _timerSecondsRemaining = timer.remainingAt(DateTime.now());
      _isTimerRunning = timer.deadline != null && _timerSecondsRemaining > 0;
      if (_isTimerRunning) _startTimerTicker();
    }
  }

  int _extractDurationSeconds(String text) {
    final lower = text.toLowerCase();

    // 1. Explicit minutes in text (e.g. "for 2 minutes", "10-15 mins")
    final minRegExp = RegExp(
      r'(\d+)\s*(?:to\s*\d+\s*)?(?:minutes|mins|minute|min)',
    );
    final minMatch = minRegExp.firstMatch(lower);
    if (minMatch != null) {
      final mins = int.tryParse(minMatch.group(1) ?? '0') ?? 0;
      if (mins > 0) return mins * 60;
    }

    // 2. Explicit seconds in text (e.g. "30 seconds")
    final secRegExp = RegExp(r'(\d+)\s*(?:seconds|secs|second|sec)');
    final secMatch = secRegExp.firstMatch(lower);
    if (secMatch != null) {
      final secs = int.tryParse(secMatch.group(1) ?? '0') ?? 0;
      if (secs > 0) return secs;
    }

    // 3. Explicit hours in text (e.g. "1 hour")
    final hrRegExp = RegExp(r'(\d+)\s*(?:hours|hour|hr|hrs)');
    final hrMatch = hrRegExp.firstMatch(lower);
    if (hrMatch != null) {
      final hrs = int.tryParse(hrMatch.group(1) ?? '0') ?? 0;
      if (hrs > 0) return hrs * 3600;
    }

    // 4. Smart step duration for preheating steps without explicit numbers:
    // Defaults to 2 minutes (120s -> 02:00), never binding the total recipe time!
    if (RegExp(r'\b(?:preheat|pre-heat)\b').hasMatch(lower) ||
        RegExp(
          r'\bheat\s+(?:a|the)?\s*(?:dosa\s+)?(?:tawa|pan|skillet|griddle|kadai|kadhai|wok|oil|oven)\b',
        ).hasMatch(lower)) {
      return 120; // 02:00 for preheating cookware
    }

    return 0;
  }

  // Parse duration from text or initialize with smart step duration on start
  void _checkForSmartTimer(int stepIndex) {
    if (_stepTimer != null && _timerSecondsRemaining > 0) return;
    _stepTimer = null;

    if (stepIndex >= _activeRecipe.instructions.length) return;

    final currentInstruction = _activeRecipe.instructions[stepIndex];
    int stepDuration = _extractDurationSeconds(currentInstruction);
    if (stepDuration == 0 &&
        RecipeTranslationService.isHindi(currentInstruction)) {
      stepDuration = RecipeTranslationService.extractHindiDurationSeconds(
        currentInstruction,
      );
    }

    if (stepDuration > 0) {
      setState(() {
        _timerTotalSeconds = stepDuration;
        _timerSecondsRemaining = stepDuration;
      });
      return;
    }

    // At the start (step 0), ensure a timer is present right from the beginning
    if (stepIndex == 0) {
      int initialSeconds = 0;
      if (widget.recipe.totalTimeMins > 0) {
        initialSeconds = widget.recipe.totalTimeMins * 60;
      } else {
        for (final instruction in _activeRecipe.instructions) {
          var s = _extractDurationSeconds(instruction);
          if (s == 0 && RecipeTranslationService.isHindi(instruction)) {
            s = RecipeTranslationService.extractHindiDurationSeconds(
              instruction,
            );
          }
          if (s > 0) {
            initialSeconds = s;
            break;
          }
        }
      }
      if (initialSeconds <= 0) initialSeconds = 120;

      setState(() {
        _timerTotalSeconds = initialSeconds;
        _timerSecondsRemaining = initialSeconds;
      });
      return;
    }

    _timerTotalSeconds = 0;
    _timerSecondsRemaining = 0;
    _isTimerMorphedToTop = false;
  }

  void _adjustTimer(int deltaSeconds) {
    HapticFeedback.selectionClick();
    final updated = (_timerSecondsRemaining + deltaSeconds).clamp(5, 7200);
    _timerTotalSeconds = _timerTotalSeconds < updated
        ? updated
        : _timerTotalSeconds;
    final timer = _stepTimer;
    if (timer == null) {
      _timerSecondsRemaining = updated;
      return;
    }
    _updateStepTimer(updated, label: timer.label, running: _isTimerRunning);
  }

  void _toggleTimer() {
    HapticFeedback.selectionClick();
    final remaining =
        _stepTimer?.remainingAt(DateTime.now()) ?? _timerSecondsRemaining;
    final seconds = remaining > 0
        ? remaining
        : (_timerTotalSeconds > 0 ? _timerTotalSeconds : 120);
    if (_timerTotalSeconds == 0) _timerTotalSeconds = seconds;
    final label = remaining > 0 ? _stepTimer?.label : null;
    _updateStepTimer(
      seconds,
      label: label ?? 'Step ${_currentStep + 1}',
      running: !_isTimerRunning,
    );
    if (!_isTimerMorphedToTop) setState(() => _isTimerMorphedToTop = true);
    if (_isTimerRunning) unawaited(_offerExactAlerts());
  }

  Future<void> _offerExactAlerts() async {
    if (_offeredExactAlerts) return;
    _offeredExactAlerts = true;
    final notifications = SproutNotificationService();
    if (!await notifications.needsExactAlarmAccess() || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Allow exact alarms for on-time cooking alerts.'),
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () async {
            if (!await notifications.requestExactAlarmAccess() || !mounted) {
              return;
            }
            final timers = [_stepTimer, ..._multiTimerController.snapshots];
            for (final timer in timers.nonNulls) {
              if (timer.deadline?.isAfter(DateTime.now()) ?? false) {
                notifications.syncTimer(
                  timer,
                  recipeTitle: widget.recipe.title,
                );
              }
            }
          },
        ),
      ),
    );
  }

  void _updateStepTimer(
    int seconds, {
    required String label,
    required bool running,
  }) {
    final timer = CookingTimer(
      notificationId:
          _stepTimer?.notificationId ?? CookingTimer.nextNotificationId(),
      label: label,
      totalSeconds: _timerTotalSeconds,
      pausedSeconds: seconds,
      deadline: running ? DateTime.now().add(Duration(seconds: seconds)) : null,
    );
    _stepTimer = timer;
    _timerSecondsRemaining = seconds;
    _isTimerRunning = running;
    if (running) {
      _startTimerTicker();
    } else {
      _countdownTimer?.cancel();
    }
    SproutNotificationService().syncTimer(
      timer,
      recipeTitle: widget.recipe.title,
    );
    _saveSession();
  }

  void _startTimerTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _refreshStepTimer(),
    );
  }

  void _refreshStepTimer() {
    final timer = _stepTimer;
    if (timer == null || !_isTimerRunning) return;
    _timerSecondsRemaining = timer.remainingAt(DateTime.now());
    if (_timerSecondsRemaining > 0) return;
    _countdownTimer?.cancel();
    _isTimerRunning = false;
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _showTimerCompletedDialog(timer.label);
    }
  }

  void _showTimerCompletedDialog(String label) {
    HapticFeedback.heavyImpact();
    SproutHaptics.success();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: SproutColors.surface,
        shape: RoundedRectangleBorder(borderRadius: SproutRadii.card),
        title: Row(
          children: const [
            Icon(
              Icons.alarm_on_rounded,
              color: SproutColors.sproutGreen,
              size: 28,
            ),
            SizedBox(width: 10),
            Text('Timer Complete! 🔔'),
          ],
        ),
        content: Text(
          'Your timer for $label has finished.',
          style: SproutTypography.body(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Dismiss',
              style: SproutTypography.bodyBold(color: SproutColors.sproutGreen),
            ),
          ),
        ],
      ),
    );
  }

  Future<int?> _choosePortions() async {
    var portions = 1;
    return showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setPortions) {
          return AlertDialog(
            title: const Text('Portions eaten'),
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Fewer portions',
                  onPressed: portions > 0
                      ? () => setPortions(() => portions--)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Text(portions.toString()),
                IconButton(
                  tooltip: 'More portions',
                  onPressed: portions < _servings
                      ? () => setPortions(() => portions++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(0),
                child: const Text('Skip nutrition'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(portions),
                child: const Text('Log portions'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _goToStep(int step) {
    if (!_pageController.hasClients) return;
    final duration = SproutMotion.scaled(
      context,
      const Duration(milliseconds: 200),
    );
    if (duration == Duration.zero) {
      _pageController.jumpToPage(step);
    } else {
      _pageController.animateToPage(
        step,
        duration: duration,
        curve: SproutMotion.emphasized,
      );
    }
  }

  void _onStepChanged(int index) {
    SproutHaptics.selection();
    setState(() {
      _currentStep = index;
    });
    _checkForSmartTimer(index);
    _saveSession();
  }

  Future<bool> _confirmExitCooking() async {
    final totalSteps = widget.recipe.instructions.length;
    if (_currentStep == 0 || _currentStep >= totalSteps - 1) {
      _saveSession();
      return true;
    }
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SproutColors.surface,
        shape: RoundedRectangleBorder(borderRadius: SproutRadii.card),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: SproutColors.tomato),
            SizedBox(width: 8),
            Text('Exit Cooking?'),
          ],
        ),
        content: Text(
          'You are on step ${_currentStep + 1} of $totalSteps for ${widget.recipe.displayTitle}. Do you want to leave this session?',
          style: SproutTypography.body(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Keep Cooking',
              style: SproutTypography.bodyBold(color: SproutColors.sproutGreen),
            ),
          ),
          TextButton(
            onPressed: () {
              _saveSession();
              Navigator.of(ctx).pop(true);
            },
            child: Text(
              'Exit',
              style: SproutTypography.bodyBold(color: SproutColors.tomato),
            ),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }

  /// Extracts a crisp, 3-5 word action-oriented title for the step header.
  String _getActionTitle(String instruction) {
    var cleaned = instruction.trim();
    if (cleaned.isEmpty) {
      return _currentLanguage == 'hi' ? 'विधि चरण' : 'Cooking Step';
    }

    // If text is Hindi or current mode is Hindi, extract clean Hindi action title
    if (RecipeTranslationService.isHindi(cleaned) || _currentLanguage == 'hi') {
      return RecipeTranslationService.getHindiActionTitle(cleaned);
    }

    // Remove leading numbering like "1. ", "Step 1: "
    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:step\s*\d+[:\.\-]?\s*|\d+[\.\)\-]\s*)',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    // Remove boilerplate introductory clauses like "To begin making the [Name] Recipe, "
    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:to\s+(?:begin|start)\s+(?:making|preparing|cooking|with)\s+(?:the\s+)?(?:[^,]+)?,\s*)',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:first(?:ly)?|next|then|now|meanwhile|after\s+that|finally),?\s*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    final lower = cleaned.toLowerCase();

    // Specific culinary actions with crisp 3-4 word titles
    if (RegExp(r'\b(?:preheat|pre-heat)\b').hasMatch(lower) ||
        RegExp(r'\bheat\s+(?:a|the)?\s*(?:dosa\s+)?tawa\b').hasMatch(lower)) {
      if (lower.contains('tawa')) return 'Preheat the Tawa';
      if (lower.contains('pan')) return 'Preheat the Pan';
      if (lower.contains('skillet')) return 'Preheat the Skillet';
      if (lower.contains('oven')) return 'Preheat the Oven';
      return 'Preheat Cookware';
    }

    // Check for colon prefix like "Prep aromatics: Chop onions."
    final colonIdx = cleaned.indexOf(':');
    if (colonIdx > 2 && colonIdx < 30) {
      final phrase = cleaned.substring(0, colonIdx).trim();
      final words = phrase.split(RegExp(r'\s+'));
      if (words.length <= 5) {
        return _toTitleCase(phrase);
      }
    }

    // Look for first sentence or clause
    final punctIdx = cleaned.indexOf(RegExp(r'[\.\;\n]'));
    String phrase = punctIdx != -1
        ? cleaned.substring(0, punctIdx).trim()
        : cleaned;

    // Take meaningful first clause up to comma if reasonable
    final commaIdx = phrase.indexOf(',');
    if (commaIdx > 8 && commaIdx < 35) {
      phrase = phrase.substring(0, commaIdx).trim();
    }

    // Truncate to maximum 4 words for a clean, concise action title
    final words = phrase.split(RegExp(r'\s+'));
    if (words.length > 4) {
      final stop = words.indexWhere(
        (word) => const {
          'in',
          'into',
          'with',
          'for',
          'until',
          'and',
          'over',
          'to',
          'on',
        }.contains(word.toLowerCase()),
        2,
      );
      phrase = words.take(stop >= 2 && stop <= 4 ? stop : 4).join(' ');
    }

    return _toTitleCase(phrase);
  }

  /// Strips conversational filler like "To begin making the [Recipe Name] Recipe..."
  /// and leading filler words so the card body delivers direct, clean instructions.
  String _cleanStepInstruction(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return text;

    if (RecipeTranslationService.isHindi(text)) {
      text = text
          .replaceFirst(
            RegExp(
              r'^(?:स्टेप\s*\d+[:\.\-]?\s*|चरण\s*\d+[:\.\-]?\s*|\d+[\.\)\-]\s*)',
            ),
            '',
          )
          .trim();
      text = text
          .replaceFirst(
            RegExp(r'^(?:[^,]+?बनाने\s+के\s+लिए\s+(?:सबसे\s+पहले\s+)?,?\s*)'),
            '',
          )
          .trim();
      text = text
          .replaceFirst(RegExp(r'^(?:सबसे\s+पहले|इसके\s+बाद|फिर|अब),?\s*'), '')
          .trim();
      return text;
    }

    // Remove leading numbering
    text = text
        .replaceFirst(
          RegExp(
            r'^(?:step\s*\d+[:\.\-]?\s*|\d+[\.\)\-]\s*)',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    // Strip conversational filler like "To begin making the Paneer Chilli Dosa Recipe, "
    text = text
        .replaceFirst(
          RegExp(
            r'^(?:to\s+(?:begin|start)\s+(?:making|preparing|cooking|with)\s+(?:the\s+)?(?:[^,]+)?,\s*)',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    // Strip generic filler like "Firstly, " / "To start, "
    text = text
        .replaceFirst(
          RegExp(
            r'^(?:firstly|first of all|to start with|to begin with),?\s*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (text.isNotEmpty) {
      text = text[0].toUpperCase() + text.substring(1);
    }
    return text;
  }

  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    final lowerWords = {
      'a',
      'an',
      'the',
      'and',
      'or',
      'in',
      'on',
      'at',
      'to',
      'for',
      'with',
      'of',
    };
    final parts = text.split(RegExp(r'\s+'));
    final capitalized = <String>[];
    for (int i = 0; i < parts.length; i++) {
      final word = parts[i];
      if (word.isEmpty) continue;
      final lower = word.toLowerCase();
      if (i > 0 && lowerWords.contains(lower)) {
        capitalized.add(lower);
      } else {
        capitalized.add(
          '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        );
      }
    }
    return capitalized.join(' ');
  }

  List<String> _extractActionBlocks(String instruction) {
    var cleaned = _cleanStepInstruction(instruction);
    if (cleaned.isEmpty) return [];

    final colonIdx = cleaned.indexOf(':');
    if (colonIdx > 2 && colonIdx < 35 && colonIdx < cleaned.length - 1) {
      final afterColon = cleaned.substring(colonIdx + 1).trim();
      if (afterColon.isNotEmpty) {
        cleaned = afterColon;
      }
    }

    final rawParts = cleaned.split(
      RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9])|\n+|;\s*'),
    );
    final results = <String>[];

    for (final part in rawParts) {
      var item = part.trim();
      item = item.replaceFirst(RegExp(r'^[-•*]\s*|^\d+[\.\)]\s*'), '').trim();
      if (item.isNotEmpty) {
        results.add(item);
      }
    }

    if (results.isEmpty && cleaned.isNotEmpty) {
      results.add(cleaned);
    }
    return results;
  }

  // --- EXPANDABLE INSTRUCTION FULL MODAL ---
  void _showExpandedInstructionModal(
    BuildContext context,
    int stepNumber,
    String actionTitle,
    String fullText,
    List<String> actionBlocks,
    Color surfaceColor,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color accentColor,
    Color borderColor,
  ) {
    SproutHaptics.selection();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 20,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    // Drag Handle
                    Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      decoration: BoxDecoration(
                        color: SproutColors.sage.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),

                    // Top Modal Bar: Step Badge + Close Icon
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: SproutRadii.borderPill,
                              border: Border.all(
                                color: accentColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: accentColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'STEP $stepNumber DETAILS',
                                  style: SproutTypography.caption(
                                    color: accentColor,
                                    fontWeight: FontWeight.w800,
                                  ).copyWith(letterSpacing: 1.2),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 22),
                            color: primaryTextColor,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 1),

                    // Scrollable Detailed Content
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Action Title & Watercolor Underline (non-clipped)
                            Text(
                              actionTitle,
                              style:
                                  SproutTypography.h2(color: primaryTextColor)
                                      .copyWith(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                      ),
                            ),
                            const SizedBox(height: 6),
                            Image.asset(
                              SproutAssets.stylingStroke1,
                              width: 140,
                              height: 14,
                              fit: BoxFit.contain,
                              color: SproutColors.sage.withValues(alpha: 0.8),
                            ),
                            const SizedBox(height: 16),

                            // Complete Instruction Text
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: _isLowLight
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : SproutColors.canvas.withValues(
                                        alpha: 0.6,
                                      ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                fullText,
                                style:
                                    SproutTypography.body(
                                      color: primaryTextColor,
                                    ).copyWith(
                                      fontSize: 18,
                                      height: 1.6,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),

                            if (actionBlocks.length > 1) ...[
                              const SizedBox(height: 24),
                              Text(
                                'Action Breakdown',
                                style:
                                    SproutTypography.h3(color: primaryTextColor)
                                        .copyWith(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                              ),
                              const SizedBox(height: 12),
                              ...List.generate(actionBlocks.length, (i) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(top: 2),
                                        width: 24,
                                        height: 24,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: accentColor.withValues(
                                            alpha: 0.15,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${i + 1}',
                                          style: SproutTypography.caption(
                                            color: accentColor,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          actionBlocks[i],
                                          style:
                                              SproutTypography.body(
                                                color: primaryTextColor,
                                              ).copyWith(
                                                fontSize: 16,
                                                height: 1.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],

                            const SizedBox(height: 30),
                          ],
                        ),
                      ),
                    ),

                    // Bottom Floating Action Inside Modal
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(
                            'Got It ✓',
                            style: SproutTypography.bodyBold(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _completeCooking() async {
    if (!mounted) return;

    SproutHaptics.success();

    int userRating = 5;
    String difficulty = 'Easy';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final isDark =
              Theme.of(context).brightness == Brightness.dark ||
              SproutColors.isDarkMode;
          return SafeArea(
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: SproutColors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: SproutColors.sage.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SproutCelebration(
                      child: SproutPop(
                        child: LivingSprout(
                          SproutAssets.mascotSuccess,
                          size: 130,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: SproutColors.sproutGreen.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: SproutColors.sproutGreen.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: SproutColors.sproutGreen,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'CHEF SPROUT MASTERED',
                                style: SproutTypography.caption(
                                  color: SproutColors.sproutGreen,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Bon Appétit! 🎉',
                      style: SproutTypography.h2(
                        color: isDark
                            ? SproutColors.nightPrimaryInk
                            : SproutColors.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'You successfully completed ${widget.recipe.displayTitle}! Logged to your cook history.',
                      textAlign: TextAlign.center,
                      style: SproutTypography.body(
                        color: SproutColors.secondaryInk,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Chip(
                          avatar: Icon(
                            Icons.timer_outlined,
                            size: 16,
                            color: SproutColors.primaryInk,
                          ),
                          label: Text('${widget.recipe.totalTimeMins} mins'),
                          backgroundColor: SproutColors.canvas,
                          side: BorderSide.none,
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          avatar: Icon(
                            Icons.format_list_numbered_rounded,
                            size: 16,
                            color: SproutColors.primaryInk,
                          ),
                          label: Text(
                            '${widget.recipe.instructions.length} steps',
                          ),
                          backgroundColor: SproutColors.canvas,
                          side: BorderSide.none,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Post-cooking Star Rating
                    Text(
                      'How did it turn out?',
                      style: SproutTypography.smallBold(
                        color: SproutColors.primaryInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starValue = index + 1;
                        return IconButton(
                          icon: Icon(
                            starValue <= userRating
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: const Color(0xFFE8933A),
                            size: 32,
                          ),
                          onPressed: () {
                            setSheetState(() {
                              userRating = starValue;
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 12),

                    // Post-cooking Difficulty Rating
                    Text(
                      'How difficult was it?',
                      style: SproutTypography.smallBold(
                        color: SproutColors.primaryInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildDifficultyChip('Easy', '🌱 Easy', difficulty, (
                          val,
                        ) {
                          setSheetState(() => difficulty = val);
                        }),
                        const SizedBox(width: 8),
                        _buildDifficultyChip(
                          'Okay',
                          '👌 Just Right',
                          difficulty,
                          (val) {
                            setSheetState(() => difficulty = val);
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildDifficultyChip(
                          'Challenging',
                          '🔥 Challenging',
                          difficulty,
                          (val) {
                            setSheetState(() => difficulty = val);
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SproutColors.forestGreen,
                          side: BorderSide(
                            color: SproutColors.sage.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: SproutRadii.button,
                          ),
                        ),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          'Share Story Card',
                          style: SproutTypography.bodyBold(
                            color: SproutColors.primaryInk,
                          ),
                        ),
                        onPressed: () {
                          SproutHaptics.medium();
                          RecipeShareCardSheet.show(
                            context,
                            recipe: widget.recipe,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    SproutButton(
                      label: 'Done Cooking',
                      width: double.infinity,
                      onPressed: () async {
                        final portions = await _choosePortions();
                        if (!context.mounted || portions == null) return;
                        await ref
                            .read(cookHistoryProvider.notifier)
                            .recordCook(
                              widget.recipe,
                              rating: userRating,
                              difficulty: difficulty,
                              portions: portions,
                            );
                        if (context.mounted) {
                          await ref.read(cookSessionProvider.notifier).clear();
                        }
                        InAppReviewService().requestReviewIfAppropriate();
                        if (!context.mounted) return;
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDifficultyChip(
    String value,
    String label,
    String current,
    ValueChanged<String> onSelected,
  ) {
    final isSelected = value == current;
    return InkWell(
      borderRadius: SproutRadii.borderPill,
      onTap: () => onSelected(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? SproutColors.sproutGreen : SproutColors.canvas,
          borderRadius: SproutRadii.borderPill,
          border: Border.all(
            color: isSelected
                ? SproutColors.sproutGreen
                : SproutColors.sage.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          style: SproutTypography.caption(
            color: isSelected ? Colors.white : SproutColors.primaryInk,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMorphedTopTimer(
    Color surfaceColor,
    Color accentColor,
    Color borderColor,
    Color secondaryTextColor,
    Color primaryTextColor,
  ) {
    return RepaintBoundary(
      child: ValueListenableBuilder<bool>(
        valueListenable: _isTimerRunningNotifier,
        builder: (_, running, child) => Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: running ? accentColor : borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: _timerSecondsNotifier,
                  builder: (_, left, child) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(
                            color: accentColor,
                            backgroundColor: borderColor,
                            strokeCap: StrokeCap.round,
                            value: _timerTotalSeconds > 0
                                ? (left / _timerTotalSeconds).clamp(0, 1)
                                : 0,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _formatTime(left),
                          style:
                              SproutTypography.bodyBold(color: primaryTextColor)
                                  .copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Subtract one minute',
                onPressed: () => _adjustTimer(-60),
                icon: const Icon(Icons.remove_rounded),
              ),
              IconButton(
                tooltip: 'Add one minute',
                onPressed: () => _adjustTimer(60),
                icon: const Icon(Icons.add_rounded),
              ),
              IconButton.filled(
                tooltip: running ? 'Pause' : 'Start',
                onPressed: _toggleTimer,
                style: IconButton.styleFrom(
                  backgroundColor: running
                      ? SproutColors.tomato
                      : SproutColors.forestGreen,
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
              IconButton(
                tooltip: 'Move timer to step',
                onPressed: () => setState(() => _isTimerMorphedToTop = false),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepClock(Color accent) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: ValueListenableBuilder<bool>(
        valueListenable: _isTimerRunningNotifier,
        builder: (_, running, child) => ValueListenableBuilder<int>(
          valueListenable: _timerSecondsNotifier,
          builder: (_, seconds, child) => FilledButton.tonalIcon(
            onPressed: _toggleTimer,
            style: FilledButton.styleFrom(
              backgroundColor: accent.withValues(alpha: .12),
              foregroundColor: accent,
              minimumSize: const Size(48, 46),
              shape: const StadiumBorder(),
            ),
            icon: Icon(
              running
                  ? Icons.pause_circle_filled_rounded
                  : Icons.timer_outlined,
            ),
            label: Text(
              '${running
                  ? "Pause"
                  : _stepTimer == null
                  ? "Start timer"
                  : seconds == 0
                  ? "Restart"
                  : "Resume"} · ${_formatTime(seconds)}',
              style: SproutTypography.bodyBold(color: accent),
            ),
          ),
        ),
      ),
    );
  }

  // --- BILINGUAL TRANSLATION SWITCHER PILL [ 🌐 EN | HI ] ---
  Widget _buildLanguageSwitcherPill(
    Color surfaceColor,
    Color borderColor,
    Color accentColor,
    Color secondaryTextColor,
  ) {
    final isHi = _currentLanguage == 'hi';

    return Tooltip(
      message: isHi
          ? 'Switch to English'
          : 'हिंदी में अनुवाद करें (Translate to Hindi)',
      child: SproutBouncyTap(
        onTap: _isTranslating ? null : _toggleLanguage,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          decoration: BoxDecoration(
            color: isHi
                ? SproutColors.carrot.withValues(alpha: 0.12)
                : surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isHi ? SproutColors.carrot : borderColor,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isLowLight ? 0.2 : 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isTranslating)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                  ),
                )
              else
                Icon(Icons.translate_rounded, color: accentColor, size: 14),
              const SizedBox(width: 3),
              Text(
                isHi ? 'HI' : 'EN',
                style: TextStyle(
                  fontFamily: 'Karla',
                  color: isHi ? SproutColors.carrot : accentColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- EXTRACT INGREDIENTS USED IN CURRENT STEP ---
  List<String> _extractStepIngredients(String stepText) {
    final lowerStep = stepText.toLowerCase();
    final matched = <String>[];

    const stopWords = {
      'and',
      'the',
      'with',
      'for',
      'into',
      'from',
      'heat',
      'pan',
      'cook',
      'until',
      'add',
      'mix',
      'well',
      'minutes',
      'seconds',
      'bowl',
      'pot',
      'over',
      'medium',
      'high',
      'low',
      'flame',
      'taste',
      'water',
      'spoon',
      'cup',
      'cups',
      'tbsp',
      'tsp',
      'tablespoon',
      'teaspoon',
      'gram',
      'grams',
      'pinch',
      'pieces',
      'chopped',
      'finely',
      'sliced',
      'paste',
      'warm',
      'soaked',
      'fresh',
      'cold',
      'hot',
      'large',
      'small',
      'medium-sized',
      'grated',
      'diced',
      'pureed',
      'crushed',
      'roasted',
    };

    for (final rawIngredient in _activeRecipe.ingredients) {
      final normalized = SproutIngredientFormatter.normalize(rawIngredient);
      final lowerIng = rawIngredient.toLowerCase();

      final tokens = lowerIng
          .replaceAll(RegExp(r'[^a-zA-Z\s]'), ' ')
          .split(' ')
          .where((t) => t.length >= 3 && !stopWords.contains(t))
          .toList();

      final isMatch = tokens.any((token) {
        final stem = token.length > 3 && token.endsWith('s')
            ? token.substring(0, token.length - 1)
            : token;
        return RegExp(r'\b' + RegExp.escape(stem) + r's?\b')
            .hasMatch(lowerStep);
      });
      if (isMatch && !matched.contains(normalized)) {
        matched.add(normalized);
      }
    }
    return matched;
  }

  // --- EXTRACT HEAT / FLAME LEVEL FROM STEP TEXT ---
  String? _extractHeatLevel(String stepText) {
    final lower = stepText.toLowerCase();
    if (lower.contains('medium-high flame') ||
        lower.contains('medium-high heat') ||
        lower.contains('medium to high')) {
      return '🔥 Med-High Flame';
    }
    if (lower.contains('medium flame') ||
        lower.contains('medium heat') ||
        lower.contains('medium-low') ||
        lower.contains('मध्यम आंच')) {
      return '🔥 Medium Flame';
    }
    if (lower.contains('high flame') ||
        lower.contains('high heat') ||
        lower.contains('तेज आंच')) {
      return '🔥 High Flame';
    }
    if (lower.contains('low flame') ||
        lower.contains('low heat') ||
        lower.contains('simmer') ||
        lower.contains('slow flame') ||
        lower.contains('धीमी आंच')) {
      return '🔥 Low Flame';
    }
    return null;
  }

  // --- STEP AT-A-GLANCE CHIPS: INGREDIENTS & HEAT LEVEL ---
  Widget _buildStepAtAGlanceChips(
    String stepText,
    Color primaryTextColor,
    Color accentColor,
  ) {
    final ingredients = _extractStepIngredients(stepText);
    final heat = _extractHeatLevel(stepText);

    if (ingredients.isEmpty && heat == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (heat != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _isLowLight
                      ? const Color(0x334A2820)
                      : const Color(0x18E53935),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isLowLight
                        ? SproutColors.tomato.withValues(alpha: 0.35)
                        : SproutColors.tomato.withValues(alpha: 0.45),
                    width: 1.0,
                  ),
                ),
                child: Text(
                  heat,
                  style: TextStyle(
                    fontFamilyFallback: SproutTypography.symbols,
                    fontFamily: 'Karla',
                    color: _isLowLight
                        ? const Color(0xFFFF8A80)
                        : SproutColors.tomato,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ...ingredients.map((ing) {
            String emoji = '🥄';
            final lower = ing.toLowerCase();
            if (lower.contains('oil') ||
                lower.contains('ghee') ||
                lower.contains('butter')) {
              emoji = '🧈';
            }
            if (lower.contains('milk') ||
                lower.contains('curd') ||
                lower.contains('cream')) {
              emoji = '🥛';
            }
            if (lower.contains('coconut')) emoji = '🥥';
            if (lower.contains('onion')) emoji = '🧅';
            if (lower.contains('tomato')) emoji = '🍅';
            if (lower.contains('chilli') ||
                lower.contains('chili') ||
                lower.contains('pepper')) {
              emoji = '🌶️';
            }
            if (lower.contains('paneer') || lower.contains('cheese')) {
              emoji = '🧀';
            }
            if (lower.contains('rice') ||
                lower.contains('dosa') ||
                lower.contains('batter') ||
                lower.contains('flour')) {
              emoji = '🌾';
            }
            if (lower.contains('coriander') ||
                lower.contains('curry') ||
                lower.contains('mint') ||
                lower.contains('leaves')) {
              emoji = '🌿';
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    emoji,
                    style: const TextStyle(
                      fontFamilyFallback: SproutTypography.symbols,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ing,
                      style: TextStyle(
                        fontFamily: 'Karla',
                        color: primaryTextColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeModeProvider);
    final totalSteps = _activeRecipe.instructions.length;
    final progress = totalSteps > 0 ? (_currentStep + 1) / totalSteps : 1.0;

    final bgColor = _isLowLight
        ? SproutColors.nightCanvas
        : SproutColors.warmPaper;
    final surfaceColor = _isLowLight
        ? SproutColors.nightSurface
        : SproutColors.surface;
    final primaryTextColor = _isLowLight
        ? SproutColors.nightPrimaryInk
        : SproutColors.primaryInk;
    final secondaryTextColor = _isLowLight
        ? SproutColors.nightSecondaryInk
        : SproutColors.secondaryInk;
    final accentColor = _isLowLight
        ? SproutColors.nightAccent
        : SproutColors.sproutGreen;
    final borderColor = _isLowLight
        ? Colors.white.withValues(alpha: 0.12)
        : SproutColors.sage.withValues(alpha: 0.3);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final ok = await _confirmExitCooking();
        if (ok && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // --- CLEANED TOP BAR: Exit [✕] | Centered STEP X OF Y + Recipe Title | Language Switcher ---
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12.0,
                      vertical: 8.0,
                    ),
                    child: Row(
                      children: [
                        // Exit Button in modern tactile circle
                        SproutBouncyTap(
                          onTap: () async {
                            final ok = await _confirmExitCooking();
                            if (ok && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: borderColor,
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: _isLowLight ? 0.2 : 0.04,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 19,
                              color: primaryTextColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Centered Step Counter with subtle Recipe Title Subtitle (removes redundant pill below)
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'STEP ${_currentStep + 1} OF $totalSteps',
                                  style: TextStyle(
                                    fontFamily: 'Karla',
                                    color: accentColor,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _activeRecipe.displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Karla',
                                  color: secondaryTextColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Language Switcher Pill [ 🌐 EN | HI ]
                        _buildLanguageSwitcherPill(
                          surfaceColor,
                          borderColor,
                          accentColor,
                          secondaryTextColor,
                        ),
                      ],
                    ),
                  ),

                  // Smooth Animated Rounded Step Progress Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: progress),
                      duration: SproutMotion.scaled(
                        context,
                        const Duration(milliseconds: 200),
                      ),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedValue, _) {
                        return Semantics(
                          label: 'Cooking progress',
                          value: '${(animatedValue * 100).round()}%',
                          child: Row(
                            children: List.generate(
                              totalSteps.clamp(1, 16),
                              (i) => Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: LinearProgressIndicator(
                                    value:
                                        (animatedValue *
                                                    totalSteps.clamp(1, 16) -
                                                i)
                                            .clamp(0.0, 1.0),
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(8),
                                    color: accentColor,
                                    backgroundColor: accentColor.withValues(
                                      alpha: .15,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Morphed Sticky Top Timer
                  if (_isTimerMorphedToTop &&
                      (_timerTotalSeconds > 0 || _isTimerRunning))
                    _buildMorphedTopTimer(
                      surfaceColor,
                      accentColor,
                      borderColor,
                      secondaryTextColor,
                      primaryTextColor,
                    ),

                  // Section 6.2: Concurrent Multi-Timer Strip (isolated ValueNotifier rebuilds)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: MultiTimerBar(
                      controller: _multiTimerController,
                      surfaceColor: surfaceColor,
                      accentColor: accentColor,
                      borderColor: borderColor,
                      primaryTextColor: primaryTextColor,
                      secondaryTextColor: secondaryTextColor,
                    ),
                  ),

                  // Main Step Carousel (Illustrated Cookbook Style)
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: totalSteps,
                      onPageChanged: _onStepChanged,
                      itemBuilder: (context, index) {
                        final rawStepText = _activeRecipe.instructions[index];
                        final actionTitle = _getActionTitle(rawStepText);
                        final cleanedStepText = _cleanStepInstruction(
                          rawStepText,
                        );
                        final actionBlocks = _extractActionBlocks(
                          cleanedStepText,
                        );

                        return SproutFadeSlideIn(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20.0,
                              vertical: 8.0,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    8,
                                    8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: [
                                      SproutTint.mango,
                                      SproutTint.mint,
                                      SproutTint.peach,
                                    ][index % 3].of(context),
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      // Left: Editorial Serif Action Title + Brush Stroke (height 14, BoxFit.contain)
                                      Expanded(
                                        flex: 6,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              actionTitle,
                                              style: TextStyle(
                                                fontFamily: 'Fraunces',
                                                color: primaryTextColor,
                                                fontSize: 26,
                                                height: 1.18,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Image.asset(
                                              SproutAssets.stylingStroke1,
                                              width: 130,
                                              height: 14,
                                              fit: BoxFit.contain,
                                              color: SproutColors.sage
                                                  .withValues(alpha: 0.85),
                                            ),
                                          ],
                                        ),
                                      ),

                                      const SizedBox(width: 8),

                                      // Right: Mascot Sprout Cooking in Pan Illustration
                                      Expanded(
                                        flex: 5,
                                        child: const LivingSprout(
                                          SproutAssets.mascotCooking,
                                          size: 120,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 20),

                                // Open Step Instruction Area (Unboxed with ample breathing room)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Instruction Text (Tap to expand modal if long)
                                          Expanded(
                                            child: SproutBouncyTap(
                                              onTap: () {
                                                _showExpandedInstructionModal(
                                                  context,
                                                  index + 1,
                                                  actionTitle,
                                                  cleanedStepText,
                                                  actionBlocks,
                                                  surfaceColor,
                                                  primaryTextColor,
                                                  secondaryTextColor,
                                                  accentColor,
                                                  borderColor,
                                                );
                                              },
                                              child: Text(
                                                cleanedStepText,
                                                style:
                                                    SproutTypography.body(
                                                      color: primaryTextColor,
                                                    ).copyWith(
                                                      fontSize: 19,
                                                      height: 1.52,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      // Step At-a-Glance Chips: Ingredients & Heat Level
                                      _buildStepAtAGlanceChips(
                                        cleanedStepText,
                                        primaryTextColor,
                                        accentColor,
                                      ),
                                    ],
                                  ),
                                ),

                                if (!_isTimerMorphedToTop &&
                                    index == _currentStep &&
                                    _timerSecondsRemaining > 0)
                                  _stepClock(accentColor),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Bottom Navigation Controls: Back Button + Next Step
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Row(
                      children: [
                        if (_currentStep > 0) ...[
                          SproutBouncyTap(
                            onTap: () {
                              _goToStep(_currentStep - 1);
                            },
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: borderColor,
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: _isLowLight ? 0.2 : 0.03,
                                    ),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 22,
                                color: primaryTextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Tooltip(
                          message: 'Add cooking timer',
                          child: SproutBouncyTap(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              MultiTimerBar.showAddTimerSheet(
                                context,
                                controller: _multiTimerController,
                              );
                            },
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: borderColor,
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: _isLowLight ? 0.2 : 0.03,
                                    ),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.add_alarm_rounded,
                                size: 22,
                                color: accentColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SproutBouncyTap(
                            onTap: () {
                              if (_currentStep < totalSteps - 1) {
                                _goToStep(_currentStep + 1);
                              } else {
                                _completeCooking();
                              }
                            },
                            child: Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: SproutColors.sproutGreen,
                                borderRadius: BorderRadius.circular(27),
                                boxShadow: [
                                  BoxShadow(
                                    color: SproutColors.sproutGreen.withValues(
                                      alpha: 0.3,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _currentStep == totalSteps - 1
                                          ? (_currentLanguage == 'hi'
                                                ? 'पकाना पूरा हुआ ✓'
                                                : 'Complete Recipe ✓')
                                          : (_currentLanguage == 'hi'
                                                ? 'अगला चरण →'
                                                : 'Next Step →'),
                                      style: const TextStyle(
                                        fontFamily: "Karla",
                                        fontFamilyFallback:
                                            SproutTypography.symbols,
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(int totalSecs) {
    final m = totalSecs ~/ 60;
    final s = totalSecs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
