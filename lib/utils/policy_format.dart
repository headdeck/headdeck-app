import 'dart:convert';

// Tokenize without changing strings, comments, or trailing commas.
String formatPolicy(String source) {
  final pattern = RegExp(
    r'"(?:\\[\s\S]|[^"\\])*"|//[^\r\n]*|/\*[\s\S]*?\*/|[{}\[\],:]|true|false|null|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|[ \t\r\n]+',
  );
  final tokens = <String>[];
  var offset = 0;
  while (offset < source.length) {
    final match = pattern.matchAsPrefix(source, offset);
    if (match == null) {
      throw const FormatException('Fix HuJSON syntax before formatting.');
    }
    final token = match.group(0)!;
    if (token.trim().isNotEmpty) {
      tokens.add(token);
    }
    offset = match.end;
  }
  // Validate a temporary JSON projection only; never serialize it back.
  final plain = tokens
      .where((t) => !t.startsWith('//') && !t.startsWith('/*'))
      .toList();
  final json = StringBuffer();
  for (var i = 0; i < plain.length; i++) {
    if (plain[i] == ',' &&
        i + 1 < plain.length &&
        (plain[i + 1] == '}' || plain[i + 1] == ']')) {
      continue;
    }
    json.write('${plain[i]} ');
  }
  if (jsonDecode(json.toString()) is! Map) {
    throw const FormatException('Policy must be an object.');
  }
  final out = StringBuffer();
  var depth = 0;
  var lineStart = true;
  void write(String value) {
    if (lineStart) {
      out.write('  ' * depth);
      lineStart = false;
    }
    out.write(value);
  }

  void newline() {
    if (!lineStart) {
      out.write('\n');
      lineStart = true;
    }
  }

  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    final previous = i == 0 ? '' : tokens[i - 1];
    final next = i + 1 < tokens.length ? tokens[i + 1] : '';
    if (t == '{' || t == '[') {
      write(t);
      depth++;
      if (next != '}' && next != ']') {
        newline();
      }
    } else if (t == '}' || t == ']') {
      depth--;
      if (previous != '{' && previous != '[') {
        newline();
      }
      write(t);
    } else if (t == ',') {
      write(t);
      newline();
    } else if (t == ':') {
      write(': ');
    } else if (t.startsWith('//') || t.startsWith('/*')) {
      newline();
      write(t);
      newline();
    } else {
      write(t);
    }
  }
  newline();
  return out.toString();
}
