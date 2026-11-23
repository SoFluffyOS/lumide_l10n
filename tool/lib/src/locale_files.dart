import 'dart:convert';
import 'dart:io';

import 'package:lumide_l10n_tool/src/workspace.dart';
import 'package:path/path.dart' as p;

/// Keeps each language's files in step with the English: the same files
/// and keys, in the English order, with an empty string for each key not
/// translated yet, so translators see what's left at a glance.
final class LocaleFiles {
  LocaleFiles(this.workspace);

  final L10nWorkspace workspace;

  /// Starts [tag]: its `locale.yaml` and a file of empty translations for
  /// every English file.
  void create(String tag, {required String name, required String englishName}) {
    if (!L10nWorkspace.isValidTag(tag)) {
      throw FormatException("'$tag' isn't a tag like vi, zh-Hans or pt-BR");
    }

    if (L10nWorkspace.isRightToLeft(tag)) {
      throw const FormatException(
        'Lumide does not lay out right-to-left languages yet',
      );
    }

    final folder = Directory(workspace.localeFolder(tag));
    if (folder.existsSync()) {
      throw FormatException('locales/$tag already exists');
    }

    folder.createSync(recursive: true);
    File(p.join(folder.path, 'locale.yaml')).writeAsStringSync(
      'name: ${_yamlString(name)}\n'
      'englishName: ${_yamlString(englishName)}\n',
    );
    sync(only: tag);
  }

  /// Brings every language, or [only], in step with the English: adds new
  /// keys as empty strings, drops keys and files the English no longer has,
  /// and keeps every translation. A translation's own `@key` notes stay
  /// after their key while it exists, and `@@` notes stay at the top.
  /// Returns the files that changed.
  List<String> sync({String? only}) {
    final english = workspace.english();
    final changed = <String>[];

    for (final tag in workspace.locales()) {
      if (only != null && tag != only) {
        continue;
      }

      final folder = workspace.localeFolder(tag);
      final current = workspace.translations(tag);

      for (final MapEntry(key: name, value: source) in english.entries) {
        final existing = current[name] ?? const {};
        final synced = <String, Object?>{
          for (final MapEntry(:key, :value) in existing.entries)
            if (key.startsWith('@@')) key: value,
          for (final key in source.keys) ...{
            key: switch (existing[key]) {
              final String translation => translation,
              _ => '',
            },
            if (existing['@$key'] case final Object note) '@$key': note,
          },
        };

        final file = File(p.join(folder, name));
        final isUnchanged = _sameEntries(existing, synced);
        if (file.existsSync() && isUnchanged) {
          continue;
        }

        L10nWorkspace.writeJson(file, synced);
        changed.add(p.join('locales', tag, name));
      }

      for (final name in current.keys) {
        if (english.containsKey(name)) {
          continue;
        }

        File(p.join(folder, name)).deleteSync();
        changed.add(p.join('locales', tag, name));
      }
    }

    return changed;
  }

  static bool _sameEntries(Map<String, Object?> a, Map<String, Object?> b) {
    if (a.length != b.length) {
      return false;
    }

    final aKeys = a.keys.toList();
    final bKeys = b.keys.toList();
    for (var index = 0; index < aKeys.length; index++) {
      final key = aKeys[index];
      final isSameValue = jsonEncode(a[key]) == jsonEncode(b[key]);
      if (key != bKeys[index] || !isSameValue) {
        return false;
      }
    }

    return true;
  }

  static String _yamlString(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
}
