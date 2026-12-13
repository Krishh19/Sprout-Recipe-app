import 'package:flutter/material.dart';

import '../../models/recipe.dart';
import '../colors.dart';
import '../motion.dart';
import '../theme.dart';
import '../typography.dart';
import 'sprout_diet_badge.dart';
import 'sprout_illustration.dart';
import 'sprout_recipe_image.dart';

class SproutRecipeRow extends StatelessWidget {
  final Recipe recipe;
  final VoidCallback? onTap, onFavoriteToggle;
  const SproutRecipeRow({
    super.key,
    required this.recipe,
    this.onTap,
    this.onFavoriteToggle,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.sproutColors;
    final ready = recipe.missingIngredients.isEmpty;
    final size = MediaQuery.sizeOf(context).width < 360 ? 70.0 : 90.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: palette.border),
          borderRadius: BorderRadius.circular(23),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 2, 10),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Hero(
                      tag: 'recipe_image_${recipe.id}',
                      child: SproutRecipeImage(
                        imageUrl: recipe.imageUrl,
                        title: recipe.title,
                        cuisine: recipe.cuisine,
                        width: size,
                        height: size,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    if (recipe.matchedIngredients.isNotEmpty)
                      Positioned(
                        bottom: -4,
                        right: -5,
                        child: _MatchDial(recipe.matchPercentage),
                      ),
                  ],
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (recipe.matchedIngredients.isNotEmpty) ...[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: (ready ? SproutTint.mint : SproutTint.mango)
                                .of(context),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            child: Text(
                              ready
                                  ? 'Ready to cook'
                                  : '${recipe.missingIngredients.length} missing',
                              style: SproutTypography.caption(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                      ],
                      Text(
                        recipe.displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: SproutTypography.h3(color: palette.textPrimary)
                            .copyWith(
                              fontSize: 17,
                              height: 1.16,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          SproutDietBadge(diet: recipe.diet, size: 12),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${recipe.totalTimeMins} min · ${recipe.cuisine}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SproutTypography.small(
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!ready) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Need ${recipe.missingIngredients.join(', ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SproutTypography.caption(
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onFavoriteToggle != null)
                  IconButton(
                    tooltip: recipe.isSaved ? 'Unsave recipe' : 'Save recipe',
                    onPressed: onFavoriteToggle,
                    icon: AnimatedSwitcher(
                      duration: SproutMotion.scaled(
                        context,
                        SproutMotion.medium,
                      ),
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        recipe.isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        key: ValueKey(recipe.isSaved),
                        color: recipe.isSaved
                            ? SproutColors.tomato
                            : palette.accent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MatchDial extends StatelessWidget {
  final double percentage;
  const _MatchDial(this.percentage);
  @override
  Widget build(BuildContext context) {
    final colors = context.sproutColors;
    return Semantics(
      label: '${percentage.round()}% ingredient match',
      child: Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
        ),
        child: TweenAnimationBuilder<double>(
          duration: SproutMotion.scaled(context, SproutMotion.reveal),
          curve: SproutMotion.entrance,
          tween: Tween(begin: 0, end: percentage.clamp(0, 100).toDouble()),
          builder: (_, v, child) => Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  value: v / 100,
                  backgroundColor: colors.border,
                  color: colors.accent,
                  strokeCap: StrokeCap.round,
                ),
              ),
              FittedBox(
                child: Text(
                  '${v.round()}%',
                  style: SproutTypography.smallBold().copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
