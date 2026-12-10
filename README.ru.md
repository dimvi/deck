<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Легкий браузер для macOS, которым вы пользуетесь вместе с ИИ-агентом**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · **Русский** · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck в момент, когда Claude нажимает на ссылку: страница обведена желтой рамкой, на боковой панели кнопка «Стоп»" /></p>

Deck — обычный браузер на каждый день, которым могут пользоваться и Claude Code, Codex и другие агенты.\
Попросите агента «перескажи страницу, которую я смотрю», и он заглянет в уже открытую вкладку.\
Без нового окна и повторного входа.

- **Маленький.** 12 МБ: вместо Chromium — WebKit, который уже есть в macOS.\
  Вкладки, на которые вы не смотрите, засыпают и освобождают память.
- **Без второго входа.** Агент работает в тех же вкладках, что и вы.\
  Ни расширений, ни отдельного браузера для автоматизации.
- **Видно, что он делает.** Все, на что нажимает агент, подсвечивается желтым.\
  Одна кнопка «Стоп» его останавливает.
- **Тесты не мешают.** Когда агент проверяет сделанную им страницу, он открывает вкладку, которая никогда не появляется у вас на экране.

## Установка

macOS 14 или новее, Apple Silicon.

1. Скачайте zip со страницы [Releases](https://github.com/dimvi/deck/releases/latest) и распакуйте.
2. Перенесите `deck.app` в «Программы» и откройте.
3. В строке меню выберите **Deck → Установить инструмент командной строки…**\
   Появится команда `deck`, а если у вас есть Claude Code, то и навык Deck.

> [!NOTE]
> При первом запуске macOS сообщит, что не может проверить приложение.\
> Это потому, что Deck пока не подписан аккаунтом разработчика Apple.\
> Откройте **Системные настройки → Конфиденциальность и безопасность** и нажмите **Открыть все равно**.\
> Или выполните в Терминале `xattr -dr com.apple.quarantine /Applications/deck.app`.

<details>
<summary>Сборка из исходников</summary>

Нужны Xcode Command Line Tools и Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Что можно попросить

Если навык установлен, Claude Code сам берется за Deck.\
Для других агентов добавьте строку в `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Просьба | Что происходит |
|---|---|
| «Перескажи страницу, которую я смотрю» | Читает вкладку, на которую вы смотрите |
| «Найди мою вкладку Jira и скажи, что заблокировано» | Находит вкладку и читает ее |
| «Заполни эту форму по моим заметкам» | Заполняет и спрашивает перед отправкой |
| «Открой localhost:3000 и проверь страницу регистрации» | Проверяет в скрытой вкладке |
| «Скачай счет за прошлый месяц» | Проходит по страницам и скачивает |

## Безопасность

> [!WARNING]
> Агент действует от вашего имени.\
> Он может читать вашу почту, публиковать, платить и удалять — так же, как вы.
> - На веб-страницах бывают спрятаны инструкции, чтобы обмануть ИИ-агентов. Если что-то выглядит странно, нажмите «Стоп».
> - Пока Deck запущен, им может управлять любая программа в вашей учетной записи Mac. Устанавливайте его только на Mac, которому доверяете.
> - Некоторые сайты запрещают автоматизацию. За то, что агент делает от вашего аккаунта, отвечаете вы.
>
> Подробнее в [SECURITY.md](SECURITY.md).

## Еще

- [Руководство пользователя](docs/guide.md)
- [Разработка](docs/development.md)
- Лицензия: [MIT](LICENSE)
