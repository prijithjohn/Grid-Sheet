import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/features/data_tools/services/text_to_columns_service.dart';

void main() {
  const service = TextToColumnsService();

  test('splits delimited fields while respecting quoted delimiters', () {
    expect(service.split('"Doe, Jane",42,', ','), ['Doe, Jane', '42', '']);
  });

  test('unescapes doubled quotes and supports multi-character delimiters', () {
    expect(service.split('"He said ""Hi"""||done', '||'), [
      'He said "Hi"',
      'done',
    ]);
  });

  test('rejects an unclosed quoted field', () {
    expect(
      () => service.split('"not closed,field', ','),
      throwsA(isA<FormatException>()),
    );
  });
}
