import 'dart:io';

import 'package:lumide_l10n_tool/src/workspace.dart';
import 'package:path/path.dart' as p;

/// Builds a language's plugin package from `template/`: fills in its
/// placeholders and copies in its translations, without the untranslated
/// keys.
final class PackBuilder {
  PackBuilder(this.workspace);

  final L10nWorkspace workspace;

  static final _semver = RegExp(r'^\d+\.\d+\.\d+$');

  /// Writes [tag]'s package at [version] into [out], replacing what is
  /// there, with [notes] as this version's changelog lines. Returns the
  /// number of translations it holds.
  int build(
    String tag, {
    required String version,
    required String out,
    List<String> notes = const [],
  }) {
    if (!_semver.hasMatch(version)) {
      throw FormatException("'$version' isn't a version like 1.2.3");
    }

    final info = workspace.info(tag);
    final folder = Directory(out);
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }

    folder.createSync(recursive: true);

    final values = {
      'LOCALE': info.tag,
      'NAME': info.name,
      'ENGLISH_NAME': info.englishName,
      'PACKAGE': info.packageName,
      'VERSION': version,
      'NOTES': switch (notes.isEmpty) {
        true => '- Translations updated.',
        false => notes.map((note) => '- $note').join('\n'),
      },
    };
    _copyTemplate(
      Directory(p.join(workspace.root, 'template')),
      folder,
      values,
    );

    var count = 0;
    for (final MapEntry(key: name, value: json)
        in workspace.translations(tag).entries) {
      final translations = <String, Object?>{
        for (final MapEntry(:key, :value) in json.entries)
          if (!key.startsWith('@') && value is String && value.isNotEmpty)
            key: value,
      };
      if (translations.isEmpty) {
        continue;
      }

      count += translations.length;
      L10nWorkspace.writeJson(File(p.join(out, 'l10n', name)), translations);
    }

    return count;
  }

  void _copyTemplate(
    Directory template,
    Directory out,
    Map<String, String> values,
  ) {
    for (final entity in template.listSync(recursive: true)) {
      if (entity is! File) {
        continue;
      }

      final relative = p.relative(entity.path, from: template.path);
      final target = _fill(
        relative.replaceAll('.tmpl', ''),
        values,
      ).replaceAll('__PACKAGE__', values['PACKAGE'] ?? '');
      final content = switch (entity.path.endsWith('.tmpl')) {
        true => _fill(entity.readAsStringSync(), values),
        false => null,
      };

      final file = File(p.join(out.path, target))..createSync(recursive: true);
      if (content == null) {
        entity.copySync(file.path);
        continue;
      }

      file.writeAsStringSync(content);
    }
  }

  static String _fill(String text, Map<String, String> values) =>
      text.replaceAllMapped(
        RegExp(r'\{\{([A-Z_]+)\}\}'),
        (match) => values[match[1]] ?? match[0] ?? '',
      );
}
