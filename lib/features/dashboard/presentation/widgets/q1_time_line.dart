import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/models/chart_model.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../../core/color.dart';
import '../provider/q1_time_line_groupe_provider.dart';

class Q1MultiSplineChart extends ConsumerWidget {
  const Q1MultiSplineChart({super.key});

  String _formatDate(String raw) {
    // "2026-01-15" → "15-01-26"
    final parts = raw.split('-');
    if (parts.length != 3) return raw;
    final year = parts[0].substring(2); // "26"
    final month = parts[1];             // "01"
    final day = parts[2];               // "15"
    return '$day-$month-$year';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(q1TimelineGroupsProvider);

    return RepaintBoundary(
      child: groupsAsync.when(
        data: (groups) => SfCartesianChart(
          legend: const Legend(isVisible: false, position: LegendPosition.bottom),
          tooltipBehavior: TooltipBehavior(
            enable: true,
            header: '',
            canShowMarker: true,
            format: 'point.x : point.y%',
            activationMode: ActivationMode.singleTap,
          ),
          plotAreaBorderWidth: 0,
          primaryXAxis: CategoryAxis(
            majorGridLines: const MajorGridLines(width: 0),
            axisLine: const AxisLine(width: 0),
            labelRotation: -45,
            axisLabelFormatter: (AxisLabelRenderDetails details) {
              return ChartAxisLabel(_formatDate(details.text), details.textStyle);
            },
          ),
          primaryYAxis: const NumericAxis(
            axisLine: AxisLine(width: 0),
            majorGridLines: MajorGridLines(width: 0.5, dashArray: [5, 5]),
            minimum: 0,
            maximum: 109,
          ),
          series: <SplineSeries<ChartDataSpline, String>>[
            ...groups.where((group) => group.isVisible).map((group) {
              return SplineSeries<ChartDataSpline, String>(
                name: group.name,
                dataSource: group.data,
                xValueMapper: (ChartDataSpline d, _) => d.x,
                yValueMapper: (ChartDataSpline d, _) => d.y,
                color: group.color,
                width: 2.5,
                enableTooltip: true,
                animationDuration: 800,
                  markerSettings: MarkerSettings(
                    isVisible: true,  // ← change false en true
                    height: 4,
                    width: 4,
                    shape: DataMarkerType.circle,
                    borderWidth: 2,
                    borderColor: group.color,
                  ),
              );
            }).toList(),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text("Erreur: $err")),
      ),
    );
  }
}