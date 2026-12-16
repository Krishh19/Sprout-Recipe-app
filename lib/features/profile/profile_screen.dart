import '../../design/components/kitchen_icon.dart';
import 'widgets/gemini_settings.dart';

import 'package:flutter/foundation.dart';

import '../../services/notification_service.dart';

import '../../design/components/sprout_illustration.dart';
import '../../core/dietary_restrictions.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_empty_state.dart';
import '../../design/components/sprout_filter_chip.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/spacing.dart';
import '../../design/sprout_assets.dart';
import '../../design/components/sprout_recipe_image.dart';
import '../../design/typography.dart';
import '../../models/cook_history_item.dart';
import '../../providers/app_providers.dart';
import '../planner/meal_planner_screen.dart';
import '../scanner/widgets/pantry_staples_sheet.dart';
import '../shopping/shopping_list_screen.dart';
import 'widgets/daily_macro_budget_card.dart';

class ProfileScreen extends ConsumerWidget {
  final ValueChanged<int>? onTabSwitch;

  const ProfileScreen({super.key, this.onTabSwitch});

  void _showSheet(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String imageAsset,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: SproutColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: SproutColors.sage.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SproutEmptyState(
                  imageAsset: imageAsset,
                  imageHeight: 100,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: title,
                  subtitle: subtitle,
                  actionLabel: 'Got it',
                  onAction: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCookHistorySheet(
    BuildContext context,
    List<CookHistoryItem> history,
  ) {
    if (history.isEmpty) {
      _showSheet(
        context,
        title: 'No Cook History Yet',
        subtitle: 'Complete recipes in Cooking Mode to see your accomplishments here!',
        imageAsset: SproutAssets.emptyFinishedCooking,
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: SproutColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: SproutColors.sage.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Cook History 🍳', style: SproutTypography.h3()),
                  Text(
                    '${history.length} completed',
                    style: SproutTypography.caption(
                      color: SproutColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final item = history[idx];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SproutColors.canvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: SproutColors.sage.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          SproutRecipeImage(
                            imageUrl: item.recipeImageUrl,
                            cuisine: 'Indian',
                            title: item.recipeTitle,
                            width: 50,
                            height: 50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.recipeTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SproutTypography.bodyBold(),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.cuisine} · ${item.totalTimeMins} min',
                                  style: SproutTypography.small(
                                    color: SproutColors.secondaryInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.verified_rounded,
                            color: SproutColors.accent,
                            size: 20,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditPreferencesSheet(BuildContext context, WidgetRef ref) {
    final categories = [
      {
        'title': '🥗 Dietary Pattern',
        'items': ['Vegetarian', 'Vegan', 'Eggitarian', 'Non-veg'],
      },
      {
        'title': 'Dietary restrictions',
        'items': DietaryRestriction.values
            .map((restriction) => restriction.label)
            .toList(),
      },
      {
        'title': '⚡ Cooking Rhythm',
        'items': [
          'Quick 20-min meals',
          'One-pot meals',
          'High protein',
          'Comfort food',
        ],
      },
      {
        'title': '🍛 Favorite Cuisines',
        'items': ['North Indian', 'South Indian', 'Asian', 'Mediterranean'],
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final selected = ref.watch(preferencesProvider);
          return SafeArea(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: SproutColors.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: SproutColors.sage.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Edit Preferences 🌱', style: SproutTypography.h3()),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: categories.map((cat) {
                          final title = cat['title'] as String;
                          final items = cat['items'] as List<String>;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: SproutTypography.smallBold(
                                  color: SproutColors.secondaryInk,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: items.map((pref) {
                                  final isSel = selected.contains(pref);
                                  return SproutFilterChip(
                                    label: pref,
                                    isSelected: isSel,
                                    onSelected: () {
                                      ref
                                          .read(preferencesProvider.notifier)
                                          .toggle(pref);
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedCount = ref.watch(savedRecipesProvider).value?.length ?? 0;
    final collectionsCount = ref.watch(collectionsProvider).value?.length ?? 0;
    final cookHistory = ref.watch(cookHistoryProvider).value ?? [];
    final cookedCount = cookHistory.length;
    final cookTimes =
        cookHistory
            .map((item) => item.totalTimeMins)
            .where((minutes) => minutes > 0)
            .toList()
          ..sort();
    final middle = cookTimes.length ~/ 2;
    final median = cookTimes.isEmpty
        ? null
        : (cookTimes[(cookTimes.length - 1) ~/ 2] + cookTimes[middle]) / 2;
    final preferences = ref.watch(preferencesProvider);
    final themeMode = ref.watch(themeModeProvider);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && platformDark);

    return SproutScaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          SproutSpacing.navClearance +
              MediaQuery.paddingOf(context).bottom +
              24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SafeArea(
              bottom: false,
              child: Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  color: SproutTint.mint.of(context),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SproutIllustration(
                          SproutAssets.mascotCooking,
                          size: 74,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('My kitchen', style: SproutTypography.h1()),
                              Text(
                                median == null
                                    ? 'Your cooking journal'
                                    : 'Typical cook time · ${median.round()} min',
                                style: SproutTypography.small(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: SproutColors.surface.withValues(alpha: .76),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildStatItem('Saved', '$savedCount'),
                          ),
                          const SizedBox(height: 28, child: VerticalDivider()),
                          Expanded(
                            child: _buildStatItem('Cooked', '$cookedCount'),
                          ),
                          const SizedBox(height: 28, child: VerticalDivider()),
                          Expanded(
                            child: _buildStatItem(
                              'Collections',
                              '$collectionsCount',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Section 6.4: Daily Macro & Nutrition Budgeting
            DailyMacroBudgetCard(
              cookHistory: cookHistory,
              day: ref.watch(kitchenDayProvider),
              planned: ref.watch(mealPlanProvider).value ?? const [],
            ),
            _section('Kitchen'),
            _buildGroupedCard(
              isDark: isDark,
              items: [
                _buildSettingsRow(
                  icon: Icons.shopping_basket_outlined,
                  title: 'Shopping list',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ShoppingListScreen(),
                    ),
                  ),
                ),
                _buildSettingsRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Meal planner',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MealPlannerScreen(),
                    ),
                  ),
                ),
                _buildSettingsRow(
                  icon: Icons.kitchen_outlined,
                  title: 'Kitchen staples',
                  onTap: () => PantryStaplesSheet.show(context),
                ),
                _buildSettingsRow(
                  icon: Icons.history_rounded,
                  title: 'Cooking history',
                  showDivider: false,
                  onTap: () => _showCookHistorySheet(context, cookHistory),
                ),
              ],
            ),
            _section('Preferences'),
            _buildGroupedCard(
              isDark: isDark,
              items: [
                _buildSettingsRow(
                  icon: Icons.restaurant_menu_rounded,
                  title: 'Diet & Cooking Preferences',
                  subtitle: preferences.isEmpty
                      ? 'Diets, cuisines and foods to avoid'
                      : preferences.join(' · '),
                  onTap: () => _showEditPreferencesSheet(context, ref),
                ),
                _buildSettingsRow(
                  icon: Icons.settings_outlined,
                  title: 'Settings',
                  subtitle: 'Appearance, Gemini AI and reminders',
                  showDivider: false,
                  onTap: () => _openSettings(context),
                ),
              ],
            ),
            const SizedBox(height: 58),
          ],
        ),
      ),
    );
  }

  Widget _section(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Semantics(
      header: true,
      child: Text(label, style: SproutTypography.h3()),
    ),
  );

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (page) => Consumer(
          builder: (ctx, ref, _) {
            final dark = Theme.of(ctx).brightness == Brightness.dark;
            final mode = ref.watch(themeModeProvider);
            return Scaffold(
              appBar: AppBar(
                title: Text('Settings', style: SproutTypography.h2()),
                centerTitle: false,
              ),
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _section('Appearance'),
                      _buildGroupedCard(
                        isDark: dark,
                        items: [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              children: [
                                for (final (value, label, icon) in [
                                  (
                                    ThemeMode.system,
                                    'System',
                                    Icons.brightness_auto_outlined,
                                  ),
                                  (
                                    ThemeMode.light,
                                    'Light',
                                    Icons.light_mode_outlined,
                                  ),
                                  (
                                    ThemeMode.dark,
                                    'Dark',
                                    Icons.dark_mode_outlined,
                                  ),
                                ])
                                  Expanded(
                                    child: Semantics(
                                      selected: value == mode,
                                      button: true,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => ref
                                            .read(themeModeProvider.notifier)
                                            .setThemeMode(value),
                                        child: AnimatedContainer(
                                          duration:
                                              MediaQuery.disableAnimationsOf(
                                                ctx,
                                              )
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 180,
                                                ),
                                          decoration: BoxDecoration(
                                            color: value == mode
                                                ? SproutTint.mint.of(ctx)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                icon,
                                                size: 21,
                                                color: SproutColors.primaryInk,
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                label,
                                                style: value == mode
                                                    ? SproutTypography.smallBold()
                                                    : SproutTypography.small(),
                                              ),
                                            ],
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
                      _section('Scanning & translation'),
                      const GeminiSettings(),
                      _section('Notifications'),
                      _buildGroupedCard(
                        isDark: dark,
                        items: [
                          _buildSettingsRow(
                            icon: Icons.notifications_none_rounded,
                            title: 'Reminders',
                            subtitle: 'Meal ideas, groceries and timers',
                            showDivider: false,
                            onTap: () => _showRemindersSheet(ctx),
                          ),
                        ],
                      ),
                      _section('About'),
                      _buildGroupedCard(
                        isDark: dark,
                        items: [
                          _buildSettingsRow(
                            icon: Icons.info_outline_rounded,
                            title: 'About Sprout',
                            onTap: () => _showAboutSproutSheet(ctx),
                          ),
                          _buildSettingsRow(
                            icon: Icons.article_outlined,
                            title: 'Terms & Conditions',
                            showDivider: false,
                            onTap: () => _showTermsAndConditionsSheet(ctx),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: SproutTypography.h2().copyWith(
            color: SproutColors.isDarkMode
                ? Colors.white
                : SproutColors.sproutGreen,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: SproutTypography.caption(
            color: SproutColors.secondaryInk,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedCard({
    required List<Widget> items,
    required bool isDark,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: SproutColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: SproutColors.sage.withValues(alpha: isDark ? 0.22 : 0.16),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: items),
    );
  }

  Widget _buildSettingsRow({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: Builder(
              builder: (context) => Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: SproutTint.mint.of(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: switch (icon) {
                  Icons.shopping_basket_outlined => KitchenIcon(
                    KitchenSymbol.basket,
                    color: SproutColors.primaryInk,
                    size: 22,
                  ),
                  Icons.calendar_month_outlined => KitchenIcon(
                    KitchenSymbol.planner,
                    color: SproutColors.primaryInk,
                    size: 22,
                  ),
                  Icons.restaurant_menu_rounded => KitchenIcon(
                    KitchenSymbol.bowl,
                    color: SproutColors.primaryInk,
                    size: 22,
                  ),
                  _ => Icon(icon, size: 21, color: SproutColors.primaryInk),
                },
              ),
            ),
            title: Text(title, style: SproutTypography.bodyBold()),
            subtitle: subtitle == null
                ? null
                : Text(
                    subtitle,
                    style: SproutTypography.small(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: SproutColors.secondaryInk,
            ),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
          ),
          if (showDivider)
            Divider(
              height: 1,
              indent: 70,
              endIndent: 16,
              color: SproutColors.border,
            ),
        ],
      ),
    );
  }

  Future<void> _showRemindersSheet(BuildContext context) async {
    final service = SproutNotificationService();
    final values = {
      for (final kind in KitchenAlert.values) kind: await service.enabled(kind),
    };
    if (!context.mounted) return;
    final sessions = ProviderScope.containerOf(context);
    bool busy = false;
    String? error;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Widget tile(
            KitchenAlert kind,
            String title,
            String subtitle,
            IconData icon,
          ) => SwitchListTile(
            secondary: Icon(icon),
            title: Text(title, style: SproutTypography.bodyBold()),
            subtitle: Text(subtitle, style: SproutTypography.small()),
            inactiveTrackColor: SproutColors.secondaryInk.withValues(
              alpha: .38,
            ),
            inactiveThumbColor: SproutColors.surface,
            activeTrackColor: SproutColors.accent,
            activeThumbColor: SproutColors.canvas,
            value: values[kind]!,
            onChanged: busy
                ? null
                : (value) async {
                    update(() {
                      busy = true;
                      error = null;
                    });
                    try {
                      if (await service.setAlert(kind, value)) {
                        values[kind] = value;
                        if (kind == KitchenAlert.timers && ctx.mounted) {
                          final session = await sessions.read(
                            cookSessionProvider.future,
                          );
                          if (session != null) {
                            for (final timer in [
                              session.stepTimer,
                              ...session.timers,
                            ].nonNulls) {
                              service.syncTimer(
                                timer,
                                recipeTitle: session.recipe.displayTitle,
                              );
                            }
                          }
                        }
                      } else {
                        error = 'Allow notifications in system settings to use reminders.';
                      }
                    } catch (_) {
                      error = 'Could not update reminders. Please try again.';
                    }
                    if (ctx.mounted) update(() => busy = false);
                  },
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                color: SproutColors.surface,
                borderRadius: BorderRadius.circular(28),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Reminders', style: SproutTypography.h2()),
                      const SizedBox(height: 10),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.android) ...[
                        tile(
                          KitchenAlert.dinner,
                          'Dinner inspiration',
                          'Daily around 6:30 PM',
                          Icons.dinner_dining_rounded,
                        ),
                        tile(
                          KitchenAlert.groceries,
                          'Weekend groceries',
                          'Saturday around 10 AM',
                          Icons.shopping_basket_outlined,
                        ),
                      ],
                      tile(
                        KitchenAlert.timers,
                        'Cooking timers',
                        defaultTargetPlatform == TargetPlatform.android
                            ? 'Live countdown and finish alert'
                            : 'Finish alert',
                        Icons.timer_outlined,
                      ),
                      if (error != null) Text(error!),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAboutSproutSheet(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark ||
        SproutColors.isDarkMode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: SproutColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: SproutColors.sage.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: SproutColors.accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Image.asset(
                          SproutAssets.mascotCooking,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Sprout · Culinary Companion',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? SproutColors.nightPrimaryInk
                              : SproutColors.forestGreen,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text('About Sprout', style: SproutTypography.h3()),
                const SizedBox(height: 8),
                Text(
                  'Find recipes for the ingredients you have, save your favorites and plan the week.',
                  style: SproutTypography.small(),
                ),
                const SizedBox(height: 20),
                Text('In your kitchen', style: SproutTypography.bodyBold()),
                const SizedBox(height: 10),
                _buildAboutFeatureTile(
                  icon: Icons.bolt_rounded,
                  title: 'Nutrition estimates',
                  description:
                      'Estimated calories and macronutrients per serving.',
                ),
                _buildAboutFeatureTile(
                  icon: Icons.camera_alt_outlined,
                  title: 'Ingredient scanner',
                  description: 'Snap photos of your fridge or countertop to automatically detect fresh ingredients and staples.',
                ),
                _buildAboutFeatureTile(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Ingredient swaps',
                  description:
                      'Find alternatives when you’re missing an ingredient.',
                ),
                _buildAboutFeatureTile(
                  icon: Icons.translate_rounded,
                  title: 'Bilingual Hindi & English',
                  description: 'Seamless full-recipe translations while preserving traditional culinary spice terms and techniques.',
                ),
                _buildAboutFeatureTile(
                  icon: Icons.security_rounded,
                  title: 'Privacy & Cloud Security',
                  description: 'Recipes and saved translations live on your device. Shared AI uses Vercel. Personal keys stay in device secure storage and go only to Google.',
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'Crafted with 💚 for food lovers everywhere.',
                    style: SproutTypography.small(
                      color: SproutColors.secondaryInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showTermsAndConditionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: SproutColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: SproutColors.sage.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Terms & Conditions', style: SproutTypography.h3()),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Last updated: October 2026',
                  style: SproutTypography.caption(
                    color: SproutColors.secondaryInk,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTermsSection(
                  title: '1. Acceptance of Terms',
                  body: 'By downloading, installing, or using Sprout ("the Application"), you agree to be bound by these Terms and Conditions. If you do not agree with any part of these terms, please discontinue using the Application.',
                ),
                _buildTermsSection(
                  title: '2. Culinary & Health Disclaimer',
                  body: 'Recipes, nutritional estimates, prep guidelines, and ingredient substitutions provided in Sprout are for general educational and informational purposes only. Nutritional breakdowns are estimated using artificial intelligence and culinary heuristics and should not replace clinical medical advice. Always check food labels for allergen warnings and follow safe cooking temperatures.',
                ),
                _buildTermsSection(
                  title: '3. AI Features & Accuracy',
                  body: 'Sprout uses Google Gemini to recognize ingredients and translate recipes. While we strive for high accuracy, AI interpretations may occasionally misidentify items. Please verify ingredients before consuming.',
                ),
                _buildTermsSection(
                  title: '4. Privacy & Data Handling',
                  body: 'Scanning sends the selected image to Gemini. Translation sends recipe text. Shared requests pass through Vercel with Android device proof. Personal requests go directly to Google. Google may review or use free-tier inputs to improve its products. Keep private details out of photos and recipes. ImageKit delivers recipe photos.',
                ),
                _buildTermsSection(
                  title: '5. Intellectual Property',
                  body: 'All artwork, logos, the Sprout mascot, interface designs, sound effects, and software code are the proprietary intellectual property of Sprout and its creators. Unauthorized reproduction or reverse engineering is prohibited.',
                ),
                _buildTermsSection(
                  title: '6. Limitation of Liability',
                  body: 'Under no circumstances shall Sprout or its developers be held liable for any food preparation accidents, allergic reactions, foodborne illnesses, or kitchen damage resulting from the use of recipes or advice provided by the Application.',
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SproutColors.sproutGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(
                      'I Understand',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAboutFeatureTile({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: SproutColors.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: SproutColors.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: SproutTypography.body(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: SproutTypography.small(
                    color: SproutColors.secondaryInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTermsSection({required String title, required String body}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: SproutTypography.body(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: SproutTypography.small(color: SproutColors.secondaryInk),
          ),
        ],
      ),
    );
  }
}
