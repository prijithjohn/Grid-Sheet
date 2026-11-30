import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_controller.dart';

void main() {
  late FormulaAutocompleteController controller;

  setUp(() {
    controller = FormulaAutocompleteController();
  });

  tearDown(() {
    controller.dispose();
  });

  group('FormulaAutocompleteController', () {
    test('initial state is closed with empty suggestions', () {
      expect(controller.isOpen, isFalse);
      expect(controller.suggestions, isEmpty);
      expect(controller.selectedIndex, 0);
      expect(controller.selectedSuggestion, isNull);
    });

    test('update opens when suggestions found and notifies listeners', () {
      int notifyCount = 0;
      controller.addListener(() => notifyCount++);

      controller.update('=su', 3);

      expect(controller.isOpen, isTrue);
      expect(controller.suggestions, isNotEmpty);
      expect(controller.selectedIndex, 0);
      expect(controller.selectedSuggestion, isNotNull);
      expect(notifyCount, 1);
    });

    test('update closes when no suggestions match', () {
      controller.update('=nonexistentfunctionxyz', 23);
      expect(controller.isOpen, isFalse);
      expect(controller.suggestions, isEmpty);
      expect(controller.selectedSuggestion, isNull);
    });

    test('moveDown and moveUp wrap around', () {
      controller.update('=s', 2);
      expect(controller.suggestions.length, greaterThan(1));
      final count = controller.suggestions.length;

      expect(controller.selectedIndex, 0);

      controller.moveDown();
      expect(controller.selectedIndex, 1);

      controller.moveUp();
      expect(controller.selectedIndex, 0);

      controller.moveUp();
      expect(controller.selectedIndex, count - 1);

      controller.moveDown();
      expect(controller.selectedIndex, 0);
    });

    test('close resets state and notifies', () {
      controller.update('=su', 3);
      expect(controller.isOpen, isTrue);

      bool notified = false;
      controller.addListener(() => notified = true);

      controller.close();
      expect(controller.isOpen, isFalse);
      expect(controller.suggestions, isEmpty);
      expect(controller.selectedIndex, 0);
      expect(notified, isTrue);
    });

    test('acceptSelected returns inserted text and closes dropdown', () {
      controller.update('=su', 3);
      expect(controller.isOpen, isTrue);

      final result = controller.acceptSelected('=su', 3);
      expect(result, isNotNull);
      expect(result!.newText.startsWith('='), isTrue);
      expect(result.newText.contains('('), isTrue);
      expect(controller.isOpen, isFalse);
      expect(controller.suggestions, isEmpty);
    });

    test('acceptSelected returns null when no suggestions', () {
      final result = controller.acceptSelected('foo', 3);
      expect(result, isNull);
    });

    test('argument assistance remains active for =sum(e2:e5) and when typing arguments', () {
      // 1. Actively typing =SUM(
      controller.update('=SUM(', 5);
      expect(controller.isOpen, isTrue);
      expect(controller.hasArgumentContext, isTrue);
      expect(controller.argumentContext?.functionName, 'SUM');
      expect(controller.argumentContext?.activeArgumentIndex, 0);

      // 2. Typing argument that also matches a function prefix (e.g. 'e' in e2:e5)
      controller.update('=SUM(e', 6);
      expect(controller.isOpen, isTrue);
      expect(controller.hasArgumentContext, isTrue);
      expect(controller.argumentContext?.functionName, 'SUM');
      expect(controller.hasSuggestions, isTrue);

      // 3. Completed formula =sum(e2:e5) at end of formula
      controller.update('=sum(e2:e5)', 11);
      expect(controller.isOpen, isTrue);
      expect(controller.hasArgumentContext, isTrue);
      expect(controller.argumentContext?.functionName, 'SUM');
      expect(controller.argumentContext?.activeArgumentIndex, 0);
    });
  });
}
