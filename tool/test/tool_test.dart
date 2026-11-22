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
    Directory(
      p.join(Directory.current.path, '..', 'template'),
    ).listSync(recursive: true).whereType<File>().forEach((file) {
      final relative = p.relative(
        file.path,
        from: p.join(Directory.current.path, '..', 'template'),
      );
      final target = File(p.join(root.path, 'template', relative))
        ..createSync(recursive: true);
      file.copySync(target.path);
    });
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
    expect(workspace.info('vi').packageName, 'lumide_l10n_vi');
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

  test('build makes a pack from the template with only translations', () {
    write(
      'locales/zh-Hans/locale.yaml',
      'name: 简体中文\nenglishName: Chinese (Simplified)\n',
    );
    write('locales/zh-Hans/git.json', {'git.push': '推送', 'git.deleted': ''});
    write('locales/zh-Hans/setting.json', {
      'setting.general.language.title': '',
    });

    final out = p.join(root.path, 'build', 'pack');
    final count = PackBuilder(
      workspace,
    ).build('zh-Hans', version: '1.0.3', out: out);

    expect(count, 1);
    final pubspec = File(p.join(out, 'pubspec.yaml')).readAsStringSync();
    expect(pubspec, contains('name: lumide_l10n_zh_hans'));
    expect(pubspec, contains('version: 1.0.3'));
    final plugin = File(p.join(out, 'plugin.yaml')).readAsStringSync();
    expect(plugin, contains('locale: zh-Hans'));
    expect(plugin, contains('englishName: "Chinese (Simplified)"'));
    expect(
      File(p.join(out, 'lib', 'lumide_l10n_zh_hans.dart')).existsSync(),
      isTrue,
    );
    expect(File(p.join(out, 'LICENSE')).existsSync(), isTrue);
    expect(read('build/pack/l10n/git.json'), {'git.push': '推送'});
    expect(File(p.join(out, 'l10n', 'setting.json')).existsSync(), isFalse);
    expect(File(p.join(out, 'pubspec.yaml.tmpl')).existsSync(), isFalse);
  });

  test('build refuses a version that is not x.y.z', () {
    write(
      'locales/vi/locale.yaml',
      'name: Tiếng Việt\nenglishName: Vietnamese\n',
    );

    expect(
      () => PackBuilder(
        workspace,
      ).build('vi', version: 'v1', out: p.join(root.path, 'out')),
      throwsFormatException,
    );
  });
}
