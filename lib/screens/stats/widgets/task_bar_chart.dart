import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/app_colors.dart';
import '../../../data/controllers/task_controller.dart';
import '../../../models/task_log.dart';
import '../../../models/task_model.dart';

class TaskBarChart extends StatefulWidget {
  final TaskModel task;
  final int days; // 7 or 30

  const TaskBarChart({super.key, required this.task, required this.days});

  @override
  State<TaskBarChart> createState() => _TaskBarChartState();
}

class _TaskBarChartState extends State<TaskBarChart> {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();

    return StreamBuilder<List<TaskLog>>(
      stream: controller.watchLogsForTask(widget.task.id, widget.days),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 80,
            child: Center(
              child: CircularProgressIndicator(
                color: Colors.purple,
                strokeWidth: 2,
              ),
            ),
          );
        }

        final logs = snapshot.data ?? [];
        final spots = _buildSpots(logs);

        return SizedBox(
          height: 100,
          child: LineChart(
            LineChartData(
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (spot) => AppColors.card.withValues(alpha: 0.9),
                  getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                    return touchedBarSpots.map((barSpot) {
                      final date = DateTime.now().subtract(
                          Duration(days: widget.days - 1 - barSpot.x.toInt()));
                      final dateStr = "${date.day}/${date.month}";
                      return LineTooltipItem(
                        '$dateStr\n${barSpot.y.toInt()}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 1,
                getDrawingHorizontalLine: (value) {
                  return const FlLine(
                    color: Colors.white10,
                    strokeWidth: 0.5,
                  );
                },
              ),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: widget.days <= 7,
                    reservedSize: 22,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final date = DateTime.now().subtract(
                          Duration(days: widget.days - 1 - value.toInt()));
                      final idx = date.weekday - 1; // 0 to 6
                      if (idx < 0 || idx >= days.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          days[idx],
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: 0,
              maxX: (widget.days - 1).toDouble(),
              minY: 0,
              maxY: _getMaxY(logs),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: AppColors.primaryPurple,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: widget.days <= 7,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                      radius: 4,
                      color: AppColors.activePurple,
                      strokeWidth: 1.5,
                      strokeColor: Colors.white,
                    ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryPurple.withValues(alpha: 0.3),
                        AppColors.activePurple.withValues(alpha: 0.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<FlSpot> _buildSpots(List<TaskLog> logs) {
    final logMap = <String, TaskLog>{};
    for (final log in logs) {
      final key = '${log.date.year}-${log.date.month}-${log.date.day}';
      logMap[key] = log;
    }

    return List.generate(widget.days, (i) {
      final date = DateTime.now().subtract(Duration(days: widget.days - 1 - i));
      final key = '${date.year}-${date.month}-${date.day}';
      final log = logMap[key];

      double value = 0;
      if (log != null) {
        value = widget.task.type == 'counter'
            ? log.count.toDouble()
            : (log.done ? 1.0 : 0.0);
      }

      return FlSpot(i.toDouble(), value);
    });
  }

  double _getMaxY(List<TaskLog> logs) {
    if (widget.task.type == 'checkbox') return 1.5;
    if (logs.isEmpty) return 5;
    final max = logs.map((l) => l.count).reduce((a, b) => a > b ? a : b);
    return max < 5 ? 5 : max.toDouble() + 1;
  }
}
