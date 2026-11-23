// Copied from Lumide's packages/l10n by scripts/export_l10n.sh.
// Do not edit here: change it in Lumide and export again.

/// How an ICU message uses one of its arguments.
enum IcuArgumentKind {
  /// `{name}`: the value is shown as it is.
  simple,

  /// `{count, plural, one {…} other {…}}`: the value picks a plural form.
  plural,

  /// `{kind, select, file {…} other {…}}`: the value picks a branch.
  select,
}

/// An ICU message as `intl`'s `MessageFormat` reads it: the subset with
/// simple, `plural` and `select` arguments, and apostrophe quoting.
///
/// Parsing checks the syntax and lists the arguments, so a translation can
/// be compared with its English before it is shown.
final class IcuMessage {
  const IcuMessage._(this.pattern, this.arguments);

  /// Parses [pattern], throwing a [FormatException] when `MessageFormat`
  /// would misread it: unbalanced braces, an argument name that isn't an
  /// identifier, spaces inside a `{name}`, an unknown argument type, a
  /// `plural` or `select` without an `other` branch, or an unquoted `#`
  /// outside a plural in a message with arguments.
  factory IcuMessage.parse(String pattern) {
    final scanner = _IcuScanner(pattern)..parseMessage(depth: 0);
    if (scanner.bareHashAt case final at? when scanner.arguments.isNotEmpty) {
      throw FormatException("A # outside a plural; write '#'", pattern, at);
    }

    return IcuMessage._(pattern, Map.unmodifiable(scanner.arguments));
  }

  /// Whether [pattern] is plain text, shown as it is: no braces, so no
  /// arguments and nothing for `MessageFormat` to read.
  static bool isPlain(String pattern) =>
      !pattern.contains('{') && !pattern.contains('}');

  /// [pattern] with [map] applied to its text only, leaving arguments,
  /// branch names, `#` and quoting as they are.
  static String mapText(String pattern, String Function(String text) map) {
    final scanner = _IcuScanner(pattern, mapText: map)..parseMessage(depth: 0);
    return scanner.output.toString();
  }

  /// The message as written.
  final String pattern;

  /// Each argument by name, with how it is used. An argument that is both
  /// shown and picks a plural form (`{count}` inside its own plural) counts
  /// as [IcuArgumentKind.plural].
  final Map<String, IcuArgumentKind> arguments;

  /// Whether [other] uses the same arguments in the same ways, so it can be
  /// formatted with this message's values.
  bool hasSameArguments(IcuMessage other) {
    if (other.arguments.length != arguments.length) {
      return false;
    }

    return arguments.entries.every(
      (entry) => other.arguments[entry.key] == entry.value,
    );
  }

  /// Whether this translation can be formatted with [source]'s values: the
  /// same argument names, each used the same way, except that a plural in
  /// [source] may be shown as it is here, for a language without plurals.
  /// The other way round can't be: a value [source] shows is given as text,
  /// which a plural can't count.
  bool fitsArgumentsOf(IcuMessage source) {
    if (source.arguments.length != arguments.length) {
      return false;
    }

    return arguments.entries.every((entry) {
      final sourceKind = source.arguments[entry.key];
      final isSimplifiedPlural =
          sourceKind == IcuArgumentKind.plural &&
          entry.value == IcuArgumentKind.simple;
      return sourceKind == entry.value || isSimplifiedPlural;
    });
  }
}

final class _IcuScanner {
  _IcuScanner(this.pattern, {String Function(String text)? mapText})
    : _mapText = mapText;

  static final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  static final _offset = RegExp(r'^offset:\d+$');
  static final _explicitValue = RegExp(r'^=\d+$');
  static final _selectBranch = RegExp(r'^[A-Za-z0-9_]+$');
  static const _pluralKeywords = {'zero', 'one', 'two', 'few', 'many', 'other'};
  static const _quotable = {'{', '}', '#'};

  final String pattern;
  final String Function(String text)? _mapText;
  final arguments = <String, IcuArgumentKind>{};
  final output = StringBuffer();
  final _text = StringBuffer();
  int _position = 0;
  int _pluralDepth = 0;

  /// Where the first unquoted `#` outside a plural branch is, which
  /// `MessageFormat` refuses to format.
  int? bareHashAt;

  bool get _atEnd => _position >= pattern.length;

  String get _current => pattern[_position];

  void parseMessage({required int depth}) {
    while (!_atEnd) {
      final char = _current;

      if (char == "'") {
        _readQuote();
        continue;
      }

      if (char == '{') {
        _flushText();
        _readArgument();
        continue;
      }

      if (char == '}') {
        if (depth == 0) {
          throw _error('A } without its {');
        }

        _flushText();
        return;
      }

      if (char == '#' && _pluralDepth == 0) {
        bareHashAt ??= _position;
      }

      _text.write(char);
      _position++;
    }

    if (depth > 0) {
      throw _error('A { without its }');
    }

    _flushText();
  }

  void _readQuote() {
    final next = switch (_position + 1 < pattern.length) {
      true => pattern[_position + 1],
      false => null,
    };

    if (next == "'") {
      _flushText();
      output.write("''");
      _position += 2;
      return;
    }

    if (!_quotable.contains(next)) {
      _text.write("'");
      _position++;
      return;
    }

    final closing = pattern.indexOf("'", _position + 1);
    if (closing == -1) {
      _text.write("'");
      _position++;
      return;
    }

    _flushText();
    output.write(pattern.substring(_position, closing + 1));
    _position = closing + 1;
  }

  void _readArgument() {
    final start = _position;
    _position++;

    final written = _readUntil(const {',', '}'});
    final name = written.trim();
    if (!_identifier.hasMatch(name)) {
      throw _error("'$name' isn't an argument name", at: start);
    }

    if (_current == '}') {
      if (written != name) {
        throw _error("Spaces inside '{$name}'", at: start);
      }

      _position++;
      output.write('{$name}');
      arguments.putIfAbsent(name, () => IcuArgumentKind.simple);
      return;
    }

    _position++;
    final type = _readUntil(const {',', '}'}).trim();
    final kind = switch (type) {
      'plural' => IcuArgumentKind.plural,
      'select' => IcuArgumentKind.select,
      _ => throw _error("'$type' isn't plural or select", at: start),
    };

    if (_current != ',') {
      throw _error('$type without branches', at: start);
    }

    _position++;
    arguments[name] = kind;
    output.write('{$name, $type,');
    _readBranches(kind, start: start);
  }

  void _readBranches(IcuArgumentKind kind, {required int start}) {
    final selectors = <String>{};

    while (true) {
      _skipSpace();
      if (_atEnd) {
        throw _error('A { without its }', at: start);
      }

      if (_current == '}') {
        _position++;
        output.write('}');
        break;
      }

      final selector = _readSelector();
      final isOffset =
          kind == IcuArgumentKind.plural && _offset.hasMatch(selector);
      if (isOffset) {
        output.write(' $selector');
        continue;
      }

      _checkSelector(selector, kind, start: start);
      if (!selectors.add(selector)) {
        throw _error("Two '$selector' branches", at: start);
      }

      _skipSpace();
      if (_atEnd || _current != '{') {
        throw _error("'$selector' without its {…}", at: start);
      }

      _position++;
      output.write(' $selector {');
      final isPluralBranch = kind == IcuArgumentKind.plural;
      if (isPluralBranch) {
        _pluralDepth++;
      }

      parseMessage(depth: 1);
      if (isPluralBranch) {
        _pluralDepth--;
      }

      if (_atEnd) {
        throw _error('A { without its }', at: start);
      }

      _position++;
      output.write('}');
    }

    if (!selectors.contains('other')) {
      throw _error("No 'other' branch", at: start);
    }
  }

  void _checkSelector(
    String selector,
    IcuArgumentKind kind, {
    required int start,
  }) {
    if (selector.isEmpty) {
      throw _error('A branch without a name', at: start);
    }

    final isPluralSelector =
        _pluralKeywords.contains(selector) || _explicitValue.hasMatch(selector);
    if (kind == IcuArgumentKind.plural && !isPluralSelector) {
      throw _error("'$selector' isn't a plural form", at: start);
    }

    if (kind == IcuArgumentKind.select && !_selectBranch.hasMatch(selector)) {
      throw _error("'$selector' isn't a branch name", at: start);
    }
  }

  String _readSelector() {
    final selector = StringBuffer();
    while (!_atEnd &&
        !_isSpace(_current) &&
        _current != '{' &&
        _current != '}') {
      selector.write(_current);
      _position++;
    }

    return selector.toString();
  }

  String _readUntil(Set<String> stops) {
    final start = _position;
    while (!_atEnd && !stops.contains(_current)) {
      if (_current == '{') {
        throw _error('A { inside an argument', at: _position);
      }

      _position++;
    }

    if (_atEnd) {
      throw _error('A { without its }', at: start - 1);
    }

    return pattern.substring(start, _position);
  }

  void _skipSpace() {
    while (!_atEnd && _isSpace(_current)) {
      _position++;
    }
  }

  bool _isSpace(String char) => char.trim().isEmpty;

  void _flushText() {
    if (_text.isEmpty) {
      return;
    }

    final text = _text.toString();
    _text.clear();
    output.write(switch (_mapText) {
      final map? => map(text),
      null => text,
    });
  }

  FormatException _error(String message, {int? at}) =>
      FormatException(message, pattern, at ?? _position);
}
