import '../../design/components/sprout_recipe_row.dart';
import '../../design/components/sprout_illustration.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_empty_state.dart';
import '../../design/components/sprout_filter_chip.dart';
import '../../design/components/sprout_grid_recipe_card.dart';
import '../../design/components/sprout_recipe_card.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/components/sprout_search_bar.dart';
import '../../design/components/sprout_shimmer.dart';
import '../../design/components/sprout_typewriter_hint.dart';
import '../../design/radii.dart';
import '../../design/spacing.dart';
import '../../design/sprout_assets.dart';
import '../../design/sprout_haptics.dart';
import '../../design/typography.dart';
import '../../core/ingredient_matcher.dart';
import '../../core/dietary_restrictions.dart';
import '../../models/recipe.dart';
import '../../repositories/nutrition_service.dart';
import '../../providers/app_providers.dart';
import '../../repositories/recipe_repository.dart';
import '../../services/sprout_voice_search_service.dart';
import '../recipes/recipe_detail_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _chipsScrollController = ScrollController();
  final SproutVoiceSearchService _voiceSearch = SproutVoiceSearchService();

  Timer? _debounce;
  List<Recipe> _results = [];
  List<Recipe> _recommendedRecipes = RecipeRepository.fallbackRecipes
      .take(4)
      .toList();
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _nextPage = 0;
  int _searchRequest = 0;
  int _picksRequest = 0;
  bool _expandPicks = false;
  bool _searchFailed = false;
  static const int _pageSize = 20;

  // Voice Search state
  bool _isListeningVoice = false;
  String _voiceStatusText = '';

  // 1. Quick Chips: Discovery shortcuts (strictly 6 common one-tap user intents)
  String? _selectedQuickFilter;
  static const _quickFilters = [
    'All',
    'Indian',
    'Quick',
    'High Protein',
    'Healthy',
    'Vegetarian',
  ];

  // 2. Advanced Filters (Refine results sheet)
  int? _selectedMaxTime;
  Set<String> _selectedCuisines = <String>{};
  String? _selectedDiet; // 'veg', 'vegan', 'non-veg', 'egg'
  int? _selectedMaxCalories;
  final Set<String> _includedIngredients = <String>{};
  final Set<String> _excludedIngredients = <String>{};

  final List<int> _timeOptions = [15, 30, 45, 60];
  final List<String> _cuisineOptions = const [
    'Italian',
    'Mexican',
    'Chinese',
    'Japanese',
    'Thai',
    'Spanish',
    'French',
    'American',
    'Mediterranean',
    'British',
    'Continental',
    'Asian',
    'Indian',
    'North Indian',
    'South Indian',
    'Punjabi',
    'Bengali',
    'Gujarati',
    'Maharashtrian',
    'Rajasthani',
    'Kerala',
    'Tamil Nadu',
    'Goan',
    'Chettinad',
    'Kashmiri',
  ];

  final List<Map<String, String>> _dietOptions = const [
    {'label': 'Any', 'value': ''},
    {'label': 'Vegetarian', 'value': 'veg'},
    {'label': 'Vegan', 'value': 'vegan'},
    {'label': 'Non-Veg', 'value': 'non-veg'},
    {'label': 'Eggitarian', 'value': 'egg'},
  ];

  final List<int> _calorieOptions = [350, 500, 650];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.initialQuery != null) {
      _searchController.text = widget.initialQuery!;
    }
    _performSearch();
    _loadRecommendedRecipes();
  }

  @override
  void didUpdateWidget(SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != null &&
        widget.initialQuery != oldWidget.initialQuery) {
      _searchController.text = widget.initialQuery!;
      _selectedQuickFilter = null;
      _performSearch();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _voiceSearch.cancelListening();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _chipsScrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadRecommendedRecipes() async {
    final request = ++_picksRequest;
    try {
      final repo = ref.read(recipeRepositoryProvider);
      final preferences = ref.read(preferencesProvider);
      final diet = preferredDietCode(preferences);
      final restrictions = DietaryRestriction.fromPreferences(preferences);
      final trending = await repo.fetchTrendingRecipes(limit: 6, diet: diet);
      if (mounted && request == _picksRequest) {
        setState(() {
          _recommendedRecipes = trending
              .where(
                (recipe) =>
                    !DietaryRestrictions.hasConflict(recipe, restrictions),
              )
              .toList();
        });
      }
    } catch (_) {}
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _isLoading ||
        _isLoadingMore ||
        !_hasMore ||
        _searchFailed ||
        (_debounce?.isActive ?? false)) {
      return;
    }
    final threshold = _scrollController.position.maxScrollExtent - 280;
    if (_scrollController.position.pixels >= threshold) {
      _loadMore();
    }
  }

  void _scrollChipsTo(int index) {
    if (!_chipsScrollController.hasClients) return;
    final nextIndex = (index + 1).clamp(0, _quickFilters.length - 1);
    final screenWidth = MediaQuery.of(context).size.width;
    final targetOffset = (nextIndex * 105.0) - (screenWidth * 0.45);
    final maxScroll = _chipsScrollController.position.maxScrollExtent;
    final clamped = targetOffset.clamp(0.0, maxScroll);
    _chipsScrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _searchRequest++;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _performSearch();
    });
  }

  List<String>? _getActiveDiets() {
    final preferences = ref.read(preferencesProvider);
    final preferred = preferredDietCode(preferences);
    final explicit = _selectedDiet?.isNotEmpty == true
        ? _selectedDiet
        : (_selectedQuickFilter == 'Vegetarian' ? 'veg' : null);
    if (preferred == null) return explicit == null ? null : [explicit];
    return explicit == null || explicit == preferred ? [preferred] : [];
  }

  Future<void> _performSearch() async {
    _debounce?.cancel();
    final request = ++_searchRequest;
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _searchFailed = false;
      _nextPage = 0;
      _hasMore = true;
      _results = [];
    });
    await _fetchPage(request);
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    setState(() {
      _isLoadingMore = true;
      _searchFailed = false;
    });
    await _fetchPage(_searchRequest);
  }

  Future<void> _fetchPage(int request) async {
    final repo = ref.read(recipeRepositoryProvider);
    final query = _searchController.text;
    final quickFilter = _selectedQuickFilter;
    final selectedTime = _selectedMaxTime;
    final effectiveTime =
        quickFilter == 'Quick' && (selectedTime == null || selectedTime > 25)
        ? 25
        : selectedTime;
    final cuisines = {
      ..._selectedCuisines,
      if (quickFilter == 'Indian') 'Indian',
    }.toList();
    final diets = _getActiveDiets();
    final maxCalories = _selectedMaxCalories;
    final restrictions = DietaryRestriction.fromPreferences(
      ref.read(preferencesProvider),
    );
    final included = Set.of(_includedIngredients);
    final excluded = Set.of(_excludedIngredients);
    var page = _nextPage;
    var hasMore = diets?.isNotEmpty ?? true;
    final matches = <Recipe>[];
    final seen = _results.map((recipe) => recipe.id).toSet();

    try {
      // Keep pulling catalog pages until the filtered page has content
      // or the catalog is exhausted.
      while (hasMore && matches.isEmpty) {
        final raw = await repo.searchRecipes(
          query: query,
          maxTime: effectiveTime,
          cuisine: cuisines.length == 1 ? cuisines.first : null,
          cuisines: cuisines,
          diets: diets,
          page: page,
          pageSize: _pageSize,
        );
        if (!mounted || request != _searchRequest) return;
        page++;
        hasMore = raw.length >= _pageSize;
        final fresh = raw.where((recipe) => seen.add(recipe.id)).toList();
        if (fresh.isEmpty) {
          hasMore = false;
          break;
        }
        matches.addAll(
          fresh.where((recipe) {
            if (DietaryRestrictions.hasConflict(recipe, restrictions)) {
              return false;
            }
            if (maxCalories != null || quickFilter == 'High Protein') {
              final nutrition = NutritionService.calculateHeuristicNutrition(
                recipe,
              );
              if (maxCalories != null && nutrition.calories > maxCalories) {
                return false;
              }
              if (quickFilter == 'High Protein' && nutrition.proteinG < 20) {
                return false;
              }
            }
            if (quickFilter == 'Healthy' &&
                (recipe.totalTimeMins > 45 ||
                    !const [
                      'salad',
                      'spinach',
                      'dal',
                      'sprouts',
                      'cucumber',
                      'karela',
                    ].any(
                      (term) =>
                          recipe.title.toLowerCase().contains(term) ||
                          recipe.cleanedIngredients.any(
                            (ingredient) =>
                                ingredient.toLowerCase().contains(term),
                          ),
                    ))) {
              return false;
            }
            bool hasIngredient(String name) => recipe.cleanedIngredients.any(
              (ingredient) => IngredientMatcher.isMatch(
                userItem: name,
                recipeIngredient: ingredient,
              ),
            );
            return included.every(hasIngredient) &&
                !excluded.any(hasIngredient);
          }),
        );
      }
      if (!mounted || request != _searchRequest) return;
      setState(() {
        matches.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        _results.addAll(matches);
        _nextPage = page;
        _hasMore = hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searchFailed = true;
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _toggleVoiceSearch() async {
    if (_isListeningVoice) {
      SproutHaptics.light();
      await _voiceSearch.stopListening();
      if (mounted) {
        setState(() {
          _isListeningVoice = false;
          _voiceStatusText = '';
        });
      }
      return;
    }

    SproutHaptics.medium();
    setState(() {
      _isListeningVoice = true;
      _voiceStatusText = 'Listening... Speak in English or Hindi';
    });

    await _voiceSearch.startListening(
      onResult: (spokenText) {
        if (!mounted) return;
        setState(() {
          _searchController.text = spokenText;
          _voiceStatusText = spokenText;
        });
      },
      onDone: () {
        if (!mounted) return;
        SproutHaptics.success();
        setState(() {
          _isListeningVoice = false;
          _voiceStatusText = '';
        });
        _performSearch();
      },
    );

    if (_voiceSearch.state == VoiceSearchState.permissionDenied) {
      if (!mounted) return;
      setState(() {
        _isListeningVoice = false;
        _voiceStatusText = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _voiceSearch.errorMessage ?? 'Microphone permission is required for voice search. You can also type your search.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (_voiceSearch.state == VoiceSearchState.failure) {
      if (!mounted) return;
      setState(() {
        _isListeningVoice = false;
        _voiceStatusText = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _voiceSearch.errorMessage ??
                'Voice recognition failed. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showFilterSheet() {
    int? tempMaxTime = _selectedMaxTime;
    final Set<String> tempCuisines = Set<String>.from(_selectedCuisines);
    String? tempDiet = _selectedDiet;
    int? tempCalories = _selectedMaxCalories;
    final Set<String> tempIncluded = Set<String>.from(_includedIngredients);
    final Set<String> tempExcluded = Set<String>.from(_excludedIngredients);
    final ingredientInputController = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .86,
        maxChildSize: .96,
        minChildSize: .49,
        snap: true,
        snapSizes: const [.86],
        builder: (context, scroll) => StatefulBuilder(
          builder: (context, setSheetState) {
            final isDark =
                Theme.of(context).brightness == Brightness.dark ||
                SproutColors.isDarkMode;
            final sheetBg = isDark
                ? SproutColors.nightSurface
                : SproutColors.warmPaper;
            final chipUnselectedBg = isDark
                ? SproutColors.nightElevatedSurface
                : Colors.white;
            final chipSelectedBg = isDark
                ? SproutColors.nightAccent
                : SproutColors.forestGreen;
            final chipSelectedText = isDark
                ? const Color(0xFF0A1D12)
                : Colors.white;
            final chipBorder = isDark
                ? const Color(0xFF284031)
                : SproutColors.subtleBorder;
            final headingColor = isDark
                ? SproutColors.nightPrimaryInk
                : SproutColors.forestGreen;

            final totalCount =
                (tempMaxTime != null ? 1 : 0) +
                tempCuisines.length +
                (tempDiet != null && tempDiet!.isNotEmpty ? 1 : 0) +
                (tempCalories != null ? 1 : 0) +
                tempIncluded.length +
                tempExcluded.length;

            Widget section(String title, IconData icon, SproutTint tint) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: tint.of(context),
                  child: Icon(icon, size: 17, color: headingColor),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    style: SproutTypography.bodyBold(color: headingColor),
                  ),
                ),
              ],
            );
            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.96,
                ),
                padding: EdgeInsets.fromLTRB(
                  24,
                  16,
                  24,
                  MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: SproutColors.sage.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pinned Drag Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: SproutColors.sage.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SproutTint.mint.of(context),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.tune_rounded, color: headingColor),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Filters',
                              style: SproutTypography.h3(color: headingColor),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              SproutHaptics.selection();
                              setSheetState(() {
                                tempMaxTime = null;
                                tempCuisines.clear();
                                tempDiet = null;
                                tempCalories = null;
                                tempIncluded.clear();
                                tempExcluded.clear();
                              });
                              setState(() {
                                _selectedMaxTime = null;
                                _selectedCuisines.clear();
                                _selectedDiet = null;
                                _selectedMaxCalories = null;
                                _includedIngredients.clear();
                                _excludedIngredients.clear();
                                _selectedQuickFilter = null;
                              });
                              _performSearch();
                              Navigator.of(ctx).pop();
                            },
                            child: Text(
                              'Reset',
                              style: SproutTypography.smallBold(
                                color: headingColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Scrollable Body: Cooking time, Cuisines, Diets, Calories, Ingredients
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scroll,
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Cooking Time (Max)
                            section(
                              'Cooking Time (Max)',
                              Icons.timer_outlined,
                              SproutTint.mango,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: _timeOptions.map((time) {
                                final isSel = tempMaxTime == time;
                                return ChoiceChip(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  label: Text('≤ $time min'),
                                  selected: isSel,
                                  showCheckmark: false,
                                  selectedColor: chipSelectedBg,
                                  visualDensity: VisualDensity.compact,
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    color: isSel
                                        ? chipSelectedText
                                        : SproutColors.primaryInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  backgroundColor: chipUnselectedBg,
                                  side: BorderSide(
                                    color: isSel ? chipSelectedBg : chipBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  onSelected: (selected) {
                                    SproutHaptics.selection();
                                    setSheetState(() {
                                      tempMaxTime = selected ? time : null;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 20),

                            // 2. Dietary Preference
                            section(
                              'Dietary Preference',
                              Icons.eco_outlined,
                              SproutTint.mint,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: _dietOptions.map((diet) {
                                final isSel = (tempDiet ?? '') == diet['value'];
                                return ChoiceChip(
                                  label: Text(diet['label']!),
                                  selected: isSel,
                                  showCheckmark: false,
                                  selectedColor: chipSelectedBg,
                                  visualDensity: VisualDensity.compact,
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    color: isSel
                                        ? chipSelectedText
                                        : SproutColors.primaryInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  backgroundColor: chipUnselectedBg,
                                  side: BorderSide(
                                    color: isSel ? chipSelectedBg : chipBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  onSelected: (selected) {
                                    SproutHaptics.selection();
                                    setSheetState(() {
                                      tempDiet = selected
                                          ? diet['value']
                                          : null;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 20),

                            // 3. Cuisines
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                section(
                                  'Cuisines',
                                  Icons.public_rounded,
                                  SproutTint.lilac,
                                ),
                                if (tempCuisines.isNotEmpty)
                                  Text(
                                    '${tempCuisines.length} selected',
                                    style: SproutTypography.smallBold(
                                      color: headingColor,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: _cuisineOptions.map((c) {
                                final isSel = tempCuisines.contains(c);
                                return FilterChip(
                                  label: Text(c),
                                  selected: isSel,
                                  selectedColor: chipSelectedBg,
                                  checkmarkColor: chipSelectedText,
                                  showCheckmark: true,
                                  visualDensity: VisualDensity.compact,
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    color: isSel
                                        ? chipSelectedText
                                        : SproutColors.primaryInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  backgroundColor: chipUnselectedBg,
                                  side: BorderSide(
                                    color: isSel ? chipSelectedBg : chipBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  onSelected: (selected) {
                                    SproutHaptics.selection();
                                    setSheetState(() {
                                      if (selected) {
                                        tempCuisines.add(c);
                                      } else {
                                        tempCuisines.remove(c);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 20),

                            // 4. Calories (Max per serving)
                            section(
                              'Estimated calories per serving',
                              Icons.local_fire_department_outlined,
                              SproutTint.peach,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: _calorieOptions.map((cal) {
                                final isSel = tempCalories == cal;
                                return ChoiceChip(
                                  label: Text('≤ $cal kcal'),
                                  selected: isSel,
                                  showCheckmark: false,
                                  selectedColor: chipSelectedBg,
                                  visualDensity: VisualDensity.compact,
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    color: isSel
                                        ? chipSelectedText
                                        : SproutColors.primaryInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  backgroundColor: chipUnselectedBg,
                                  side: BorderSide(
                                    color: isSel ? chipSelectedBg : chipBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  onSelected: (selected) {
                                    SproutHaptics.selection();
                                    setSheetState(() {
                                      tempCalories = selected ? cal : null;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 20),

                            // 5. Ingredients Filter (Include / Exclude)
                            Text(
                              'Ingredients Available or Excluded',
                              style: SproutTypography.bodyBold(),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: ingredientInputController,
                                    decoration: InputDecoration(
                                      hintText: 'e.g. paneer, onion...',
                                      hintStyle: SproutTypography.small(
                                        color: SproutColors.muted,
                                      ),
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                      filled: true,
                                      fillColor: SproutColors.canvas,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: SproutColors.sage.withValues(
                                            alpha: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () {
                                    final val = ingredientInputController.text
                                        .trim()
                                        .toLowerCase();
                                    if (val.isNotEmpty) {
                                      setSheetState(() {
                                        tempIncluded.add(val);
                                        ingredientInputController.clear();
                                      });
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: SproutColors.sproutGreen,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  child: const Text('+ Include'),
                                ),
                                const SizedBox(width: 4),
                                OutlinedButton(
                                  onPressed: () {
                                    final val = ingredientInputController.text
                                        .trim()
                                        .toLowerCase();
                                    if (val.isNotEmpty) {
                                      setSheetState(() {
                                        tempExcluded.add(val);
                                        ingredientInputController.clear();
                                      });
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: SproutColors.tomato,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  child: const Text('- Exclude'),
                                ),
                              ],
                            ),
                            if (tempIncluded.isNotEmpty ||
                                tempExcluded.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  ...tempIncluded.map(
                                    (ing) => Chip(
                                      avatar: const Icon(
                                        Icons.check_circle_rounded,
                                        size: 16,
                                        color: SproutColors.sproutGreen,
                                      ),
                                      label: Text('Has: $ing'),
                                      onDeleted: () => setSheetState(
                                        () => tempIncluded.remove(ing),
                                      ),
                                    ),
                                  ),
                                  ...tempExcluded.map(
                                    (ing) => Chip(
                                      avatar: const Icon(
                                        Icons.cancel_rounded,
                                        size: 16,
                                        color: SproutColors.tomato,
                                      ),
                                      label: Text('No: $ing'),
                                      onDeleted: () => setSheetState(
                                        () => tempExcluded.remove(ing),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),

                    // Pinned Footer: Directly accessible without scrolling
                    Container(
                      alignment: Alignment.center,
                      width: double.infinity,
                      padding: const EdgeInsets.only(top: 12),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: SproutColors.sage.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SproutColors.sproutGreen,
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 36,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () {
                          setState(() {
                            _selectedMaxTime = tempMaxTime;
                            _selectedCuisines = Set<String>.from(tempCuisines);
                            _selectedDiet = tempDiet;
                            _selectedMaxCalories = tempCalories;
                            _includedIngredients.clear();
                            _includedIngredients.addAll(tempIncluded);
                            _excludedIngredients.clear();
                            _excludedIngredients.addAll(tempExcluded);

                            if (_selectedCuisines.isEmpty &&
                                _selectedQuickFilter == 'Indian') {
                              _selectedQuickFilter = null;
                            }
                          });
                          _performSearch();
                          Navigator.of(ctx).pop();
                        },
                        child: Text(
                          totalCount > 0
                              ? 'Apply Filters ($totalCount)'
                              : 'Apply Filters',
                          style: SproutTypography.bodyBold(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ).then((_) => ingredientInputController.dispose());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(preferencesProvider, (_, _) {
      _performSearch();
      _loadRecommendedRecipes();
    });
    final saved =
        ref.watch(savedRecipesProvider).value?.map((item) => item.id).toSet() ??
        <String>{};
    Recipe withSaved(Recipe item) =>
        item.copyWith(isSaved: saved.contains(item.id));
    final width = MediaQuery.sizeOf(context).width;
    final largeText = MediaQuery.textScalerOf(context).scale(16) >= 22;
    final columnCount = width < 350 || largeText ? 1 : (width >= 900 ? 3 : 2);
    final isDark =
        Theme.of(context).brightness == Brightness.dark ||
        SproutColors.isDarkMode;
    final hasActiveFilters =
        _selectedMaxTime != null ||
        _selectedCuisines.isNotEmpty ||
        (_selectedDiet != null && _selectedDiet!.isNotEmpty) ||
        _selectedMaxCalories != null ||
        _includedIngredients.isNotEmpty ||
        _excludedIngredients.isNotEmpty;

    final topPadding = MediaQuery.paddingOf(context).top;
    final isDiscoveryMode =
        _searchController.text.trim().isEmpty &&
        !hasActiveFilters &&
        (_selectedQuickFilter == null || _selectedQuickFilter == 'All');

    final categoryHeaderHeight =
        (hasActiveFilters ? 88.0 : 50.0) +
        (_isListeningVoice && _voiceStatusText.isNotEmpty ? 26.0 : 0.0);
    final headerBgColor = SproutTint.mint.of(context);

    return SproutScaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        color: SproutColors.forestGreen,
        backgroundColor: SproutColors.surface,
        edgeOffset: topPadding,
        onRefresh: () async {
          await _performSearch();
          await _loadRecommendedRecipes();
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // 1. Collapsible Floating Search Bar Header:
            // Snaps away on scroll-down, instantly snaps back on scroll-up
            SliverAppBar(
              floating: true,
              snap: true,
              pinned: false,
              primary: true,
              automaticallyImplyLeading: false,
              elevation: 0,
              backgroundColor: headerBgColor,
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 68.0,
              titleSpacing: 0,
              title: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: SproutSearchBar(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  onChanged: _onQueryChanged,
                  onFilterTap: _showFilterSheet,
                  enableVoiceSearch: true,
                  isListeningVoice: _isListeningVoice,
                  onVoiceSearchTap: _toggleVoiceSearch,
                  animatedHints: SproutTypewriterHint.defaultSuggestions,
                  hintText: 'Search recipes, ingredients...',
                  onClear: () {
                    setState(() {
                      _selectedQuickFilter = null;
                    });
                    _performSearch();
                  },
                ),
              ),
            ),

            // 2. The Pinned Sticky Category Bar with Soft Edge Dissolve Mask:
            // Stays anchored at top during scroll with smooth gradient dissolve
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyCategoryHeaderDelegate(
                height: categoryHeaderHeight,
                backgroundColor: headerBgColor,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Voice listening feedback indicator if active
                    if (_isListeningVoice && _voiceStatusText.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20.0,
                          vertical: 2.0,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF69F0AE),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _voiceStatusText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SproutTypography.caption(
                                  color: isDark
                                      ? SproutColors.nightAccent
                                      : Colors.white,
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            GestureDetector(
                              onTap: _toggleVoiceSearch,
                              child: Text(
                                'Cancel',
                                style: SproutTypography.caption(
                                  color: isDark
                                      ? SproutColors.nightSecondaryInk
                                      : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Quick Discovery Chips: Unclipped, dedicated row with consistent vertical spacing
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: SizedBox(
                        height: 42,
                        child: ListView.builder(
                          controller: _chipsScrollController,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          itemCount: _quickFilters.length,
                          itemBuilder: (context, index) {
                            final label = _quickFilters[index];
                            final isSel =
                                (_selectedQuickFilter == null &&
                                    label == 'All') ||
                                (_selectedQuickFilter == label);

                            return SproutFilterChip(
                              label: label,
                              isSelected: isSel,
                              onSelected: () {
                                _scrollChipsTo(index);
                                setState(() {
                                  if (label == 'All') {
                                    _selectedQuickFilter = null;
                                    _selectedMaxTime = null;
                                    _selectedCuisines.clear();
                                    _selectedDiet = null;
                                    _selectedMaxCalories = null;
                                    _includedIngredients.clear();
                                    _excludedIngredients.clear();
                                    _searchController.clear();
                                  } else if (isSel) {
                                    _selectedQuickFilter = null;
                                  } else {
                                    _selectedQuickFilter = label;
                                  }
                                });
                                _performSearch();
                              },
                            );
                          },
                        ),
                      ),
                    ),

                    // Active Filters indicator if any
                    if (hasActiveFilters)
                      SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          children: [
                            if (_selectedMaxTime != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InputChip(
                                  label: Text('≤ $_selectedMaxTime min'),
                                  onDeleted: () {
                                    setState(() => _selectedMaxTime = null);
                                    _performSearch();
                                  },
                                ),
                              ),
                            if (_selectedDiet != null &&
                                _selectedDiet!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InputChip(
                                  label: Text('Diet: $_selectedDiet'),
                                  onDeleted: () {
                                    setState(() => _selectedDiet = null);
                                    _performSearch();
                                  },
                                ),
                              ),
                            ..._selectedCuisines.map(
                              (c) => Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InputChip(
                                  label: Text(c),
                                  onDeleted: () {
                                    setState(() {
                                      _selectedCuisines.remove(c);
                                      if (_selectedCuisines.isEmpty &&
                                          _selectedQuickFilter == 'Indian') {
                                        _selectedQuickFilter = null;
                                      }
                                    });
                                    _performSearch();
                                  },
                                ),
                              ),
                            ),
                            ..._includedIngredients.map(
                              (i) => Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InputChip(
                                  label: Text('+$i'),
                                  onDeleted: () {
                                    setState(
                                      () => _includedIngredients.remove(i),
                                    );
                                    _performSearch();
                                  },
                                ),
                              ),
                            ),
                            ..._excludedIngredients.map(
                              (i) => Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InputChip(
                                  label: Text('-$i'),
                                  onDeleted: () {
                                    setState(
                                      () => _excludedIngredients.remove(i),
                                    );
                                    _performSearch();
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (isDiscoveryMode && _recommendedRecipes.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: SproutPageTitle(
                    title: 'Today’s picks',
                    asset: SproutAssets.mascotCooking,
                    tint: SproutTint.peach,
                    action: TextButton(
                      onPressed: () =>
                          setState(() => _expandPicks = !_expandPicks),
                      child: Text(_expandPicks ? 'Show less' : 'See all'),
                    ),
                  ),
                ),
              ),
              if (_expandPicks)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: _recommendedRecipes.length,
                    itemBuilder: (_, index) {
                      final recipe = withSaved(_recommendedRecipes[index]);
                      return SproutRecipeRow(
                        recipe: recipe,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RecipeDetailScreen(recipe: recipe),
                          ),
                        ),
                        onFavoriteToggle: () => ref
                            .read(savedRecipesProvider.notifier)
                            .toggleFavorite(recipe),
                      );
                    },
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 152 + MediaQuery.textScalerOf(context).scale(76),
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _recommendedRecipes.length,
                      itemBuilder: (_, index) {
                        final recipe = withSaved(_recommendedRecipes[index]);
                        return Padding(
                          padding: const EdgeInsets.only(right: 14, bottom: 6),
                          child: SproutRecipeCard(
                            recipe: recipe,
                            imageHeight: 116,
                            heroTagPrefix: 'explore_rec',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => RecipeDetailScreen(
                                  recipe: recipe,
                                  heroTag: 'explore_rec_${recipe.id}',
                                ),
                              ),
                            ),
                            onFavoriteToggle: () => ref
                                .read(savedRecipesProvider.notifier)
                                .toggleFavorite(recipe),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],

            // Section 2: Browse by Cuisine (shown in default discovery mode)
            if (isDiscoveryMode) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Text(
                    'Browse by cuisine',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? SproutColors.nightPrimaryInk
                          : SproutColors.forestGreen,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    children:
                        [
                          'Indian',
                          'Italian',
                          'Mexican',
                          'Asian',
                          'Mediterranean',
                          'Continental',
                          'Thai',
                          'Japanese',
                        ].map((cuisine) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ActionChip(
                              label: Text(cuisine),
                              backgroundColor: isDark
                                  ? SproutColors.nightElevatedSurface
                                  : SproutColors.softIvory,
                              labelStyle: TextStyle(
                                color: isDark
                                    ? SproutColors.nightPrimaryInk
                                    : SproutColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: SproutRadii.borderPill,
                                side: BorderSide(
                                  color: isDark
                                      ? const Color(0xFF284031)
                                      : SproutColors.subtleBorder,
                                  width: 1.0,
                                ),
                              ),
                              onPressed: () {
                                SproutHaptics.selection();
                                setState(() {
                                  _selectedCuisines = {cuisine};
                                  _selectedQuickFilter = null;
                                });
                                _performSearch();
                              },
                            ),
                          );
                        }).toList(),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
            ],

            // Section 3: All Recipes ("Explore recipes")
            // No redundant "See all" since all recipes already appear right here in the main list
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isDiscoveryMode
                          ? 'Explore recipes'
                          : 'Results (${_results.length})',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? SproutColors.nightPrimaryInk
                            : SproutColors.forestGreen,
                        letterSpacing: -0.4,
                      ),
                    ),
                    if (!isDiscoveryMode)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() {
                            _selectedQuickFilter = null;
                            _selectedMaxTime = null;
                            _selectedCuisines.clear();
                            _selectedDiet = null;
                            _selectedMaxCalories = null;
                            _includedIngredients.clear();
                            _excludedIngredients.clear();
                          });
                          _performSearch();
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Text(
                          'Clear Filters',
                          style: SproutTypography.smallBold(
                            color: isDark
                                ? SproutColors.nightAccent
                                : SproutColors.forestGreen,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Content: Skeleton loading, Empty state, or Recipe 2-column grid
            if (_isLoading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnCount,
                    crossAxisSpacing: 12.0,
                    mainAxisSpacing: 16.0,
                    mainAxisExtent:
                        (width - 32 - (columnCount - 1) * 12) / columnCount +
                        MediaQuery.textScalerOf(context).scale(65) +
                        18,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => const SproutRecipeCardSkeleton(),
                    childCount: 6,
                  ),
                ),
              )
            else if (_searchFailed && _results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: SproutEmptyState(
                  title: 'Could not load recipes',
                  subtitle: 'Check your connection and try again.',
                  actionLabel: 'Retry',
                  onAction: _performSearch,
                ),
              )
            else if (_results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: SproutEmptyState(
                  imageAsset: SproutAssets.emptySearch,
                  title: 'No recipes found',
                  subtitle: 'Try searching for something else or clearing your filters.',
                  actionLabel: 'Reset Search',
                  onAction: () {
                    _searchController.clear();
                    setState(() {
                      _selectedMaxTime = null;
                      _selectedCuisines.clear();
                      _selectedDiet = null;
                      _selectedMaxCalories = null;
                      _includedIngredients.clear();
                      _excludedIngredients.clear();
                      _selectedQuickFilter = null;
                    });
                    _performSearch();
                  },
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnCount,
                    crossAxisSpacing: 12.0,
                    mainAxisSpacing: 16.0,
                    mainAxisExtent:
                        (width - 32 - (columnCount - 1) * 12) / columnCount +
                        MediaQuery.textScalerOf(context).scale(65) +
                        18,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final recipe = withSaved(_results[index]);
                    final card = SproutGridRecipeCard(
                      recipe: recipe,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RecipeDetailScreen(
                              recipe: recipe,
                              heroTag: 'recipe_image_explore_${recipe.id}',
                            ),
                          ),
                        );
                      },
                      onFavoriteToggle: () {
                        ref
                            .read(savedRecipesProvider.notifier)
                            .toggleFavorite(recipe);
                      },
                    );
                    if (!TickerMode.valuesOf(context).enabled ||
                        MediaQuery.disableAnimationsOf(context)) {
                      return card;
                    }
                    return card
                        .animate(key: ValueKey('explore_recipe_${recipe.id}'))
                        .fadeIn(
                          duration: const Duration(milliseconds: 280),
                          delay: Duration(
                            milliseconds: index < 4 ? index * 25 : 0,
                          ),
                          curve: Curves.easeOut,
                        )
                        .slideY(
                          begin: 0.05,
                          end: 0,
                          duration: const Duration(milliseconds: 280),
                          delay: Duration(
                            milliseconds: index < 4 ? index * 25 : 0,
                          ),
                          curve: Curves.easeOutCubic,
                        );
                  }, childCount: _results.length),
                ),
              ),
              if (_searchFailed)
                SliverToBoxAdapter(
                  child: TextButton(
                    onPressed: _loadMore,
                    child: const Text('Retry loading more recipes'),
                  ),
                )
              else if (_hasMore && !_isLoadingMore)
                SliverToBoxAdapter(
                  child: TextButton(
                    onPressed: _loadMore,
                    child: const Text('Load more recipes'),
                  ),
                ),
              if (_isLoadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            SproutColors.sproutGreen,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height:
                      SproutSpacing.navClearance +
                      MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pinned sticky category bar delegate with a soft edge gradient dissolve mask
class _StickyCategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  final Color backgroundColor;

  _StickyCategoryHeaderDelegate({
    required this.height,
    required this.child,
    required this.backgroundColor,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: height,
      color: backgroundColor,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: child),
          // The Soft Edge Dissolve Mask at the bottom of the sticky header
          Positioned(
            left: 0,
            right: 0,
            bottom: -14,
            height: 14,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      backgroundColor,
                      backgroundColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyCategoryHeaderDelegate oldDelegate) {
    return oldDelegate.height != height ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.child != child;
  }
}
