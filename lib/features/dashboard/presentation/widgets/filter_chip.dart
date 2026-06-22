import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/color.dart';
import '../provider/spline_selection_provider.dart';

class LegendChip extends ConsumerWidget {
  final String label;
  final Color color;

  const LegendChip({
    super.key,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(splineSelectionProvider);
    final isSelected = selected == label.toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          ref.read(splineSelectionProvider.notifier).selectSpline(label);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: isSelected ? color : Colors.grey.withOpacity(0.5),
              fontWeight: isSelected ? FontWeight.w900 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}

class SplineLegendHeader extends StatelessWidget {
  const SplineLegendHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LegendChip(label: "Oui totalement", color: AppColors.primaryBlue),
            LegendChip(label: "En partie", color: AppColors.primaryWarning),
            LegendChip(label: "Non", color: AppColors.primaryError),
            LegendChip(label: "En attente", color: AppColors.primaryNeutral),
          ],
        ),
      ),
    );
  }
}