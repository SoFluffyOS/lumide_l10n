import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:lumide_l10n_tool/src/checker.dart';
import 'package:lumide_l10n_tool/src/workspace.dart';
import 'package:path/path.dart' as p;

/// Builds what Lumide downloads: `index.json`, listing every language with
/// its file's SHA-256, and one `<locale>.json` per language holding all its
/// translations.
///
/// ```json
/// {
///   "format": 1,
///   "languages": [
///     {"locale": "vi", "name": "Tiếng Việt", "englishName": "Vietnamese",
///      "file": "vi.json", "sha256": "…", "bytes": 312004,
///      "translated": 6138, "total": 6138}
///   ]
/// }
/// ```
final class Bundler {
  Bundler(this.workspace);

  /// The index's format. Lumide skips an index of a format it doesn't know.
  static const format = 1;

  final L10nWorkspace workspace;

  /// Writes the index and every language with a translation into [out],
  /// replacing what is there. Returns the languages written.
  List<String> bundle(String out) {
    final folder = Directory(out);
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }

    folder.createSync(recursive: true);

    final coverage = {
      for (final language in Checker(workspace).coverage())
        language.tag: language,
    };
    final languages = <Map<String, Object>>[];
    for (final tag in workspace.locales()) {
      final translations = _translations(tag);
      if (translations.isEmpty) {
        continue;
      }

      final info = workspace.info(tag);
      final bytes = utf8.encode(jsonEncode(translations));
      final file = '$tag.json';
      File(p.join(out, file)).writeAsBytesSync(bytes);

      languages.add({
        'locale': tag,
        'name': info.name,
        'englishName': info.englishName,
        'file': file,
        'sha256': sha256.convert(bytes).toString(),
        'bytes': bytes.length,
        'translated': coverage[tag]?.translated ?? translations.length,
        'total': coverage[tag]?.total ?? translations.length,
      });
    }

    L10nWorkspace.writeJson(File(p.join(out, 'index.json')), {
      'format': format,
      'languages': languages,
    });

    return [for (final language in languages) '${language['locale']}'];
  }

  Map<String, String> _translations(String tag) {
    final english = workspace.english();
    final translations = <String, String>{};

    for (final MapEntry(key: name, value: json)
        in workspace.translations(tag).entries) {
      final source = english[name] ?? const {};
      for (final MapEntry(:key, :value) in json.entries) {
        final isTranslated =
            source.containsKey(key) && value is String && value.isNotEmpty;
        if (isTranslated) {
          translations[key] = value;
        }
      }
    }

    final keys = translations.keys.toList()..sort();
    return {for (final key in keys) key: translations[key] ?? ''};
  }
}
