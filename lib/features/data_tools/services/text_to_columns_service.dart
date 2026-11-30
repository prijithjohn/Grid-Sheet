class TextToColumnsService {
  const TextToColumnsService();

  List<String> split(String input, String delimiter) {
    if (delimiter.isEmpty) {
      throw ArgumentError.value(delimiter, 'delimiter', 'Cannot be empty.');
    }

    final fields = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var index = 0; index < input.length; index++) {
      final character = input[index];
      if (character == '"') {
        if (quoted && index + 1 < input.length && input[index + 1] == '"') {
          field.write('"');
          index++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted && input.startsWith(delimiter, index)) {
        fields.add(field.toString());
        field.clear();
        index += delimiter.length - 1;
      } else {
        field.write(character);
      }
    }
    if (quoted) {
      throw const FormatException('Unclosed quoted field.');
    }
    fields.add(field.toString());
    return fields;
  }
}
