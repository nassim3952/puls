import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/color.dart';
import 'package:puls/core/models/chart_model.dart';
import 'package:puls/features/dashboard/presentation/provider/dashboard_charts_provider.dart';
import 'spline_selection_provider.dart';

final q1TimelineGroupsProvider = Provider<AsyncValue<List<SplineGroup>>>((ref) {
  final chartsAsync = ref.watch(dashboardChartsProvider);
  final selectedLabel = ref.watch(splineSelectionProvider);

  return chartsAsync.whenData((charts) {
    if (charts.q1Timeline.isEmpty) return [];

    final Map<String, dynamic> categories = {
      'Oui totalement': AppColors.primaryBlue,
      'En partie':      AppColors.primaryWarning,
      'Non':            AppColors.primaryError,
      'En attente':     AppColors.primaryNeutral,
    };

    return categories.entries.map((entry) {
      final categoryKey   = entry.key;
      final categoryLabel = categoryKey.toUpperCase();

      final points = charts.q1Timeline
          .where((p) => p.label == categoryKey)
          .map((p) => ChartDataSpline(p.day, p.pct))
          .toList();

      return SplineGroup(
        name:      categoryLabel,
        color:     entry.value,
        data:      points,
        isVisible: selectedLabel == categoryLabel,
      );
    }).toList();
  });
});