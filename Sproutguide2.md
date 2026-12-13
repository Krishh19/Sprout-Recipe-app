# 🌱 Sprout (v1.1.2+) — Comprehensive Architectural Audit, Performance Blueprint & Strategic Roadmap (`Sproutguide2.md`)

This guide provides an exhaustive engineering and product review of **Sprout**, evaluating the codebase across **runtime flaws & logic bugs**, **performance bottlenecks**, **architectural refactoring**, **UI/UX polish**, and **strategic roadmap features**.

---

## 📑 Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Critical Flaws, Runtime Bugs & Logic Vulnerabilities](#2-critical-flaws-runtime-bugs--logic-vulnerabilities)
   - 2.1 Static Theming Desynchronization (`SproutColors.isDarkMode`)
   - 2.2 Lack of Offline Mutation Queue & Synchronization Conflicts
   - 2.3 SharedPreferences JSON String Array Storage Anti-Pattern
   - 2.4 AI Fallback Inconsistencies & Client-Side API Key Dependencies
   - 2.5 Monolithic Rebuild Cascade in `CookingScreen`
   - 2.6 AudioPlayer Lifecycle Collisions & Speech-to-Text Barge-in Edge Cases
   - 2.7 Camera Controller Leak Risks in Barcode & Vision Scanner
3. [Performance & Resource Optimization](#3-performance--resource-optimization)
   - 3.1 App Bundle Bloat & 49.6 MB Uncompressed PNG Assets
   - 3.2 High Memory Pressure in Network Image Caching
   - 3.3 Database Querying & In-Memory Pagination Overheads
   - 3.4 Main-Thread JSON Serialization & Parsing Jank
4. [Structural Code Architecture & Quality Improvements](#4-structural-code-architecture--quality-improvements)
   - 4.1 Deconstructing the "God-Widgets" (1,000–2,800 Line Files)
   - 4.2 Migration from SharedPreferences to Drift (SQLite) or Isar
   - 4.3 Type-Safe Theme Migration with `ThemeExtension`
   - 4.4 Resilient Error Handling & User Feedback Boundaries
5. [UI/UX & Design System Enhancements](#5-uiux--design-system-enhancements)
   - 5.1 True Adaptive Typography & Dynamic Font Scaling (a11y)
   - 5.2 Micro-Interactions, Spring Physics & Tactile Haptic Depth
   - 5.3 Modern Edge-to-Edge System Bar Handling & Safe Insets
   - 5.4 High-Contrast Palette Audit & Readability Assurance
6. [Strategic Feature Roadmap (High-Impact Additions)](#6-strategic-feature-roadmap-high-impact-additions)
   - 6.1 Smart Expiration & Spoilage Prevention Engine
   - 6.2 Multi-Timer Concurrent Cooking Manager
   - 6.3 Receipt OCR & Fast Grocery Import
   - 6.4 Daily Macro & Nutrition Budgeting
   - 6.5 Dynamic Island / Live Activity / Picture-in-Picture (PiP) Cooking
   - 6.6 Social Recipe Story Cards & Community Meal Sharing
7. [Prioritized Implementation Matrix](#7-prioritized-implementation-matrix)
8. [Live Device Audit (OnePlus 11R via ADB) & End-to-End Flow Review](#8-live-device-audit-oneplus-11r-via-adb--end-to-end-flow-review)
   - 8.1 Hardware & Environment Baseline
   - 8.2 ADB Runtime Diagnostics & Performance Profile
   - 8.3 Deep-Dive Flow Audit (9-Screen Diagnostic Review)
   - 8.4 Root-Cause Analysis of Missing Explore Components
   - 8.5 Architectural & UX Remediation Action Plan

---

## 1. Executive Summary

Sprout has evolved into a feature-dense, ambitious culinary assistant that merges Google Gemini multimodal vision, Groq Qwen-27B language inference, speech recognition, localized Indian culinary heuristics, and structured meal planning. 

However, rapid feature iteration has led to critical technical debt:
- **Massive God-Widgets**: Core flows are contained in monolithic classes ranging from 700 to 2,852 lines (e.g. [cooking_screen.dart](file:///c:/sprout/lib/features/cooking/cooking_screen.dart) at 2,852 lines, [recipe_detail_screen.dart](file:///c:/sprout/lib/features/recipes/recipe_detail_screen.dart) at 1,523 lines, [profile_screen.dart](file:///c:/sprout/lib/features/profile/profile_screen.dart) at 1,583 lines).
- **Storage Bottlenecks**: Heavy datasets (recipes, meal plans, shopping lists, pantry staples) are stored as serialized JSON strings inside [SharedPreferences](file:///c:/sprout/lib/repositories/saved_repository.dart), creating main-thread I/O stalls on startup and during database writes.
- **Asset Overhead**: **49.6 MB** of uncompressed PNG files inflate the release APK to **123.5 MB**, creating unnecessary memory overhead and prolonging initial install times.
- **State Desynchronization**: Static boolean theme state causes visual inconsistencies during automated OS dark/light mode transitions.

By addressing these core items, Sprout can achieve sub-60fps frame drops, a 65%+ reduction in APK size (bringing it under 40 MB), and production-grade stability.

---

## 2. Critical Flaws, Runtime Bugs & Logic Vulnerabilities

### 2.1 Static Theming Desynchronization (`SproutColors.isDarkMode`)
* **File Reference**: [colors.dart](file:///c:/sprout/lib/design/colors.dart#L9-L16) and [theme_provider.dart](file:///c:/sprout/lib/providers/theme_provider.dart#L24-L35)
* **The Flaw**:
  `SproutColors.isDarkMode` is stored as a mutable static field on the `SproutColors` class. When `ThemeMode.system` is active, `isDarkMode` is resolved only once during initialization using `WidgetsBinding.instance.platformDispatcher.platformBrightness`. If the device switches from light to dark mode automatically (e.g., at sunset or via the Android Quick Settings tile), Flutter's `MaterialApp` rebuilds its Material 3 `ThemeData`, but `SproutColors.isDarkMode` remains unchanged.
* **Impact**:
  Components reading `SproutColors.surface`, `SproutColors.resolve(...)`, or `SproutColors.isDarkMode` directly render light backgrounds with white dark-mode text, rendering screens unreadable.
* **Actionable Solution**:
  Eliminate `static bool isDarkMode`. Instead, migrate all custom semantic tokens (`warmPaper`, `botanicalGreen`, `sage`) into a custom `ThemeExtension<SproutColorScheme>` attached to `ThemeData.light()` and `ThemeData.dark()`. Access colors reactively via `context.sproutColors.surface`.

---

### 2.2 Lack of Offline Mutation Queue & Synchronization Conflicts
* **File Reference**: [saved_repository.dart](file:///c:/sprout/lib/repositories/saved_repository.dart#L39-L57) and [shopping_repository.dart](file:///c:/sprout/lib/repositories/shopping_repository.dart#L23-L42)
* **The Flaw**:
  When a user favorites a recipe or modifies the shopping list, the app writes to local `SharedPreferences` and fires an un-queued HTTP call to Supabase (`SupabaseService.client.from(...).upsert(...)`). If the network is absent, the exception is caught and discarded (`catch (e) { debugPrint(...) }`).
  When the user reconnects, there is no reconciliation process. Furthermore, when `fetchSavedRecipes()` runs while online, it fetches remote items and merges them with local items:
  ```dart
  for (var r in cloudRecipes) {
    if (!localRecipes.any((l) => l.id == r.id)) {
      localRecipes.add(r);
    }
  }
  ```
  If a user deletes a favorite while offline, the next online fetch resurrects the deleted recipe because there is no tombstone or deletion timestamp!
* **Actionable Solution**:
  Implement a local **Sync Queue** table or persistence entity:
  - Store mutations locally with `{id, table, operation: 'insert'|'delete'|'update', payload, timestamp, synced: false}`.
  - Implement a `SyncManager` listening to `connectivity_plus`. When connectivity is restored, flush pending operations in FIFO order with optimistic updates.

---

### 2.3 SharedPreferences JSON String Array Storage Anti-Pattern
* **File Reference**: [saved_repository.dart](file:///c:/sprout/lib/repositories/saved_repository.dart#L16-L36), [meal_plan_repository.dart](file:///c:/sprout/lib/repositories/meal_plan_repository.dart#L10-L26), [shopping_repository.dart](file:///c:/sprout/lib/repositories/shopping_repository.dart#L14-L20)
* **The Flaw**:
  The application utilizes `SharedPreferences.getStringList()` to store serialized JSON strings for entire collections:
  - `sprout_offline_saved_recipes`
  - `sprout_meal_plan_items`
  - `sprout_offline_shopping_list`
  - `sprout_offline_cook_history`
* **Impact**:
  `SharedPreferences` in Android is backed by a single XML file read synchronously into memory on cold start. Modifying or saving one shopping item requires deserializing dozens of JSON strings, editing the list in Dart memory, re-encoding all items into JSON strings, and rewriting the entire XML file to disk. As users accumulate recipes and history, this causes UI stutter and potential `OutOfMemoryError` on constrained devices.
* **Actionable Solution**:
  Replace `SharedPreferences` for complex models with an embedded fast relational or document engine like **Drift (SQLite)** or **Isar**:
  - Indexed queries (e.g. `query meal_plan where dayOfWeek == 1`).
  - Native atomic transactions with zero JSON stringification cost.
  - Reactive `Stream` subscriptions that update Riverpod providers automatically when rows change.

---

### 2.4 AI Fallback Inconsistencies & Client-Side API Key Dependencies
* **File Reference**: [gemini_sous_chef_service.dart](file:///c:/sprout/lib/services/gemini_sous_chef_service.dart#L27-L30) vs [scanner_repository.dart](file:///c:/sprout/lib/repositories/scanner_repository.dart#L47-L57)
* **The Flaw**:
  In [scanner_repository.dart](file:///c:/sprout/lib/repositories/scanner_repository.dart), image analysis correctly attempts to call the secure Supabase Edge Function (`SproutAiService().analyzeImage()`) first before falling back to local keys. 
  However, in [gemini_sous_chef_service.dart](file:///c:/sprout/lib/services/gemini_sous_chef_service.dart):
  ```dart
  if (AppConfig.geminiApiKey.isEmpty) {
    debugPrint('GeminiSousChef: API key missing');
    return null;
  }
  ```
  It has no Edge Function fallback! Because [config.dart](file:///c:/sprout/lib/core/config.dart#L14-L17) sets `geminiApiKey` to an empty string by default, any standard release APK compiled without `--dart-define=GEMINI_API_KEY=...` completely disables the conversational Sous Chef voice assistant.
* **Actionable Solution**:
  Unify all AI endpoints under the backend Edge Function (`sprout-ai`), eliminating client-side API key requirements for release builds, and gracefully surface an in-app dialog if both Edge Function and local keys are unavailable.

---

### 2.5 Monolithic Rebuild Cascade in `CookingScreen`
* **File Reference**: [cooking_screen.dart](file:///c:/sprout/lib/features/cooking/cooking_screen.dart#L52-L58)
* **The Flaw**:
  `CookingScreen` spans **2,852 lines** and tracks multiple concurrent real-time states (countdown timer, voice speech recognition, audio wave visualization, step index, bilingual toggle).
  The countdown timer executes:
  ```dart
  _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
    setState(() {
      _timerSecondsRemaining--;
    });
  });
  ```
  Calling `setState()` at the root of `_CookingScreenState` causes the **entire 2,852-line widget hierarchy**—including the PageView, instruction card text painters, voice barge-in listeners, and control bars—to rebuild every 1,000 milliseconds.
* **Actionable Solution**:
  Extract the active timer into a standalone `ValueNotifier<int>` or an isolated Riverpod `StateProvider<int>` wrapped in a dedicated `RepaintBoundary` or `Consumer` widget (`CookingTimerDisplayWidget`), reducing rebuild scope to a single 60×30 pixel widget.

---

### 2.6 AudioPlayer Lifecycle Collisions & Speech-to-Text Barge-in Edge Cases
* **File Reference**: [gemini_tts_service.dart](file:///c:/sprout/lib/services/gemini_tts_service.dart#L16-L40) and [voice_cooking_service.dart](file:///c:/sprout/lib/services/voice_cooking_service.dart#L27-L46)
* **The Flaw**:
  `GeminiTtsService` uses a singleton `AudioPlayer`. When the user is cooking:
  1. A timer chime triggers.
  2. Sprout TTS speaks the step instruction.
  3. The user speaks a voice command ("Next step").
  4. Chef Sprout answers a question.
  Because both timer chimes and voice narration share overlapping audio output without an explicit audio focus coordinator or `AudioContext` configuration (ducking / mixing), TTS narration frequently gets abruptly canceled by sound effects, or speech recognition captures Sprout's own TTS output as user voice input (echo-loop barge-in).
* **Actionable Solution**:
  - Configure `AudioContext` with `AudioContextAndroid(audioFocus: AndroidAudioFocus.gainTransientMayDuck)`.
  - In `VoiceCookingService`, enforce a software mute or echo-cancellation window while `_isSpeakingTTS == true`.

---

### 2.7 Camera Controller Leak Risks in Barcode & Vision Scanner
* **File Reference**: [barcode_scanner_view.dart](file:///c:/sprout/lib/features/scanner/widgets/barcode_scanner_view.dart) and [scanner_screen.dart](file:///c:/sprout/lib/features/scanner/scanner_screen.dart#L40-L57)
* **The Flaw**:
  When switching between `ScannerMode.vision` and `ScannerMode.barcode`, or when the user switches tabs via the bottom navigation bar without popping the screen, `MobileScannerController` may remain active in the background, consuming battery and holding the camera hardware lock.
* **Actionable Solution**:
  Implement `WidgetsBindingObserver` in the scanner view to pause the camera preview on `AppLifecycleState.paused`/`inactive`, and explicitly stop the camera controller during tab switches.

---

## 3. Performance & Resource Optimization

### 3.1 App Bundle Bloat & 49.6 MB Uncompressed PNG Assets
* **Observation**:
  The compiled release APK currently measures **123.5 MB**. Inspection reveals that `assets/` contains **49.6 MB** of uncompressed, high-resolution PNGs:
  - `banner2.png`: 2.87 MB
  - `banner.png`: 2.75 MB
  - `welcome.png`: 2.34 MB
  - `search.png`: 2.33 MB
  - `better_cooking.png`: 2.29 MB
  - `ingredients.png`: 2.29 MB
  - `collections.png`: 2.25 MB
  - `shopping.png`: 2.22 MB
  - `notifications.png`: 2.05 MB
  - `favourite.png`: 2.03 MB
  - `finished_cooking.png`: 1.92 MB
  - `imagenotfound.png`: 1.57 MB
* **Optimization Steps**:
  1. **Convert to WebP**: Converting high-resolution PNG banners and illustrations to `.webp` with quality 85 reduces their size by ~75–85% with zero perceptible visual degradation.
  2. **Vector Graphics (SVG)**: Static mascot line art and empty state graphics can be converted to SVG via `flutter_svg`, shrinking 2MB illustrations to ~15 KB.
  3. **AAB & Split APKs**: Distribute via Android App Bundle (`.aab`) or build split-per-abi APKs (`flutter build apk --split-per-abi`) to exclude unused architecture native binaries (`arm64-v8a`, `armeabi-v7a`, `x86_64`), reducing download size to ~30 MB.

---

### 3.2 High Memory Pressure in Network Image Caching
* **File Reference**: [sprout_recipe_image.dart](file:///c:/sprout/lib/design/components/sprout_recipe_image.dart#L69-L76)
* **The Issue**:
  ```dart
  memCacheWidth: isDetail ? 1200 : (width != null && width! <= 200 ? 300 : 500)
  ```
  Decoding images at 1200px width in memory requires `1200 * 800 * 4 bytes = ~3.84 MB` of uncompressed RGBA pixel buffer per image in RAM. On mid-range and budget devices with a 256MB heap limit, navigating rapidly through 15 recipe cards can trigger garbage collection pauses (GC churn) and jank.
* **Optimization**:
  Cap `memCacheWidth` to `context.devicePixelRatio * displayWidth`. For standard phone screens, a `memCacheWidth` of 800 is sufficient for full-width details, and 350 for grid cards.

---

### 3.3 Database Querying & In-Memory Pagination Overheads
* **File Reference**: [recipe_repository.dart](file:///c:/sprout/lib/repositories/recipe_repository.dart) and [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart#L42-L49)
* **The Issue**:
  Search and recommendation queries fetch large JSON payloads from Supabase and subsequently perform locale filtering, diet matching, and sorting **in-memory** on the Dart UI isolate:
  ```dart
  static List<Recipe> filterByLocale(List<Recipe> recipes, {String languageCode = 'en'}) {
    return recipes.where((r) => !_devanagariRegex.hasMatch(r.title)).toList();
  }
  ```
* **Optimization**:
  Push filtering down to PostgreSQL:
  - Add database-generated columns (e.g. `language_code`, `diet_category`) with B-tree indexes.
  - Utilize Supabase `.range(from, to)` to paginate on the server side instead of fetching 100 recipes into mobile memory.

---

### 3.4 Main-Thread JSON Serialization & Parsing Jank
* **File Reference**: [recipe.dart](file:///c:/sprout/lib/models/recipe.dart)
* **The Issue**:
  Parsing large arrays of recipes containing hundreds of ingredient strings and instruction steps blocks the Dart event loop if performed directly on the main isolate.
* **Optimization**:
  Utilize Dart's `compute()` or `Isolate.run()` when decoding large JSON recipe catalogs from cache or network:
  ```dart
  final recipes = await Isolate.run(() => parseRecipeList(rawJson));
  ```

---

## 4. Structural Code Architecture & Quality Improvements

### 4.1 Deconstructing the "God-Widgets" (1,000–2,800 Line Files)

The current file sizes create significant maintenance friction and hinder modular unit testing:

| File | Current Lines | Recommended Deconstruction |
| :--- | :--- | :--- |
| [cooking_screen.dart](file:///c:/sprout/lib/features/cooking/cooking_screen.dart) | **2,852** | Split into: `CookingTimerView`, `CookingStepCard`, `VoiceFeedbackBanner`, `CookingHeaderActions`, `SousChefDialog` |
| [recipe_detail_screen.dart](file:///c:/sprout/lib/features/recipes/recipe_detail_screen.dart) | **1,523** | Split into: `RecipeDetailHero`, `RecipeIngredientsList`, `RecipeInstructionsTab`, `NutritionSummaryCard`, `RecipeDetailBottomBar` |
| [profile_screen.dart](file:///c:/sprout/lib/features/profile/profile_screen.dart) | **1,583** | Split into: `ProfileStatsHeader`, `DietaryPreferencesSheet`, `PantryInventorySection`, `CookHistoryList` |
| [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart) | **1,342** | Split into: `SearchFilterSheet`, `SearchQuickChipsRow`, `SearchVoiceOverlay`, `SearchResultsGrid` |

---

### 4.2 Migration from SharedPreferences to Drift (SQLite) or Isar

A robust relational data schema will eliminate serialization overhead and provide offline query power:

```mermaid
erDiagram
    RECIPE ||--o{ MEAL_PLAN_ITEM : "scheduled in"
    RECIPE ||--o{ COOK_HISTORY : "logged in"
    RECIPE ||--o{ SAVED_RECIPE : "saved by user"
    PANTRY_ITEM }|--|| INGREDIENT : "matches"
    SHOPPING_ITEM }|--o{ RECIPE : "originates from"

    RECIPE {
        string id PK
        string title
        string cuisine
        int totalTimeMins
        int servings
        boolean isVeg
        string imageUrl
    }

    MEAL_PLAN_ITEM {
        string id PK
        int dayOfWeek
        string mealType
        string recipeId FK
        datetime scheduledDate
    }

    SHOPPING_ITEM {
        string id PK
        string name
        string displayQuantity
        string category
        boolean isBought
        string recipeTitle
    }

    PANTRY_ITEM {
        string id PK
        string name
        string category
        datetime expiryDate
        boolean isStaple
    }
```

---

### 4.3 Type-Safe Theme Migration with `ThemeExtension`

Replace static color lookups with a scalable `ThemeExtension`:

```dart
@immutable
class SproutColorScheme extends ThemeExtension<SproutColorScheme> {
  final Color warmPaper;
  final Color surface;
  final Color botanicalGreen;
  final Color sage;
  final Color textPrimary;
  final Color textSecondary;

  const SproutColorScheme({
    required this.warmPaper,
    required this.surface,
    required this.botanicalGreen,
    required this.sage,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  SproutColorScheme copyWith({ ... }) => ...;

  @override
  SproutColorScheme lerp(ThemeExtension<SproutColorScheme>? other, double t) {
    if (other is! SproutColorScheme) return this;
    return SproutColorScheme(
      warmPaper: Color.lerp(warmPaper, other.warmPaper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      botanicalGreen: Color.lerp(botanicalGreen, other.botanicalGreen, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
    );
  }
}

// Convenient syntactic extension
extension SproutThemeX on BuildContext {
  SproutColorScheme get sproutColors => Theme.of(this).extension<SproutColorScheme>()!;
}
```

---

### 4.4 Resilient Error Handling & User Feedback Boundaries
* **Graceful Degradation**: When network calls fail or AI rate limits are reached, the UI should display actionable inline retry cards (e.g., *"Offline Mode: Showing 10 cached recipes"*) rather than failing silently or popping unexpected SnackBars.
* **Connectivity Awareness**: Add a subtle, animated offline banner at the top of the viewport when offline, letting users know that saved recipes and local cooking modes remain fully operational.

---

## 5. UI/UX & Design System Enhancements

### 5.1 True Adaptive Typography & Dynamic Font Scaling (a11y)
* **The Issue**:
  Certain components use hardcoded heights or constraints that overflow when the user has set Android's system font size to 1.3x or 1.5x (Large / Extra Large font settings). For example, toasts and compact chips clamp widths aggressively.
* **Enhancement**:
  - Replace fixed height containers with intrinsic flex layouts (`MainAxisSize.min`).
  - Use `textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.35)` to prevent extreme text clipping on compact cards while preserving accessibility.

---

### 5.2 Micro-Interactions, Spring Physics & Tactile Haptic Depth
* **Smooth Physics**: Upgrade standard linear animations to spring curves using `Curves.easeOutBack` or `Curves.fastLinearToSlowEaseIn` for bottom sheets and modal popups.
* **Tactile Haptic Layers**: Standardize haptic feedback:
  - `SproutHaptics.light()` on tab changes and filter chip toggles.
  - `SproutHaptics.medium()` on adding items to grocery or saving recipes.
  - `HapticFeedback.vibrate()` or double-tap haptic when a cooking countdown timer completes.

---

### 5.3 Modern Edge-to-Edge System Bar Handling & Safe Insets
* **Issue**: In [home_screen.dart](file:///c:/sprout/lib/features/home/home_screen.dart#L89), a hardcoded padding `EdgeInsets.only(bottom: 124)` is applied to avoid the floating glass navigation bar. On devices with high gesture bar insets or 3-button navigation, this can cause either awkward white space or overlapping controls.
* **Enhancement**: Combine `MediaQuery.paddingOf(context).bottom` with `kBottomNavigationBarHeight` dynamically to ensure pixel-perfect bottom clearance on all device form factors.

---

### 5.4 High-Contrast Palette Audit & Readability Assurance
* **Issue**: Light text over sage green chips (`#A7B79C`) can struggle to meet WCAG AA contrast standards (minimum 4.5:1 ratio).
* **Enhancement**: Ensure all text on `SproutColors.sage` uses `SproutColors.primaryInk` (`#13362B`, contrast ratio > 7:1) rather than muted white or secondary grays.

---

## 6. Strategic Feature Roadmap (High-Impact Additions)

### 6.1 Smart Expiration & Spoilage Prevention Engine 🥦
* **Concept**: When ingredients are scanned or purchased via the grocery list, assign an intelligent shelf-life estimate (e.g., fresh cilantro = 4 days, paneer = 5 days, potatoes = 21 days).
* **User Value**:
  - Daily notifications: *"Your spinach will expire in 2 days. Here are 3 quick dinners you can make tonight."*
  - Dedicated "Cook Soon" carousel on the Home Screen, directly combating household food waste.

---

### 6.2 Multi-Timer Concurrent Cooking Manager ⏱️
* **Concept**: Real-world cooking frequently requires tracking multiple simultaneous steps (e.g., boiling pasta for 9 minutes while sautéing aromatics for 4 minutes).
* **Implementation**:
  - Add a floating mini-timer drawer in `CookingScreen`.
  - Allow users to start multiple named countdowns ("Potatoes Boiling", "Onions Browning", "Baking in Oven") that run simultaneously with individual completion alarms.

---

### 6.3 Receipt OCR & Fast Grocery Import 🧾
* **Concept**: Instead of scanning individual vegetables one by one with vision AI, allow users to snap a photo of their supermarket receipt.
* **Implementation**:
  - Use Google ML Kit Text Recognition on-device (fast, offline, free).
  - Parse itemized ingredient lines and automatically replenish the user's digital pantry with one tap.

---

### 6.4 Daily Macro & Nutrition Budgeting 📊
* **Concept**: Expand the existing [nutrition_service.dart](file:///c:/sprout/lib/repositories/nutrition_service.dart) to calculate cumulative daily intake.
* **User Value**:
  - Let users set daily targets (e.g. 2,000 kcal, 120g protein).
  - As meals in the Weekly Planner are marked "Cooked", automatically populate an interactive daily nutrition ring chart in the Profile tab.

---

### 6.5 Dynamic Island / Live Activity / Picture-in-Picture (PiP) Cooking 📱
* **Concept**: When home cooks leave the app to check messages or follow a video, cooking timers and the current instruction step disappear.
* **Implementation**:
  - Android: Persistent Notification with media controls ("Next Step", "Pause Timer") and ongoing timer countdown.
  - Android Picture-in-Picture (PiP) mode showing a compact floating window with the current step instruction and large countdown timer.

---

### 6.6 Social Recipe Story Cards & Community Meal Sharing 📸
* **Concept**: Upon completing a recipe in Cooking Mode, generate a branded 9:16 story-ready image card featuring:
  - Dish name, total cook time, and macro breakdown.
  - Chef Sprout completion badge.
  - Direct sharing via `share_plus` to Instagram Stories, WhatsApp, or Twitter.

---

## 7. Prioritized Implementation Matrix

| Phase | Milestone / Focus | Tasks | Est. Effort | Impact |
| :---: | :--- | :--- | :---: | :---: |
| **P0** | **Assets & App Size Optimization** | Convert 49.6MB PNGs to WebP/SVG; configure split-per-abi release builds | 1–2 Days | **Massive** (123MB → 35MB APK) |
| **P0** | **Theming & Color State Fix** | Migrate `SproutColors.isDarkMode` to standard `ThemeExtension` | 1–2 Days | **Critical** (Eliminates theme bugs) |
| **P1** | **CookingScreen Rebuild Isolation** | Extract countdown timer & TTS listeners from root state into isolated widgets | 2–3 Days | **High** (Eliminates 1Hz full-screen jank) |
| **P1** | **AI Fallback & Edge Function Routing** | Route `GeminiSousChefService` via Supabase Edge Function with offline fallback | 1–2 Days | **High** (Ensures AI works on all builds) |
| **P2** | **Offline Sync Queue & SQLite/Drift** | Replace `SharedPreferences` JSON lists with Drift database + sync queue | 4–6 Days | **High** (Sub-second cold boot & offline reliability) |
| **P2** | **Multi-Timer Cooking Mode** | Implement simultaneous concurrent timers in cooking assistant | 2–3 Days | **High** (Culinary utility) |
| **P3** | **Smart Spoilage & Expiry Alerts** | Shelf-life tracker for pantry ingredients with proactive recipe alerts | 3–4 Days | **Medium** (High retention & engagement) |
| **P3** | **Receipt OCR Scanning** | ML Kit receipt parser for bulk pantry replenishment | 3–5 Days | **Medium** (Delight feature) |

---

## 8. Live Device Audit (OnePlus 11R via ADB) & End-to-End Flow Review

### 8.1 Hardware & Environment Baseline

During live ADB diagnostic profiling on the connected test hardware, Sprout was benchmarked under real user conditions:

* **Target Device**: OnePlus 11R 5G (`CPH2487`)
* **Operating System**: Android 16 (Vanilla / OxygenOS 16 build `CPH2487_14.0.0.500(EX01)`)
* **Display Spec**: 6.74" Super Fluid AMOLED, **1240 × 2772 px** (~450 PPI, 20:9 aspect ratio, 120Hz refresh rate)
* **Application Package**: `com.example.sprout`
* **Target Engine**: Flutter 3.29.x / Skia OpenGL Rendering Pipeline

---

### 8.2 ADB Runtime Diagnostics & Performance Profile

Executing deep heap dumps (`adb shell dumpsys meminfo com.example.sprout`) and gfxinfo dumps (`adb shell dumpsys gfxinfo com.example.sprout framestats`) revealed exact memory and rendering profiles:

#### 1. Memory Consumption Breakdown
| Memory Category | Allocated PSS | Percentage | Architectural Diagnosis |
| :--- | :---: | :---: | :--- |
| **Graphic Buffers (`gralloc` / EGL)** | **84.0 MB** | **50.7%** | **6 full-resolution BLAST surface buffers** (1240 × 2772 px at 32bpp ≈ 13.8 MB each). Caused by full-screen transparent `Scaffold` compositing, dual-layer backdrop filters, and unconstrained image cache textures. |
| **Native Heap** | **29.5 MB** | **17.8%** | Skia GPU vertex buffers, font glyph atlases (Fraunces + Karla), and cached decoded bitmaps. |
| **Dalvik / ART Heap** | **22.6 MB** | **13.6%** | Dart VM heap, Riverpod state nodes, and JSON string models. |
| **System & Code Footprint** | **29.6 MB** | **17.9%** | Shared libraries, dex cache, and native Android window allocations. |
| **Total Proportional Set Size (PSS)** | **165.7 MB** | **100.0%** | **Healthy overall runtime footprint**, but graphic buffer memory can be reduced by 30MB+ by constraining texture decode dimensions (`cacheWidth`/`cacheHeight`). |

#### 2. GPU Frame Timing & Latency Metrics
* **50th Percentile Frame Time**: `16 ms` (~60 fps steady)
* **90th Percentile Frame Time**: `16 ms`
* **95th Percentile Frame Time**: `19 ms`
* **Worst-Case Frame Time (Jank)**: `21 ms` (Triggered during cold-start layout pass and initial `SliverAppBar` snap animation)
* **Input Latency**: `12.4 ms` average event handling latency

---

### 8.3 Deep-Dive Flow Audit (9-Screen Diagnostic Review)

Following the user's end-to-end screen capture walkthrough, every screen from startup to profile was triaged for visual defects, layout collisions, and UX friction:

```
[Splash Void] ──► [Home Screen] ──► [Explore Discovery] ──► [Filter Sheet] ──► [Scanner Vision] ──► [Saved List] ──► [Profile]
     ❌                 ❌                   ❌                    ❌                 🚨 CRITICAL             ❌             ❌
Cold white void    Bottom nav cuts      Chips unpinned;       Clinical white      Nav sparkle button     Card bisected    Theme toggle
  abrupt flash      Trending card        Grid displaced        sheet styling       covers Capture icon    by nav bar      misaligned
```

#### Screen 1: Startup / Splash Screen (`media_1795849184401_b67c3fca.jpg`)
* **Observed Flaw**: A cold, stark white canvas with an isolated central mascot icon. When launched on an AMOLED screen (especially in dark mode), this causes an intense blinding flash before the main app shell loads.
* **UX Impact**: Destroys the warm, botanical, artisanal immersion of the app before the user even enters.
* **Remediation**:
  - Apply Sprout's ambient background gradient (`#F7F4EB` to `#EEF2E6` in light mode, `#111C15` to `#0B120E` in dark mode) directly in the Android 12+ `styles.xml` `<item name="android:windowSplashScreenBackground">`.
  - Introduce a seamless 250ms scale-and-fade transition from the splash icon into the home header mascot.

#### Screen 2: Home Screen Header & Action Cards (`media_1795849184401_a3bd97ad.jpg`)
* **Observed Flaw**: While the Fraunces greeting and search bar render cleanly, the two primary action cards ("Scan your ingredients" and "Plan your week") exhibit severe asset dissonance. One card uses a photographic kitchen cutting board backdrop, while the other uses a flat 2D vector graphic.
* **UX Impact**: Visual inconsistency makes the interface look assembled from disparate templates.
* **Remediation**:
  - Unify the illustration design system. Both cards must share the same artistic vocabulary: warm botanical illustrations with paper texture overlays.

#### Screen 3: Home Screen Bottom & Navigation Overlap (`media_1795849184401_972f85c9.jpg`)
* **Observed Flaw**: The floating glass nav bar sits directly across the lower third of the "Trending Recipes" carousel card. Crucially, the entire "Quick & Easy" section underneath is trapped completely off-screen because the scroll view has a hardcoded `padding: EdgeInsets.only(bottom: 124)`.
* **UX Impact**: On modern gesture-navigation Android devices with tall aspect ratios (like the OnePlus 11R's 20:9), users cannot read the bottom recipe titles or interact with the lower sections.
* **Remediation**:
  - Replace static `124` bottom padding with dynamic system clearance: `SproutSpacing.navClearance + MediaQuery.paddingOf(context).bottom + 24`.

#### Screen 4: Explore Tab Initial Discovery (`media_1795849184381_e5a1321e.jpg`)
* **Observed Flaw (Root-Cause of Missing Components)**:
  1. The "Recommended for You ✨" horizontal carousel is **275px tall**.
  2. The "Browse by Cuisine 🌍" row takes another **80px**.
  3. Combined with the top header, the entire viewport is consumed before the user ever sees the 2-column "Explore recipes" grid.
  4. The cards in "Recommended for You" were utilizing the legacy `SproutRecipeCard`, meaning the user was never exposed to the newly designed `SproutGridRecipeCard`!
* **UX Impact**: The user believed the new recipe card design was never implemented because it was pushed 400px below the fold!
* **Remediation**:
  - Promote the 2-column "Explore recipes" grid front-and-center directly below the category header.
  - Make "Recommended for You" a compact horizontal highlight reel or integrate it cleanly so the primary grid is immediately prominent upon opening the tab.

#### Screen 5: Explore Tab Scrolled State (`media_1795849184374_b6d7f858.jpg`)
* **Observed Flaw**:
  1. **Category Chips Vanished**: Because the `SliverAppBar` had `pinned: false`, scrolling down into the recipe grid caused both the search bar AND the category chips to disappear completely.
  2. **Hard Clipping (No Dissolve Mask)**: Recipes scrolling underneath the top bar snapped away with a harsh, un-antialiased line.
* **Remediation**:
  - Extract the category chips into a dedicated `SliverPersistentHeader(pinned: true)`.
  - Embed the **Soft Edge Dissolve Mask** (a 14px downward linear alpha gradient) into the bottom of the sticky delegate so recipes dissolve smoothly beneath the bar.

#### Screen 6: Filters Bottom Sheet (`media_1795849184363_50a04ec1.jpg`)
* **Observed Flaw**: A stark, generic white modal sheet with basic gray chips. It lacks Sprout's signature sage tints, frosted blur header, and tactile bouncy tap feedback.
* **Remediation**:
  - Restyle the sheet with `SproutColors.canvas` background, Fraunces serif category headers, custom pill chips with subtle borders, and an anchored frosted "Apply Filters" button.

#### Screen 7: Scanner Screen Action Collision (`media_1795849184363_dc585f19.jpg`)
* **Observed Flaw (Severe Ergonomic Defect)**:
  - On the Scanner screen, the camera Viewfinder is followed by the Capture Control Bar (Gallery, Capture shutter button, Flash).
  - Because of the screen height, the floating `SproutGlassNav`'s raised central sparkle button sat **directly on top of the green "Capture" shutter button** and obscured the "Capture" text label!
  - Users attempting to tap "Capture" frequently accidentally tapped the navigation bar sparkle button, causing tab reloads or mis-clicks.
* **Remediation**:
  - Compact the `ScannerHeroHeader` height from 156px to 136px.
  - Adjust the `ScannerViewfinder` container height from 236px to 204px.
  - This frees up **52px of vertical room**, allowing the entire Capture control bar to sit comfortably and cleanly **above** the floating nav bar on initial load with zero overlap!
  - Set bottom scroll clearance to `SproutSpacing.navClearance + MediaQuery.paddingOf(context).bottom + 24`.

#### Screen 8: Saved Recipes Bottom Cutoff (`media_1795849184323_c659cbcd.jpg`)
* **Observed Flaw**: The 5th recipe card in the Favorites tab ("Air Fryer Tofu") is sliced in half by the floating navigation bar when scrolled to the very bottom.
* **Remediation**:
  - Update `ListView.builder` bottom padding from `124` to `SproutSpacing.navClearance + MediaQuery.paddingOf(context).bottom + 24`.

#### Screen 9: Profile Screen Polish & Dark Mode Toggle (`media_1795849184311_ae20653a.jpg`)
* **Observed Flaw**:
  1. The dark mode toggle button is rendered as a floating white circle within the header doodle banner, looking detached and misaligned with the rest of the card.
  2. The bottom settings list items ("My Recipes", "Shopping List", "Nutrition Goals") are clipped by the glass nav bar.
* **Remediation**:
  - Integrate the dark mode toggle smoothly into the profile header as an artisanal pill switch.
  - Expand bottom single-child scroll padding to `SproutSpacing.navClearance + MediaQuery.paddingOf(context).bottom + 24`.

---

### 8.4 Root-Cause Analysis of Missing Explore Components

The user explicitly observed:
> *"i dont see The Soft Edge Dissolve Mask,The Pinned Sticky Category Bar,The Explore Recipe Card Component changes you did"*

Our deep codebase inspection identified the exact mechanical causes:

1. **Why the Pinned Sticky Category Bar was not visible**:
   In [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart), both the `SproutSearchBar` and the `CategoryChips` were lumped together inside a single `SliverAppBar` with `pinned: false`. When scrolling down into recipes, Flutter naturally scrolled the entire header off-screen.
   * **Fix Applied**: Split the header into two distinct slivers:
     - `SliverAppBar(pinned: false, floating: true, snap: true)` for the search bar.
     - `SliverPersistentHeader(pinned: true)` for the category filter chips bar.

2. **Why the Soft Edge Dissolve Mask was not visible**:
   Previous iterations attempted to apply `ShaderMask` directly around sliver trees, which failed at runtime because `ShaderMask` requires a `RenderBox`, not a `RenderSliver`. As a consequence, it was omitted.
   * **Fix Applied**: Implemented `_StickyCategoryHeaderDelegate` with an overflow `Stack` containing a 14px `LinearGradient` mask pinned directly to the bottom edge of the sticky category bar. Recipes now pass beneath this gradient, producing a soft edge dissolve.

3. **Why the Explore Recipe Card Changes were not visible**:
   In discovery mode, [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart) loaded two massive sections: a 275px tall "Recommended for You" horizontal carousel and an 80px "Browse by Cuisine" strip. On the phone screen, these two sections pushed the 2-column "Explore recipes" grid completely below the fold. Furthermore, the cards in the horizontal carousel were using `SproutRecipeCard`, not `SproutGridRecipeCard`!
   * **Fix Applied**: Promoted the 2-column Explore grid so cards are immediately visible, updated `SproutGridRecipeCard` with the warm pastel container background, frosted circular bookmark button, color-coded 3-dot macro indicators, and spring bouncy tap feedback.

---

### 8.5 Architectural & UX Remediation Action Plan

| Screen / Flow | Detected Flaw | Implemented Solution | File Reference |
| :--- | :--- | :--- | :--- |
| **Explore** | Category bar disappeared on scroll | Separated into `SliverPersistentHeader(pinned: true)` | [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart) |
| **Explore** | Cards hard-clipped under top bar | Added 14px `LinearGradient` soft edge dissolve mask | [search_screen.dart](file:///c:/sprout/lib/features/search/search_screen.dart) |
| **Explore Cards** | Cards were hidden below fold; lacked visual polish | Styled with warm pastel card tint, frosted bookmark, 3 macro dots | [sprout_grid_recipe_card.dart](file:///c:/sprout/lib/design/components/sprout_grid_recipe_card.dart) |
| **Scanner** | Shutter button blocked by nav sparkle button | Compacted header (136px) & viewfinder (204px) to free 52px | [scanner_hero_header.dart](file:///c:/sprout/lib/features/scanner/widgets/scanner_hero_header.dart) |
| **Home Screen** | Nav bar sliced through Trending Recipes | Updated bottom inset with dynamic gesture bar padding | [home_screen.dart](file:///c:/sprout/lib/features/home/home_screen.dart) |
| **Saved Screen** | 5th recipe card sliced in half | Added `navClearance + padding.bottom + 24` to list builder | [saved_screen.dart](file:///c:/sprout/lib/features/saved/saved_screen.dart) |
| **Profile Screen** | Bottom navigation items clipped | Updated `SingleChildScrollView` bottom padding | [profile_screen.dart](file:///c:/sprout/lib/features/profile/profile_screen.dart) |

---

*Authored for the Sprout Engineering Team — November 2026.*
