import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/history/workbook_snapshot.dart';
import '../../../domain/workbook/workbook_model.dart';

/// Service managing in-memory workbook versions, point-in-time rollbacks,
/// and periodic auto-recovery snapshots.
class VersionHistoryService extends ChangeNotifier {
  VersionHistoryService({this.maxSnapshots = 25});

  static final VersionHistoryService instance = VersionHistoryService();

  final int maxSnapshots;
  final List<WorkbookSnapshot> _snapshots = [];
  Timer? _autoTimer;
  WorkbookState? _monitoredState;

  /// Ordered snapshots with newest first.
  List<WorkbookSnapshot> get snapshots => List.unmodifiable(_snapshots);

  /// Count of snapshots currently in history.
  int get snapshotCount => _snapshots.length;

  /// Whether an auto-recovery timer is actively ticking.
  bool get isAutoRecoveryActive => _autoTimer != null && _autoTimer!.isActive;

  /// Captures a new point-in-time snapshot of [workbook].
  WorkbookSnapshot captureSnapshot(
    Workbook workbook, {
    String? label,
    bool isAutoSnapshot = false,
  }) {
    final snapshot = WorkbookSnapshot.fromWorkbook(
      workbook,
      label: label,
      isAutoSnapshot: isAutoSnapshot,
    );

    // Enforce ring buffer capacity
    if (_snapshots.length >= maxSnapshots) {
      // Find oldest auto snapshot first
      final oldestAutoIndex = _snapshots.lastIndexWhere(
        (s) => s.isAutoSnapshot,
      );
      if (oldestAutoIndex != -1) {
        _snapshots.removeAt(oldestAutoIndex);
      } else {
        _snapshots.removeLast();
      }
    }

    _snapshots.insert(0, snapshot);
    notifyListeners();
    return snapshot;
  }

  /// Restores a fresh [Workbook] instance from the snapshot matching [id].
  Workbook? restoreSnapshot(String id) {
    final snapshot = _snapshots.where((s) => s.id == id).firstOrNull;
    if (snapshot == null) return null;
    return snapshot.createRestoredWorkbook();
  }

  /// Removes a specific snapshot by its [id].
  bool deleteSnapshot(String id) {
    final initialCount = _snapshots.length;
    _snapshots.removeWhere((s) => s.id == id);
    if (_snapshots.length < initialCount) {
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Clears all snapshot history.
  void clearHistory() {
    if (_snapshots.isNotEmpty) {
      _snapshots.clear();
      notifyListeners();
    }
  }

  /// Starts the auto-recovery background timer.
  /// When [state.isDirty] is true, automatically captures a snapshot every [interval].
  void startAutoTimer(
    WorkbookState state, {
    Duration interval = const Duration(minutes: 5),
  }) {
    stopAutoTimer();
    _monitoredState = state;
    _autoTimer = Timer.periodic(interval, (_) {
      final current = _monitoredState;
      if (current != null && current.isDirty) {
        captureSnapshot(current.workbook, isAutoSnapshot: true);
      }
    });
  }

  /// Stops and disposes the auto-recovery timer.
  void stopAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = null;
    _monitoredState = null;
  }

  @override
  void dispose() {
    stopAutoTimer();
    super.dispose();
  }
}
