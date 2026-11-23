import 'dart:convert';
import 'dart:io';

import 'package:lumide_l10n_tool/lumide_l10n_tool.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late L10nWorkspace workspace;

  void write(String path, Object json) {
    File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(switch (json) {
        final String text => text,
        _ => jsonEncode(json),
      });
  }

  Map<String, Object?> read(String path) =>
      jsonDecode(File(p.join(root.path, path)).readAsStringSync())
          as Map<String, Object?>;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lumide_l10n_');
    workspace = L10nWorkspace(root.path);
    write('en/git.json', {
      'git.push': 'Push',
      '@git.push': {'description': 'Button'},
      'git.deleted':
          '{count, plural, one {Deleted # file} other {Deleted # files}}',
      'git.from': "From ''{name}''",
    });
    write('en/setting.json', {'setting.general.language.title': 'Language'});
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('new starts a language with every key empty', () {
    LocaleFiles(
      workspace,
    ).create('vi', name: 'Tiếng Việt', englishName: 'Vietnamese');

    expect(read('locales/vi/git.json'), {
      'git.push': '',
      'git.deleted': '',
      'git.from': '',
    });
    expect(workspace.info('vi').name, 'Tiếng Việt');
    expect(Checker(workspace).check(), isEmpty);
  });

  test('new refuses right-to-left languages and bad tags', () {
    expect(
      () => LocaleFiles(
        workspace,
      ).create('ar', name: 'العربية', englishName: 'Arabic'),
      throwsFormatException,
    );
    expect(
      () =>
          LocaleFiles(workspace).create('zh_hans', name: 'x', englishName: 'x'),
      throwsFormatException,
    );
  });

  test('sync keeps translations, adds new keys and drops old ones', () {
    write(
      'locales/vi/locale.yaml',
      'name: Tiếng Việt\nenglishName: Vietnamese\n',
    );
    write('locales/vi/git.json', {'git.push': 'Đẩy', 'git.gone': 'Cũ'});
    write('locales/vi/old.json', {'old.key': 'x'});

    LocaleFiles(workspace).sync();

    expect(read('locales/vi/git.json'), {
      'git.push': 'Đẩy',
      'git.deleted': '',
      'git.from': '',
    });
    expect(
      File(p.join(root.path, 'locales/vi/old.json')).existsSync(),
      isFalse,
    );
    expect(read('locales/vi/setting.json'), {
      'setting.general.language.title': '',
    });
  });

  test(
    'sync keeps a translation\'s notes after their key, and drops a gone key\'s',
    () {
      write(
        'locales/vi/locale.yaml',
        'name: Tiếng Việt\nenglishName: Vietnamese\n',
      );
      write('locales/vi/git.json', {
        '@@x-reviewer': 'Lan',
        'git.push': 'Đẩy',
        '@git.push': {'source_text': 'Push', 'x-state': 'draft'},
        'git.gone': 'Cũ',
        '@git.gone': {'source_text': 'Gone'},
      });

      LocaleFiles(workspace).sync();

      final synced = read('locales/vi/git.json');
      expect(synced.keys, [
        '@@x-reviewer',
        'git.push',
        '@git.push',
        'git.deleted',
        'git.from',
      ]);
      expect(synced['@git.push'], {'source_text': 'Push', 'x-state': 'draft'});
      expect(LocaleFiles(workspace).sync(), isEmpty);
    },
  );

  test('check finds what Lumide would leave out', () {
    write(
      'locales/vi/locale.yaml',
      'name: Tiếng Việt\nenglishName: Vietnamese\n',
    );
    write('locales/vi/git.json', {
      'git.push': 'Đẩy',
      'git.deleted': '{count, plural, other {Đã xoá # tệp}}',
      'git.from': "Từ '{name}'",
      'git.unknown': 'x',
      'setting.general.language.title': 'Ngôn ngữ',
    });
    write('locales/vi/extra.json', {'extra.key': 'x'});

    final problems = Checker(workspace).check().map((problem) => '$problem');

    expect(problems, hasLength(4));
    expect(problems, contains(contains("'git.from' uses no arguments")));
    expect(problems, contains(contains("'git.unknown' is not in the English")));
    expect(problems, contains(contains('belongs in another file')));
    expect(problems, contains(contains('en/extra.json does not exist')));
  });

  test('check finds broken ICU and a missing locale.yaml', () {
    write('locales/vi/git.json', {
      'git.deleted': '{count, plural, one {# tệp}',
    });

    final problems = Checker(workspace).check().map((problem) => '$problem');

    expect(problems, contains(contains('no locale.yaml')));
    expect(problems, contains(contains("'git.deleted'")));
  });

  test('coverage counts translated keys', () {
    write(
      'locales/vi/locale.yaml',
      'name: Tiếng Việt\nenglishName: Vietnamese\n',
    );
    write('locales/vi/git.json', {'git.push': 'Đẩy', 'git.deleted': ''});

    final coverage = Checker(workspace).coverage().single;

    expect(coverage.translated, 1);
    expect(coverage.total, 4);
    expect(coverage.percent, 25);
    expect(
      Checker.coverageTable([coverage]),
      contains('| `vi` | 1 / 4 | 25% |'),
    );
  });

  test('bundle writes each language with its hash, and an index', () {
    write(
      'locales/zh-Hans/locale.yaml',
      'name: 简体中文\nenglishName: Chinese (Simplified)\n',
    );
    write('locales/zh-Hans/git.json', {'git.push': '推送', 'git.deleted': ''});
    write('locales/zh-Hans/setting.json', {
      'setting.general.language.title': '语言',
    });
    write(
      'locales/vi/locale.yaml',
      'name: Tiếng Việt\nenglishName: Vietnamese\n',
    );
    write('locales/vi/git.json', {'git.push': ''});

    final out = p.join(root.path, 'packs');
    final languages = Bundler(workspace).bundle(out);

    expect(languages, ['zh-Hans']);
    final file = File(p.join(out, 'zh-Hans.json'));
    expect(jsonDecode(file.readAsStringSync()), {
      'git.push': '推送',
      'setting.general.language.title': '语言',
    });
    final index = read('packs/index.json');
    expect(index['format'], 1);
    final entry = (index['languages'] as List).single as Map;
    expect(entry['locale'], 'zh-Hans');
    expect(entry['name'], '简体中文');
    expect(entry['file'], 'zh-Hans.json');
    expect(entry['bytes'], file.lengthSync());
    expect(entry['sha256'], hasLength(64));
    expect(entry['translated'], 2);
    expect(entry['total'], 4);
  });
}
