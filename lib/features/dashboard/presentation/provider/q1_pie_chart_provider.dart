import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/color.dart';
import 'dashboard_charts_provider.dart';
import 'spline_selection_provider.dart';

class ChartDataPie {
  final String label;
  final double value;
  final Color color;
  ChartDataPie({required this.label, required this.value, required this.color});
}

final q1PieChartProvider = Provider<AsyncValue<List<ChartDataPie>>>((ref) {
  final selectedLabel = ref.watch(splineSelectionProvider);

  return ref.watch(dashboardChartsProvider).whenData((charts) {
    // Fallback : si la sélection actuelle n'est pas dans les données, on corrige
    final availableLabels = charts.q1Distribution.map((e) => e.label).toList();
    ref.read(splineSelectionProvider.notifier).initWithAvailableLabels(availableLabels);

    return charts.q1Distribution.map((item) {
      final upperLabel = item.label.toUpperCase();
      final isActive = selectedLabel == upperLabel;
      return ChartDataPie(
        label: upperLabel,
        value: item.pct,
        color: isActive ? item.color : Colors.grey.withOpacity(0.25),
      );
    }).toList();
  });
});

extension StringExtension on String {
  String capitalize() =>
      isNotEmpty ? '${this[0].toUpperCase()}${substring(1)}' : '';
}