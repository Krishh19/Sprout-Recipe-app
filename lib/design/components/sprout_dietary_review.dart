import 'package:flutter/material.dart';

import '../../core/dietary_restrictions.dart';
import '../colors.dart';
import '../radii.dart';

class SproutDietaryReview extends StatelessWidget {
  final Set<DietaryRestriction> restrictions;
  final List<DietaryFinding> findings;

  const SproutDietaryReview({
    super.key,
    required this.restrictions,
    required this.findings,
  });

  @override
  Widget build(BuildContext context) {
    if (restrictions.isEmpty) return const SizedBox.shrink();
    final conflicts = findings.where((item) => item.conflict).length;
    return Card(
      color: SproutColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: SproutRadii.card,
        side: BorderSide(
          color: conflicts == 0
              ? SproutColors.sage.withValues(alpha: 0.4)
              : Theme.of(context).colorScheme.error.withValues(alpha: 0.45),
        ),
      ),
      child: ExpansionTile(
        leading: Icon(
          conflicts == 0
              ? Icons.fact_check_outlined
              : Icons.warning_amber_rounded,
        ),
        title: Text(
          conflicts > 0
              ? 'Ingredient conflicts found'
              : findings.isNotEmpty
              ? 'Check ingredient labels'
              : 'Dietary ingredient review',
        ),
        subtitle: Text(
          restrictions.map((restriction) => restriction.label).join(' · '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final finding in findings)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${finding.conflict ? 'Listed' : 'Verify'} · '
                '${finding.restriction.label} · ${finding.ingredient}',
              ),
            ),
          if (findings.isEmpty)
            const Text('No matches found in the listed ingredients.'),
          const SizedBox(height: 8),
          const Text(
            'Check package labels and cross-contact. Sodium totals require per-serving nutrition data.',
          ),
        ],
      ),
    );
  }
}
