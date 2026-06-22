import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../../core/color.dart';
import '../provider/q0_time_line_provider.dart';

class Q0SplineChart extends ConsumerWidget {
  const Q0SplineChart({super.key});

  String _formatDate(String raw) {
    // "2026-01-15" → "15-01-26"
    final parts = raw.split('-');
    if (parts.length != 3) return raw;
    final year = parts[0].substring(2); // "26"
    final month = parts[1]; // "01"
    final day = parts[2]; // "15"
    return '$day-$month-$year';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timelineAsync = ref.watch(q0TimelineProvider);

    return RepaintBoundary(
      child: timelineAsync.when(
        data: (data) => SfCartesianChart(
          tooltipBehavior: TooltipBehavior(
            enable: true,
            header: '',
            canShowMarker: true,
            format: 'Date: point.x \nScore: point.y%',
            activationMode: ActivationMode.singleTap,
          ),
          plotAreaBorderWidth: 0,
          primaryXAxis: CategoryAxis(
            majorGridLines: const MajorGridLines(width: 0),
            axisLine: const AxisLine(width: 0),
            labelRotation: -45,
            axisLabelFormatter: (AxisLabelRenderDetails details) {
              return ChartAxisLabel(
                _formatDate(details.text),
                details.textStyle,
              );
            },
          ),
          primaryYAxis: const NumericAxis(
            axisLine: AxisLine(width: 0),
            majorGridLines: MajorGridLines(width: 0.5, dashArray: [5, 5]),
            minimum: 0,
            maximum: 109,
          ),
          series: <SplineSeries<ChartDataSpline, String>>[
            SplineSeries<ChartDataSpline, String>(
              name: 'Satisfaction (q0)',
              markerSettings: const MarkerSettings(
                isVisible: true,
                // ← change false en true
                height: 4,
                width: 4,
                shape: DataMarkerType.circle,
                borderWidth: 2,
                borderColor: AppColors.primaryBlue,
              ),
              dataSource: data,
              xValueMapper: (d, _) => d.x,
              yValueMapper: (d, _) => d.y,
              color: AppColors.primaryBlue,
              width: 2.5,
              animationDuration: 800,
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text("Erreur: $err")),
      ),
    );
  }
}
