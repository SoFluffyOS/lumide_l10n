import 'dart:io';

import 'package:lumide_l10n_tool/lumide_l10n_tool.dart';
import 'package:path/path.dart' as p;

const _usage = '''
Lumide's translations.

Usage: dart run tool/bin/l10n.dart <command>

  check [tag]                       Check every language, or one.
  coverage [--markdown]             How much of each language is translated.
  new <tag> <name> <englishName>    Start a language: new vi "Tiếng Việt" Vietnamese
  sync                              Bring every language in step with en/.
  bundle <out>                      Write index.json and each language's file,
                                    as Lumide downloads them, into <out>.
''';

void main(List<String> arguments) {
  final workspace = L10nWorkspace(_root());

  try {
    switch (arguments) {
      case ['check']:
        _check(workspace, null);
      case ['check', final tag]:
        _check(workspace, tag);
      case ['coverage']:
        for (final language in Checker(workspace).coverage()) {
          stdout.writeln(
            '${language.tag.padRight(10)} ${language.translated} / '
            '${language.total} (${language.percent}%)',
          );
        }
      case ['coverage', '--markdown']:
        stdout.write(Checker.coverageTable(Checker(workspace).coverage()));
      case ['new', final tag, final name, final englishName]:
        LocaleFiles(
          workspace,
        ).create(tag, name: name, englishName: englishName);
        stdout.writeln('Started locales/$tag. Translate its empty strings.');
      case ['sync']:
        final changed = LocaleFiles(workspace).sync();
        for (final file in changed) {
          stdout.writeln('synced $file');
        }
      case ['bundle', final out]:
        final languages = Bundler(workspace).bundle(out);
        stdout.writeln(
          'Bundled ${languages.length} languages into $out: '
          '${languages.join(', ')}.',
        );
      default:
        stdout.write(_usage);
        exit(64);
    }
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exit(1);
  }
}

void _check(L10nWorkspace workspace, String? only) {
  final problems = Checker(workspace).check(only: only);
  if (problems.isEmpty) {
    stdout.writeln('Every translation reads.');
    return;
  }

  Checker.report(problems);
  stderr.writeln('${problems.length} problems.');
  exit(1);
}

String _root() {
  final script = p.fromUri(Platform.script);
  return p.normalize(p.join(p.dirname(script), '..', '..'));
}
