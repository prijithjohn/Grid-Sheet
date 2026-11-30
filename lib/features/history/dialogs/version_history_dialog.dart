import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/history/workbook_snapshot.dart';
import '../services/version_history_service.dart';

/// Modal dialog providing interactive timeline browsing, difference comparison,
/// manual snapshot capture, and rollback restoration for a workbook.
class VersionHistoryDialog extends StatefulWidget {
  const VersionHistoryDialog({super.key, required this.state, this.service});

  final WorkbookState state;
  final VersionHistoryService? service;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    VersionHistoryService? service,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) =>
          VersionHistoryDialog(state: state, service: service),
    );
  }

  @override
  State<VersionHistoryDialog> createState() => _VersionHistoryDialogState();
}

class _VersionHistoryDialogState extends State<VersionHistoryDialog> {
  late VersionHistoryService _service;
  String? _selectedSnapshotId;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? VersionHistoryService.instance;
    _service.addListener(_onServiceUpdate);
    if (_service.snapshots.isNotEmpty) {
      _selectedSnapshotId = _service.snapshots.first.id;
    }
  }

  void _onServiceUpdate() {
    if (mounted) {
      setState(() {
        if (_selectedSnapshotId != null &&
            !_service.snapshots.any((s) => s.id == _selectedSnapshotId)) {
          _selectedSnapshotId = _service.snapshots.isNotEmpty
              ? _service.snapshots.first.id
              : null;
        }
      });
    }
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceUpdate);
    super.dispose();
  }

  void _promptSaveManualSnapshot() {
    final controller = TextEditingController();
    showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Current Version'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Version Label (optional)',
            hintText: 'e.g. Before Q4 recalculation',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          onSubmitted: (val) => Navigator.of(ctx).pop(val),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Snapshot'),
          ),
        ],
      ),
    ).then((label) {
      if (label != null) {
        final snap = _service.captureSnapshot(
          widget.state.workbook,
          label: label,
          isAutoSnapshot: false,
        );
        setState(() {
          _selectedSnapshotId = snap.id;
        });
      }
    });
  }

  void _restoreSelected(WorkbookSnapshot snapshot) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Version?'),
        content: Text(
          'Restoring "${snapshot.label}" will replace the current workbook contents with this version.\n\n'
          'Are you sure you want to proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Restore'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        final restored = _service.restoreSnapshot(snapshot.id);
        if (restored != null) {
          widget.state.loadWorkbook(restored);
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Restored version: "${snapshot.label}"'),
              backgroundColor: AppColors.primary,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshots = _service.snapshots;
    final selected =
        snapshots.where((s) => s.id == _selectedSnapshotId).firstOrNull ??
        (snapshots.isNotEmpty ? snapshots.first : null);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 780,
        height: 580,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.history,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          const Text(
                            'Version History & Auto-Recovery',
                            style: TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${snapshots.length} saved',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Track workbook versions, inspect differences, and rollback safely.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Action Toolbar
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _promptSaveManualSnapshot,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: const Text('Save Current Version'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
                const Spacer(),
                if (snapshots.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () {
                      _service.clearHistory();
                      setState(() => _selectedSnapshotId = null);
                    },
                    icon: const Icon(
                      Icons.delete_sweep_outlined,
                      size: 16,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'Clear All',
                      style: TextStyle(color: Colors.red),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red.shade200),
                    ),
                  ),
              ],
            ),
            const Divider(height: 24),

            // Content Body
            Expanded(
              child: snapshots.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.history_toggle_off,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No Versions Saved Yet',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Click "Save Current Version" to capture a checkpoint,\nor continue editing to accumulate auto-recovery snapshots.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left List
                        SizedBox(
                          width: 280,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: AppColors.neutralBorder,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ListView.separated(
                              itemCount: snapshots.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1, thickness: 1),
                              itemBuilder: (context, index) {
                                final snap = snapshots[index];
                                final isSel = snap.id == selected?.id;
                                final timeStr =
                                    '${snap.timestamp.hour.toString().padLeft(2, '0')}:${snap.timestamp.minute.toString().padLeft(2, '0')}:${snap.timestamp.second.toString().padLeft(2, '0')}';

                                return ListTile(
                                  dense: true,
                                  selected: isSel,
                                  selectedTileColor: AppColors.primary
                                      .withValues(alpha: 0.08),
                                  leading: Icon(
                                    snap.isAutoSnapshot
                                        ? Icons.autorenew
                                        : Icons.bookmark_outline,
                                    size: 18,
                                    color: snap.isAutoSnapshot
                                        ? Colors.orange.shade800
                                        : AppColors.primary,
                                  ),
                                  title: Text(
                                    snap.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSel
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSel
                                          ? AppColors.primary
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '$timeStr • ${snap.cellCount} cells',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 16,
                                    ),
                                    onPressed: () =>
                                        _service.deleteSnapshot(snap.id),
                                    tooltip: 'Delete this snapshot',
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _selectedSnapshotId = snap.id;
                                    });
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Right Detail
                        Expanded(
                          child: selected == null
                              ? const SizedBox.shrink()
                              : _buildDetailPane(selected),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailPane(WorkbookSnapshot snapshot) {
    final diff = snapshot.computeDiff(widget.state.workbook);
    final timeStr =
        '${snapshot.timestamp.year}-${snapshot.timestamp.month.toString().padLeft(2, '0')}-${snapshot.timestamp.day.toString().padLeft(2, '0')} '
        '${snapshot.timestamp.hour.toString().padLeft(2, '0')}:${snapshot.timestamp.minute.toString().padLeft(2, '0')}:${snapshot.timestamp.second.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.neutralBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          snapshot.label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: snapshot.isAutoSnapshot
                              ? Colors.orange.shade100
                              : Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          snapshot.isAutoSnapshot
                              ? 'Auto-Recovery'
                              : 'Manual Version',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: snapshot.isAutoSnapshot
                                ? Colors.orange.shade900
                                : Colors.blue.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Saved on $timeStr',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Metrics grid
                  Row(
                    children: [
                      _metricCard('Worksheets', '${snapshot.sheetCount}'),
                      const SizedBox(width: 10),
                      _metricCard('Populated Cells', '${snapshot.cellCount}'),
                      const SizedBox(width: 10),
                      _metricCard(
                        'Size',
                        '${(snapshot.byteSize / 1024).toStringAsFixed(1)} KB',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Differences Box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.compare_arrows,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Differences vs Current Workbook',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          diff.summary,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: diff.hasChanges
                                ? Colors.indigo.shade800
                                : Colors.green.shade800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Active: ${diff.currentCells} cells  |  Version: ${diff.snapshotCells} cells',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Restore Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _restoreSelected(snapshot),
              icon: const Icon(Icons.restore_page_outlined, size: 18),
              label: const Text('Restore This Version'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
