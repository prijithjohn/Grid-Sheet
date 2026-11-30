import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';

class ZoomDialog {
  static const _presets = [25, 50, 75, 100, 125, 150, 200];

  static Future<void> show(BuildContext context, WorkbookState state) =>
      showDialog<void>(
        context: context,
        builder: (context) => _ZoomDialogContent(state: state),
      );
}

class _ZoomDialogContent extends StatefulWidget {
  const _ZoomDialogContent({required this.state});

  final WorkbookState state;

  @override
  State<_ZoomDialogContent> createState() => _ZoomDialogContentState();
}

class _ZoomDialogContentState extends State<_ZoomDialogContent> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: '${(widget.state.activeWorksheet.zoomFactor * 100).round()}',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyCustomZoom() {
    final percent = int.tryParse(_controller.text.trim());
    if (percent == null || percent < 25 || percent > 200) {
      setState(() => _errorText = 'Enter a value from 25 to 200.');
      return;
    }
    widget.state.setZoomFactor(percent / 100);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.canvasWhite,
      title: const Text('Zoom'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final percent in ZoomDialog._presets)
                  ChoiceChip(
                    label: Text('$percent%'),
                    selected:
                        (widget.state.activeWorksheet.zoomFactor * 100)
                            .round() ==
                        percent,
                    onSelected: (_) {
                      widget.state.setZoomFactor(percent / 100);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Custom zoom',
                suffixText: '%',
                errorText: _errorText,
              ),
              onSubmitted: (_) => _applyCustomZoom(),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _applyCustomZoom, child: const Text('Apply')),
      ],
    );
  }
}
