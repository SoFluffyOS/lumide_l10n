# Translating Lumide

> **TL;DR**
> 1. Edit the files in `locales/<language>/`, filling in the empty strings.
> 2. Run `dart run tool/bin/l10n.dart check`.
> 3. Open a pull request. Once it merges, Lumide picks it up within a day.

## ✍️ Translate

Each language's folder has the same files as `en/`, with the same keys. An empty string is a key nobody translated yet:

```json
{
  "corgi_branches.checkout": "",
  "corgi_branches.new_branch_from": "Tạo nhánh từ ''{name}''…"
}
```

Read the English in `en/` next to it. A key starting with `@` there says what the text is for, such as a button or a title.

- **Keep every `{argument}`** exactly as in the English: `{name}` is filled in by Lumide.
- **Quotes around an argument** are written twice: `''{name}''` shows as `'main'`. A single `'{name}'` shows the text `{name}`.
- **Plurals** pick a form by number. Use your language's forms (`one`, `few`, `many`, `other`…), and always keep `other`. `#` is the number:

  ```
  {count, plural, other {Đã xoá # tệp}}
  ```

- **Choices** (`{kind, select, file {…} other {…}}`) keep their branch names in English; translate only the text inside the braces.
- **Leave alone**: Lumide, C.O.R.G.I., O.W.L., Raccoon, tanuki, key names such as ⌘ or Ctrl, and anything that looks like code or a command.

A translation that breaks one of these rules shows in English in Lumide, so `check` refuses it before it ships.

## ✅ Check

```bash
cd tool && dart pub get && cd ..
dart run tool/bin/l10n.dart check        # every language
dart run tool/bin/l10n.dart check vi     # one language
dart run tool/bin/l10n.dart coverage     # how much is translated
```

## 🌱 Start a language

```bash
dart run tool/bin/l10n.dart new pt-BR "Português (Brasil)" "Portuguese (Brazil)"
```

It creates `locales/pt-BR/` with every key empty. Use a tag like `vi`, `zh-Hans` or `pt-BR`. Right-to-left languages wait until Lumide lays them out.

## 🔁 When Lumide changes

Each Lumide release exports its English to `en/`, then runs `sync`: new keys appear empty in every language, and keys Lumide no longer has go away. Translations already there stay.

## 🚀 For maintainers

- **Publishing** is automatic. Every merge to `main` that touches `en/`, `locales/` or `tool/` runs the Packs workflow: it checks every language, bundles them with `dart run tool/bin/l10n.dart bundle`, and force-pushes the `packs` branch.
- **Lumide reads** `https://raw.githubusercontent.com/SoFluffyOS/lumide_l10n/packs/index.json`, downloads a language's file when someone picks it, checks its SHA-256, and looks for a newer one once a day.
- **A new language** shows in Lumide's language list as soon as it has one translated string. Text not translated yet shows in English.
