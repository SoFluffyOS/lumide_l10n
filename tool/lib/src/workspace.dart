import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// A language in `locales/<tag>/`: its names from `locale.yaml`.
final class LocaleInfo {
  const LocaleInfo({
    required this.tag,
    required this.name,
    required this.englishName,
  });

  /// The BCP 47 tag, the folder's name, such as `zh-Hans`.
  final String tag;

  /// The language's name in itself, such as `简体中文`.
  final String name;

  /// The language's name in English, such as `Chinese (Simplified)`.
  final String englishName;

  /// The pub package the language ships as: `lumide_l10n_zh_hans`.
  String get packageName =>
      'lumide_l10n_${tag.toLowerCase().replaceAll('-', '_')}';

  /// The prefix of the tags that publish this language: `zh_hans-v`.
  String get tagPrefix => '${tag.toLowerCase().replaceAll('-', '_')}-v';
}

/// The repository: English in `en/`, each language in `locales/<tag>/`.
final class L10nWorkspace {
  L10nWorkspace(this.root);

  /// Scripts written right to left, which Lumide doesn't lay out yet.
  static const rightToLeft = {
    'ar', 'arc', 'ckb', 'dv', 'fa', 'ha', 'he', 'iw', 'khw', 'ks', 'ku', //
    'ps', 'sd', 'ug', 'ur', 'yi',
  };

  static final _tag = RegExp(
    r'^[a-z]{2,3}(-[A-Z][a-z]{3})?(-([A-Z]{2}|\d{3}))?$',
  );

  final String root;

  String get englishFolder => p.join(root, 'en');

  String localeFolder(String tag) => p.join(root, 'locales', tag);

  /// Whether [tag] is a BCP 47 tag this repository accepts: language, then
  /// an optional script and region, as in `vi`, `zh-Hans`, `pt-BR`.
  static bool isValidTag(String tag) => _tag.hasMatch(tag);

  /// Whether [tag]'s language is written right to left.
  static bool isRightToLeft(String tag) =>
      rightToLeft.contains(tag.split('-').first);

  /// Every English file, by file name: `git.json` to its keys and messages,
  /// without the `@key` descriptions.
  Map<String, Map<String, String>> english() => {
    for (final file in _jsonFiles(englishFolder))
      p.basename(file.path): _messages(readJson(file)),
  };

  /// Every language folder's tag, sorted.
  List<String> locales() {
    final folder = Directory(p.join(root, 'locales'));
    if (!folder.existsSync()) {
      return const [];
    }

    return folder
        .listSync()
        .whereType<Directory>()
        .map((directory) => p.basename(directory.path))
        .where((name) => !name.startsWith('.'))
        .toList()
      ..sort();
  }

  /// [tag]'s names, from its `locale.yaml`.
  LocaleInfo info(String tag) {
    final file = File(p.join(localeFolder(tag), 'locale.yaml'));
    if (!file.existsSync()) {
      throw FormatException('locales/$tag has no locale.yaml');
    }

    final yaml = loadYaml(file.readAsStringSync());
    final name = switch (yaml) {
      {'name': final String name} when name.trim().isNotEmpty => name.trim(),
      _ => throw FormatException('locales/$tag/locale.yaml has no name'),
    };
    final englishName = switch (yaml) {
      {'englishName': final String english} when english.trim().isNotEmpty =>
        english.trim(),
      _ => throw FormatException('locales/$tag/locale.yaml has no englishName'),
    };

    return LocaleInfo(tag: tag, name: name, englishName: englishName);
  }

  /// [tag]'s files, by file name, keys to translations. Empty strings are
  /// keys nobody translated yet.
  Map<String, Map<String, Object?>> translations(String tag) => {
    for (final file in _jsonFiles(localeFolder(tag)))
      p.basename(file.path): readJson(file),
  };

  /// [file] as a JSON object, or a [FormatException] saying why not.
  static Map<String, Object?> readJson(File file) {
    final Object? json;
    try {
      json = jsonDecode(file.readAsStringSync());
    } on FormatException catch (error) {
      throw FormatException('${file.path}: not JSON: ${error.message}');
    }

    if (json is! Map<String, Object?>) {
      throw FormatException('${file.path}: not a JSON object');
    }

    return json;
  }

  /// Writes [json] to [file] as translators read it: two-space indents,
  /// keys in the order given, a newline at the end.
  static void writeJson(File file, Map<String, Object?> json) {
    const encoder = JsonEncoder.withIndent('  ');
    file
      ..createSync(recursive: true)
      ..writeAsStringSync('${encoder.convert(json)}\n');
  }

  static Map<String, String> _messages(Map<String, Object?> json) => {
    for (final MapEntry(:key, :value) in json.entries)
      if (!key.startsWith('@') && value is String) key: value,
  };

  static List<File> _jsonFiles(String folder) {
    final directory = Directory(folder);
    if (!directory.existsSync()) {
      return const [];
    }

    return directory
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }
}
