# 🦊 Lumide in your language

Lumide's menus, settings, panes and dialogs, translated. Each language ships as a language pack: a small plugin you install from Lumide.

> **TL;DR**
> 1. Open **Settings → General → Language**.
> 2. Pick **Get More Languages…** and install your language's pack.
> 3. Pick your language. Lumide switches right away.

## 🌍 Languages

| Language | Pack |
|---|---|
| Tiếng Việt | `lumide_l10n_vi` |
| 简体中文 | `lumide_l10n_zh_hans` |

Text that isn't translated yet shows in English. Your open files, terminals and chats stay as they were when you switch.

## 🤝 Help translate

Fix a word, finish a language, or start a new one: it's a JSON file and a pull request. [CONTRIBUTING.md](CONTRIBUTING.md) has the steps.

Every merged change ships in the next version of its pack, without waiting for a Lumide release.

## 📦 What's here

- `en/` is Lumide's English, exported from Lumide. Don't edit it here.
- `locales/<language>/` holds one language: `locale.yaml` with its names, and the translations.
- `template/` is the pack every language is built from.
- `tool/` checks translations, counts what's translated and builds the packs.

## Happy Coding 🦊
