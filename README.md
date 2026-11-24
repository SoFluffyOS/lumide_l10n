# 🦊 Lumide in your language

Lumide's menus, settings, panes and dialogs, translated. Lumide downloads your language from this repo the moment you pick it.

> **TL;DR**
> 1. Open **Settings → General → Language**.
> 2. Pick your language.
> 3. That's it. Lumide downloads it and switches right away.

## 🌍 Languages

| Language | Folder |
|---|---|
| Español | `locales/es` |
| Português (Brasil) | `locales/pt-BR` |
| Русский | `locales/ru` |
| Українська | `locales/uk` |
| Tiếng Việt | `locales/vi` |
| 日本語 | `locales/ja` |
| 한국어 | `locales/ko` |
| 简体中文 | `locales/zh-Hans` |

Text that isn't translated yet shows in English. Your open files, terminals and chats stay as they were when you switch.

## 🤝 Help translate

Fix a word, finish a language, or start a new one: it's a JSON file and a pull request. [CONTRIBUTING.md](CONTRIBUTING.md) has the steps.

Every merged change reaches Lumide within a day, without waiting for a Lumide release.

## 📦 What's here

- `en/` is Lumide's English, exported from Lumide. Don't edit it here.
- `locales/<language>/` holds one language: `locale.yaml` with its names, and the translations.
- `tool/` checks translations, counts what's translated and bundles them.
- The `packs` branch is what Lumide downloads: `index.json` and one file per language, rebuilt by CI on every merge.

## 📄 License

MIT. Your translations are shared under it too.

## Happy Coding 🦊
