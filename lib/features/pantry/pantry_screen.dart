import '../home/widgets/ingredient_picker.dart';
import '../../design/sprout_assets.dart';
import '../../design/components/sprout_illustration.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/colors.dart';
import '../../models/pantry_item.dart';
import '../../providers/app_providers.dart';
import '../../services/receipt_ocr_service.dart';
import 'receipt_import_screen.dart';

class PantryScreen extends ConsumerWidget {
  final ValueChanged<String>? onFindRecipes;

  const PantryScreen({super.key, this.onFindRecipes});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    PantryItem item,
  ) async {
    final changes = await showDialog<({String quantity, DateTime? expiry})>(
      context: context,
      builder: (_) => _PantryItemEditor(item: item),
    );
    if (changes == null || !context.mounted) return;
    try {
      await ref
          .read(pantryRepositoryProvider)
          .updateItemDetails(
            item.id,
            quantity: changes.quantity,
            expiresAt: changes.expiry,
          );
      if (context.mounted) ref.invalidate(pantryItemsProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save changes. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pantry = ref.watch(pantryItemsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pantry'),
        actions: [
          if (ReceiptOcrService.isSupported)
            IconButton(
              tooltip: 'Scan a receipt',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ReceiptImportScreen()),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: pantry.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(pantryItemsProvider),
              child: const Text('Retry loading pantry'),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.all(20),
                    child: SproutPageTitle(
                      title: 'Fill your pantry',
                      asset: SproutAssets.mascotIdle,
                      subtitle:
                          'Add groceries here or scan them with your camera.',
                    ),
                  ),
                  IngredientPicker(),
                ],
              );
            }
            final ordered = [...items]
              ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: ordered.length + 1,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == 0) return const IngredientPicker(showChips: false);
                final item = ordered[index - 1];
                final date = item.expiresAt;
                final asset = SproutIngredientAssets.resolve(item.name);
                final dateLabel = date == null
                    ? ''
                    : ' · ${item.expiryEstimated ? 'Est. ' : ''}use by ${MaterialLocalizations.of(context).formatShortDate(date)}';
                return ListTile(
                  title: Text(item.name),
                  subtitle: Text('${item.quantity}$dateLabel'),
                  leading: CircleAvatar(
                    backgroundColor: (switch (item.freshness) {
                      PantryFreshness.fresh => SproutTint.mint,
                      PantryFreshness.expiringSoon => SproutTint.mango,
                      PantryFreshness.expired => SproutTint.peach,
                    }).of(context),
                    child: asset != null
                        ? Transform.scale(
                            scale: 2,
                            child: Image.asset(asset, width: 32, height: 32),
                          )
                        : Icon(
                            Icons.kitchen_outlined,
                            color: SproutColors.accent,
                          ),
                  ),
                  onTap: () => _edit(context, ref, item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onFindRecipes != null)
                        IconButton(
                          tooltip: 'Search for ${item.name}',
                          icon: const Icon(Icons.search),
                          onPressed: () {
                            Navigator.of(context).pop();
                            onFindRecipes!(item.name);
                          },
                        ),
                      IconButton(
                        tooltip: 'Remove ${item.name}',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text('Remove ${item.name}?'),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Remove'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true && context.mounted) {
                            try {
                              await ref
                                  .read(pantryProvider.notifier)
                                  .removeItem(item.name);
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
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PantryItemEditor extends StatefulWidget {
  final PantryItem item;
  const _PantryItemEditor({required this.item});

  @override
  State<_PantryItemEditor> createState() => _PantryItemEditorState();
}

class _PantryItemEditorState extends State<_PantryItemEditor> {
  late final TextEditingController _quantity = TextEditingController(
    text: widget.item.quantity,
  );
  DateTime? _expiry;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expiry = _expiry ?? widget.item.expiresAt;
    return AlertDialog(
      title: Text(widget.item.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _quantity,
            decoration: const InputDecoration(labelText: 'Quantity'),
            onChanged: (_) => setState(() {}),
          ),
          TextButton.icon(
            onPressed: () async {
              final selected = await showDatePicker(
                context: context,
                initialDate: expiry ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2200),
              );
              if (mounted && selected != null) {
                setState(() => _expiry = selected);
              }
            },
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              expiry == null
                  ? 'Choose use-by date'
                  : MaterialLocalizations.of(context).formatMediumDate(expiry),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _quantity.text.trim().isEmpty
              ? null
              : () {
                  Navigator.of(context)
                      .pop((quantity: _quantity.text.trim(), expiry: _expiry));
                },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
