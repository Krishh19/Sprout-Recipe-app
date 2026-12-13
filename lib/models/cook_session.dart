import 'cooking_timer.dart';
import 'recipe.dart';

/// A snapshot of an in-progress cooking session so the user can
/// leave and resume later exactly where they left off.
class CookSession {
  final Recipe recipe;
  final int currentStep;

  final int? servings;
  final CookingTimer? stepTimer;
  final List<CookingTimer> timers;

  const CookSession({
    required this.recipe,
    required this.currentStep,
    this.servings,
    this.stepTimer,
    this.timers = const [],
  });

  Map<String, dynamic> toJson() => {
    'recipe': recipe.toJson(),
    'current_step': currentStep,
    'servings': servings,
    'step_timer': stepTimer?.toJson(),
    'timers': timers.map((timer) => timer.toJson()).toList(),
  };

  factory CookSession.fromJson(Map<String, dynamic> json) {
    return CookSession(
      recipe: Recipe.fromJson(json['recipe'] as Map<String, dynamic>),
      currentStep: (json['current_step'] as num?)?.toInt() ?? 0,
      servings: (json['servings'] as num?)?.toInt(),
      stepTimer: switch (json['step_timer']) {
        final Map<String, dynamic> timer => CookingTimer.fromJson(timer),
        _ => null,
      },
      timers: ((json['timers'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CookingTimer.fromJson)
          .toList(),
    );
  }
}
