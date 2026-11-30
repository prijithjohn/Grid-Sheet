import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that inserts a [SheetChart] onto a worksheet.
class InsertChartCommand extends Command {
  InsertChartCommand({required this.worksheet, required this.chart});

  final Worksheet worksheet;
  final SheetChart chart;

  @override
  String get description =>
      'Insert ${chart.type.displayName} Chart "${chart.title}"';

  @override
  void execute() {
    worksheet.addChart(chart);
  }

  @override
  void undo() {
    worksheet.removeChart(chart.id);
  }
}

/// Reversible command that deletes a [SheetChart] from a worksheet.
class DeleteChartCommand extends Command {
  DeleteChartCommand({required this.worksheet, required this.chart});

  final Worksheet worksheet;
  final SheetChart chart;

  @override
  String get description => 'Delete Chart "${chart.title}"';

  @override
  void execute() {
    worksheet.removeChart(chart.id);
  }

  @override
  void undo() {
    worksheet.addChart(chart);
  }
}

/// Reversible command that updates an existing [SheetChart] (position, size, title, type, legend).
class UpdateChartCommand extends Command {
  UpdateChartCommand({
    required this.worksheet,
    required this.oldChart,
    required this.newChart,
  });

  final Worksheet worksheet;
  final SheetChart oldChart;
  final SheetChart newChart;

  @override
  String get description => 'Modify Chart "${newChart.title}"';

  @override
  void execute() {
    worksheet.updateChart(newChart);
  }

  @override
  void undo() {
    worksheet.updateChart(oldChart);
  }
}
