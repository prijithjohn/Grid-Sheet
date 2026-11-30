import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/worksheet/worksheet_model.dart';

/// Compact, touch-friendly zoom controls `[ − ] [ 100% ] [ + ]` for mobile viewports.
class MobileZoomControl extends StatelessWidget {
  const MobileZoomControl({super.key, required this.state});

  final WorkbookState state;

  void _zoomOut() {
    final current = state.activeWorksheet.zoomFactor;
    final next = (((current - 0.10) * 100).round() / 100.0).clamp(
      Worksheet.minZoomFactor,
      Worksheet.maxZoomFactor,
    );
    state.setZoomFactor(next);
  }

  void _zoomIn() {
    final current = state.activeWorksheet.zoomFactor;
    final next = (((current + 0.10) * 100).round() / 100.0).clamp(
      Worksheet.minZoomFactor,
      Worksheet.maxZoomFactor,
    );
    state.setZoomFactor(next);
  }

  void _resetZoom() {
    state.resetZoom();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final zoom = state.activeWorksheet.zoomFactor;
        final percentage = (zoom * 100).round();
        final canZoomOut = zoom > Worksheet.minZoomFactor + 0.001;
        final canZoomIn = zoom < Worksheet.maxZoomFactor - 0.001;

        return Container(
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.neutralBorder, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Zoom Out Button [ - ]
              InkWell(
                key: const Key('mobile_zoom_out_button'),
                onTap: canZoomOut ? _zoomOut : null,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(3),
                ),
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.remove,
                    size: 16,
                    color: canZoomOut
                        ? AppColors.textPrimary
                        : AppColors.textSecondary.withValues(alpha: 0.35),
                  ),
                ),
              ),

              // Zoom Percentage Label [ 100% ]
              Tooltip(
                message: 'Reset zoom to 100%',
                child: InkWell(
                  key: const Key('mobile_zoom_percentage_label'),
                  onTap: _resetZoom,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    child: Text(
                      '$percentage%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
              ),

              // Zoom In Button [ + ]
              InkWell(
                key: const Key('mobile_zoom_in_button'),
                onTap: canZoomIn ? _zoomIn : null,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(3),
                ),
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.add,
                    size: 16,
                    color: canZoomIn
                        ? AppColors.textPrimary
                        : AppColors.textSecondary.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
