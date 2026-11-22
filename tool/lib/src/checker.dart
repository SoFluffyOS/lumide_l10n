import 'dart:io';

import 'package:lumide_l10n_tool/src/icu_message.dart';
import 'package:lumide_l10n_tool/src/workspace.dart';
import 'package:path/path.dart' as p;

/// One thing wrong with a translation, with where it is.
final class Problem {
  const Problem(this.file, this.message);

  final String file;
  final String message;

  @override
  String toString() => '$file: $message';
}

/// How much of a language is translated.
final class Coverage {
  const Coverage({
    required this.tag,
    required this.translated,
    required this.total,
  });

  final String tag;
  final int translated;
  final int total;

  int get percent => switch (total) {
    0 => 0,
    _ => translated * 100 ~/ total,
  };
}

/// Checks every language against the English, the way Lumide reads it: a
/// translation it would leave out is a problem here, so it never ships.
final class Checker {
  Checker(this.workspace);

  final L10nWorkspace workspace;

  /// Every problem in every language, or in [only].
  List<Problem> check({String? only}) {
    final english = workspace.english();
    final englishMessages = {for (final file in english.values) ...file};
    final parsedEnglish = <String, IcuMessage?>{};

    final problems = <Problem>[];
    for (final tag in workspace.locales()) {
      if (only != null && tag != only) {
        continue;
      }

      problems.addAll(
        _checkLocale(tag, english, englishMessages, parsedEnglish),
      );
    }

    return problems;
  }

  /// How much of each language is translated.
  List<Coverage> coverage() {
    final english = workspace.english();
    final total = english.values.fold(0, (sum, file) => sum + file.length);

    return [
      for (final tag in workspace.locales())
        Coverage(
          tag: tag,
          translated: _translatedCount(tag, english),
          total: total,
        ),
    ];
  }

  List<Problem> _checkLocale(
    String tag,
    Map<String, Map<String, String>> english,
    Map<String, String> englishMessages,
    Map<String, IcuMessage?> parsedEnglish,
  ) {
    final folder = 'locales/$tag';
    final problems = <Problem>[];

    if (!L10nWorkspace.isValidTag(tag)) {
      problems.add(
        Problem(folder, "'$tag' isn't a tag like vi, zh-Hans or pt-BR"),
      );
    }

    if (L10nWorkspace.isRightToLeft(tag)) {
      problems.add(
        Problem(folder, 'Lumide does not lay out right-to-left languages yet'),
      );
    }

    try {
      workspace.info(tag);
    } on FormatException catch (error) {
      problems.add(Problem(folder, error.message));
    }

    final Map<String, Map<String, Object?>> files;
    try {
      files = workspace.translations(tag);
    } on FormatException catch (error) {
      return [...problems, Problem(folder, error.message)];
    }

    for (final MapEntry(key: name, value: json) in files.entries) {
      final file = p.join(folder, name);
      final source = english[name];
      if (source == null) {
        problems.add(Problem(file, 'en/$name does not exist'));
        continue;
      }

      for (final MapEntry(:key, :value) in json.entries) {
        if (key.startsWith('@')) {
          continue;
        }

        final problem = _checkEntry(
          key,
          value,
          source,
          englishMessages,
          parsedEnglish,
        );
        if (problem != null) {
          problems.add(Problem(file, problem));
        }
      }
    }

    return problems;
  }

  String? _checkEntry(
    String key,
    Object? value,
    Map<String, String> source,
    Map<String, String> englishMessages,
    Map<String, IcuMessage?> parsedEnglish,
  ) {
    final english = source[key];
    if (english == null) {
      final elsewhere = englishMessages.containsKey(key);
      return switch (elsewhere) {
        true => "'$key' belongs in another file",
        false => "'$key' is not in the English",
      };
    }

    if (value is! String) {
      return "'$key' isn't a string";
    }

    final isUntranslated = value.isEmpty;
    final isPlain = IcuMessage.isPlain(english) && IcuMessage.isPlain(value);
    if (isUntranslated || isPlain) {
      return null;
    }

    final IcuMessage translation;
    try {
      translation = IcuMessage.parse(value);
    } on FormatException catch (error) {
      return "'$key': ${error.message}";
    }

    final englishMessage = parsedEnglish.putIfAbsent(key, () {
      try {
        return IcuMessage.parse(english);
      } on FormatException {
        return null;
      }
    });
    if (englishMessage == null) {
      return null;
    }

    if (!translation.hasSameArguments(englishMessage)) {
      return "'$key' uses ${_describe(translation)} where English uses "
          "${_describe(englishMessage)}. Keep every {argument}, and write ''{name}'' "
          'for quotes around one';
    }

    return null;
  }

  int _translatedCount(String tag, Map<String, Map<String, String>> english) {
    final Map<String, Map<String, Object?>> files;
    try {
      files = workspace.translations(tag);
    } on FormatException {
      return 0;
    }

    var count = 0;
    for (final MapEntry(key: name, value: json) in files.entries) {
      final source = english[name] ?? const {};
      for (final MapEntry(:key, :value) in json.entries) {
        final isTranslated =
            source.containsKey(key) && value is String && value.isNotEmpty;
        if (isTranslated) {
          count++;
        }
      }
    }

    return count;
  }

  static String _describe(IcuMessage message) => switch (message.arguments) {
    final arguments when arguments.isEmpty => 'no arguments',
    final arguments =>
      arguments.entries
          .map((entry) => '{${entry.key}${_kind(entry.value)}}')
          .join(' '),
  };

  static String _kind(IcuArgumentKind kind) => switch (kind) {
    IcuArgumentKind.simple => '',
    IcuArgumentKind.plural => ', plural',
    IcuArgumentKind.select => ', select',
  };

  /// [coverage] as a Markdown table, for a pull request comment.
  static String coverageTable(List<Coverage> coverage) {
    final buffer = StringBuffer()
      ..writeln('| Language | Translated | |')
      ..writeln('|---|---:|---:|');
    for (final language in coverage) {
      buffer.writeln(
        '| `${language.tag}` | ${language.translated} / ${language.total} '
        '| ${language.percent}% |',
      );
    }

    return buffer.toString();
  }

  /// Prints [problems] to standard error.
  static void report(List<Problem> problems) {
    for (final problem in problems) {
      stderr.writeln(problem);
    }
  }
}
