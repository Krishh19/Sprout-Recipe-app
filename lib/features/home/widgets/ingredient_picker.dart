import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/components/sprout_bouncy_tap.dart';
import '../../../design/components/sprout_illustration.dart';
import '../../../design/motion.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/theme.dart';
import '../../../design/typography.dart';
import '../../../providers/app_providers.dart';

/// The same pantry editor is used on Home and in inventory management.
class IngredientPicker extends ConsumerStatefulWidget {
  final bool showChips;
  const IngredientPicker({super.key, this.showChips = true});
  @override
  ConsumerState<IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends ConsumerState<IngredientPicker> {
  final _field = TextEditingController();
  static const _suggestions = [
    'Tomato',
    'Paneer',
    'Spinach',
    'Potato',
    'Rice',
    'Egg',
    'Carrot',
    'Bread',
    'Onion',
    'Cheese',
    'Broccoli',
    'Chicken',
    'Mushroom',
    'Tofu',
    'Lemon',
  ];
  static const _colors = [
    SproutTint.peach,
    SproutTint.mango,
    SproutTint.mint,
    SproutTint.lilac,
    SproutTint.sky,
  ];

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _add(String value, {bool typed = false}) async {
    final items = value
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (items.isEmpty) return;
    try {
      await ref.read(pantryProvider.notifier).addItems(items);
      if (mounted && typed && _field.text == value) {
        _field.clear();
        FocusScope.of(context).unfocus();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save ingredients. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(pantryProvider).value ?? const <String>[];
    final palette = context.sproutColors;
    final duration = SproutMotion.scaled(context, SproutMotion.medium);
    final suggestions = _suggestions
        .where((e) => !items.contains(e.toLowerCase()))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _field,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (v) => _add(v, typed: true),
            textInputAction: TextInputAction.done,
            style: SproutTypography.body(color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: 'Add ingredients, e.g. rice, peas',
              hintStyle: SproutTypography.small(color: palette.textSecondary),
              filled: true,
              fillColor: palette.surface,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: palette.border, width: 1.4),
              ),
              prefixIcon: Icon(
                Icons.kitchen_outlined,
                color: palette.accent,
                size: 21,
              ),
              suffixIcon: IconButton(
                tooltip: 'Add to pantry',
                icon: Icon(
                  Icons.add_circle_rounded,
                  color: palette.accent,
                  size: 29,
                ),
                onPressed: () => _add(_field.text, typed: true),
              ),
            ),
          ),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 72 + MediaQuery.textScalerOf(context).scale(17),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: suggestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, index) {
                final name = suggestions[index];
                final asset = SproutIngredientAssets.resolve(name);
                final tint =
                    _colors[_suggestions.indexOf(name) % _colors.length];
                return Semantics(
                  button: true,
                  label: 'Add $name',
                  excludeSemantics: true,
                  onTap: () => _add(name),
                  child: SproutBouncyTap(
                    key: ValueKey(name),
                    onTap: () => _add(name),
                    child: Column(
                      children: [
                        SizedBox.square(
                          dimension: 64,
                          child: Stack(
                            children: [
                              Container(
                                clipBehavior: Clip.antiAlias,
                                width: 60,
                                height: 60,
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: tint.of(context),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: asset == null
                                    ? const Icon(Icons.eco_outlined)
                                    : Transform.scale(
                                        scale: 2.1,
                                        child: Image.asset(
                                          asset,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: palette.surface,
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 16,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          name,
                          style: SproutTypography.caption(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        if (widget.showChips)
          AnimatedSize(
            duration: duration,
            alignment: Alignment.topLeft,
            curve: SproutMotion.entrance,
            child: items.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final name in items.reversed.take(6))
                          SproutPop(
                            key: ValueKey(name),
                            child: InputChip(
                              label: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              backgroundColor: SproutTint.mint.of(context),
                              side: BorderSide.none,
                              deleteIcon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                              ),
                              onDeleted: () async {
                                try {
                                  await ref
                                      .read(pantryProvider.notifier)
                                      .removeItem(name);
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not remove ingredient. Try again.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        if (items.length > 6)
                          Chip(label: Text('+${items.length - 6} more')),
                      ],
                    ),
                  ),
          ),
      ],
    );
  }
}
