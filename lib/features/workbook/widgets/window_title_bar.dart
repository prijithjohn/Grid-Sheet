import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';

/// Custom Windows title command bar matching Stitch Screen 1.
///
/// Displays application branding, document name, unsaved changes indicator,
/// command search bar, and desktop window controls.
class WindowTitleBar extends StatelessWidget {
  const WindowTitleBar({
    super.key,
    required this.state,
    this.onMinimize,
    this.onMaximize,
    this.onClose,
    this.onSave,
  });

  final WorkbookState state;
  final VoidCallback? onMinimize;
  final VoidCallback? onMaximize;
  final VoidCallback? onClose;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final fileName = state.filePath != null
            ? state.filePath!.split(RegExp(r'[\\/]')).last
            : (state.title.isNotEmpty ? state.title : 'Book1.xlsx');

        return Container(
          width: double.infinity,
          height: AppDimensions.titleBarHeight,
          color: AppColors.primary,
          padding: const EdgeInsets.only(left: 10, right: 0),
          child: Row(
            children: [
              // App Logo / Monogram
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.canvasWhite,
                  borderRadius: BorderRadius.circular(2),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'G',
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // App Title
              const Text('Grid Sheet', style: AppTypography.titleBar),
              const SizedBox(width: 12),

              // Divider
              Container(
                height: 14,
                width: 1,
                color: AppColors.canvasWhite.withValues(alpha: 0.3),
              ),
              const SizedBox(width: 8),

              // Quick Access Save
              if (onSave != null) ...[
                Tooltip(
                  message: 'Save (Ctrl+S)',
                  child: InkWell(
                    key: const Key('quick_save_button'),
                    onTap: onSave,
                    borderRadius: BorderRadius.circular(2),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.save_outlined,
                        size: 15,
                        color: AppColors.canvasWhite.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // Quick Access Undo (Global across all ribbon tabs)
              Tooltip(
                message: 'Undo (Ctrl+Z)',
                child: InkWell(
                  key: const Key('quick_undo_button'),
                  onTap: state.canUndo ? state.undo : null,
                  borderRadius: BorderRadius.circular(2),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.undo,
                      size: 15,
                      color: AppColors.canvasWhite.withValues(
                        alpha: state.canUndo ? 0.9 : 0.35,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),

              // Quick Access Redo (Global across all ribbon tabs)
              Tooltip(
                message: 'Redo (Ctrl+Y)',
                child: InkWell(
                  key: const Key('quick_redo_button'),
                  onTap: state.canRedo ? state.redo : null,
                  borderRadius: BorderRadius.circular(2),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.redo,
                      size: 15,
                      color: AppColors.canvasWhite.withValues(
                        alpha: state.canRedo ? 0.9 : 0.35,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // File Name & Dirty Indicator
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Text(
                  fileName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleBarDocument,
                ),
              ),
              if (state.isDirty) ...[
                const SizedBox(width: 6),
                Container(
                  key: const Key('dirty_indicator'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.deepGreen,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color: AppColors.canvasWhite.withValues(alpha: 0.4),
                      width: 0.5,
                    ),
                  ),
                  child: const Text(
                    'Edited',
                    style: AppTypography.titleBarBadge,
                  ),
                ),
              ],

              // Clean separation: Spacer pushes window controls to the far right
              const Spacer(),

              // Window Caption Controls (Flush right)
              _WindowCaptionButton(
                icon: Icons.remove,
                tooltip: 'Minimize',
                onPressed: onMinimize,
              ),
              _WindowCaptionButton(
                icon: Icons.crop_square,
                tooltip: 'Maximize',
                onPressed: onMaximize,
              ),
              _WindowCaptionButton(
                icon: Icons.close,
                tooltip: 'Close',
                isClose: true,
                onPressed: onClose,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WindowCaptionButton extends StatefulWidget {
  const _WindowCaptionButton({
    required this.icon,
    required this.tooltip,
    this.isClose = false,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final bool isClose;
  final VoidCallback? onPressed;

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.transparent;
    if (_isHovered) {
      bg = widget.isClose
          ? const Color(0xFFE81123)
          : AppColors.canvasWhite.withValues(alpha: 0.15);
    }

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Container(
            width: 44,
            height: AppDimensions.titleBarHeight,
            color: bg,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 14, color: AppColors.canvasWhite),
          ),
        ),
      ),
    );
  }
}
