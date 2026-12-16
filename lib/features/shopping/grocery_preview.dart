import 'package:flutter/material.dart';

import '../../design/typography.dart';

Future<List<String>?> previewGroceries(
  BuildContext context, {
  required Iterable<String> all,
  required Iterable<String> missing,
}) {
  final needed = missing.toSet();
  final items = {...needed, ...all}.toList();
  final checked = {...needed};
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final colors = Theme.of(ctx).colorScheme;
        final allChecked = checked.length == items.length;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Grocery preview',
                          style: SproutTypography.h2(color: colors.onSurface),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Add meals to this plan to make a grocery list.',
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${checked.length} of ${items.length} selected',
                            style: SproutTypography.small(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => update(() {
                            if (allChecked) {
                              checked.clear();
                            } else {
                              checked.addAll(items);
                            }
                          }),
                          child: Text(allChecked ? 'Clear all' : 'Select all'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final item = items[i];
                        return CheckboxListTile(
                          key: ValueKey(item),
                          controlAffinity: ListTileControlAffinity.leading,
                          value: checked.contains(item),
                          title: Text(
                            item,
                            style: SproutTypography.body(
                              color: colors.onSurface,
                            ),
                          ),
                          subtitle: needed.contains(item)
                              ? null
                              : const Text('In your pantry'),
                          onChanged: (v) => update(() {
                            if (v == true) {
                              checked.add(item);
                            } else {
                              checked.remove(item);
                            }
                          }),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      onPressed: checked.isEmpty
                          ? null
                          : () => Navigator.pop(
                              ctx,
                              items.where(checked.contains).toList(),
                            ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add to list'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}
