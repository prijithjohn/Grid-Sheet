import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

/// Dropdown button positioned on the right edge of a cell governed by a
/// [DataValidationType.list] rule, allowing the user to pick an allowed item.
class CellDropdownButton extends StatelessWidget {
  const CellDropdownButton({
    super.key,
    required this.state,
    required this.rule,
    required this.cellRect,
  });

  final WorkbookState state;
  final DataValidationRule rule;
  final Rect cellRect;

  @override
  Widget build(BuildContext context) {
    if (rule.listItems.isEmpty) return const SizedBox.shrink();

    // Position on right edge of active cell
    const buttonWidth = 20.0;
    final buttonHeight = cellRect.height.clamp(16.0, 26.0);
    final left = (cellRect.right - buttonWidth).clamp(0.0, double.infinity);
    final top = cellRect.top + (cellRect.height - buttonHeight) / 2;

    return Positioned(
      left: left,
      top: top,
      width: buttonWidth,
      height: buttonHeight,
      child: Material(
        color: Colors.transparent,
        child: PopupMenuButton<String>(
          tooltip: 'Select from allowed list',
          padding: EdgeInsets.zero,
          icon: Container(
            width: buttonWidth,
            height: buttonHeight,
            decoration: BoxDecoration(
              color: AppColors.recessedChrome,
              border: Border.all(color: AppColors.neutralBorder, width: 0.8),
              borderRadius: BorderRadius.circular(2),
            ),
            child: const Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: AppColors.textPrimary,
            ),
          ),
          onSelected: (item) {
            state.editActiveCell(item);
          },
          itemBuilder: (context) {
            return rule.listItems.map((item) {
              return PopupMenuItem<String>(
                value: item,
                height: 32,
                child: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              );
            }).toList();
          },
        ),
      ),
    );
  }
}
