import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/keyboard/custom_shortcuts_manager.dart';

void main() {
  group('Feature 14: Custom Keyboard Shortcuts Unit Tests', () {
    late CustomShortcutsManager manager;

    setUp(() {
      manager = CustomShortcutsManager();
    });

    test('CustomShortcutsManager initializes with default commands', () {
      expect(manager.commands.isNotEmpty, isTrue);
      final copyCmd = manager.commands.firstWhere((c) => c.id == 'copy');
      expect(copyCmd.name, equals('Copy'));
      expect(copyCmd.activeDisplay, equals('Ctrl + C'));
      expect(copyCmd.isCustomized, isFalse);
    });

    test('formatActivator formats modifiers and trigger keys clearly', () {
      const act1 = SingleActivator(LogicalKeyboardKey.keyZ, control: true);
      expect(
        ShortcutCommandDefinition.formatActivator(act1),
        equals('Ctrl + Z'),
      );

      const act2 = SingleActivator(
        LogicalKeyboardKey.keyV,
        control: true,
        alt: true,
      );
      expect(
        ShortcutCommandDefinition.formatActivator(act2),
        equals('Ctrl + Alt + V'),
      );

      const act3 = SingleActivator(
        LogicalKeyboardKey.keyS,
        control: true,
        shift: true,
      );
      expect(
        ShortcutCommandDefinition.formatActivator(act3),
        equals('Ctrl + Shift + S'),
      );
    });

    test('checkConflict identifies duplicate assignments', () {
      // 'paste' is Ctrl + V
      const duplicateActivator = SingleActivator(
        LogicalKeyboardKey.keyV,
        control: true,
      );

      // Checking for 'bold' trying to assign Ctrl + V
      final conflict = manager.checkConflict('bold', duplicateActivator);
      expect(conflict, isNotNull);
      expect(conflict!.conflictingCommandId, equals('paste'));
      expect(conflict.conflictingCommandName, equals('Paste'));

      // Unique activator (e.g. Ctrl + Shift + K) has no conflict
      const uniqueActivator = SingleActivator(
        LogicalKeyboardKey.keyK,
        control: true,
        shift: true,
      );
      final noConflict = manager.checkConflict('bold', uniqueActivator);
      expect(noConflict, isNull);
    });

    test('updateShortcut assigns custom keybinding and resets properly', () {
      const newCopy = SingleActivator(
        LogicalKeyboardKey.keyW,
        control: true,
        alt: true,
      );

      final conflict = manager.updateShortcut('copy', newCopy);
      expect(conflict, isNull);

      final cmd = manager.commands.firstWhere((c) => c.id == 'copy');
      expect(cmd.isCustomized, isTrue);
      expect(cmd.activeDisplay, equals('Ctrl + Alt + W'));

      // Check map contains new shortcut
      final map = manager.buildShortcutsMap();
      expect(map.containsKey(newCopy), isTrue);

      // Reset command to default
      manager.resetToDefault('copy');
      expect(cmd.isCustomized, isFalse);
      expect(cmd.activeDisplay, equals('Ctrl + C'));
    });

    test('resetAllToDefaults clears all custom keybindings', () {
      manager.updateShortcut(
        'bold',
        const SingleActivator(LogicalKeyboardKey.keyJ, control: true),
      );
      manager.updateShortcut(
        'italic',
        const SingleActivator(LogicalKeyboardKey.keyM, control: true),
      );

      expect(manager.commands.where((c) => c.isCustomized).length, equals(2));

      manager.resetAllToDefaults();
      expect(manager.commands.where((c) => c.isCustomized).length, equals(0));
    });
  });
}
