<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Ein schlanker macOS-Browser, den du mit deinem KI-Agenten teilst**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · **Deutsch** · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck, während Claude einen Link anklickt: Die Seite ist gelb umrandet, in der Seitenleiste steht eine Stopp-Taste" /></p>

Deck ist ein Browser für jeden Tag, den auch Claude Code, Codex und andere Agenten nutzen können.\
Sag deinem Agenten „Fass die Seite zusammen, die ich gerade offen habe“, und er schaut sich genau diesen Tab an.\
Kein neues Fenster, kein erneutes Anmelden.

- **Klein.** 12 MB, gebaut auf dem WebKit, das macOS mitbringt, statt auf Chromium.\
  Tabs, die du nicht ansiehst, schlafen ein und geben ihren Speicher frei.
- **Kein zweites Login.** Dein Agent nutzt dieselben Tabs wie du.\
  Keine Erweiterung, kein separater Automatisierungsbrowser.
- **Du siehst, was er tut.** Alles, was der Agent anklickt, leuchtet gelb auf.\
  Eine Stopp-Taste hält ihn an.
- **Tests bleiben unsichtbar.** Prüft ein Agent eine Seite, die er gebaut hat, öffnet er dafür einen Tab, der nie auf deinem Bildschirm erscheint.

## Installation

macOS 14 oder neuer, Apple Silicon.

1. Lade die ZIP-Datei unter [Releases](https://github.com/dimvi/deck/releases/latest) herunter und entpacke sie.
2. Zieh `deck.app` in den Ordner „Programme“ und öffne die App.
3. Wähle in der Menüleiste **Deck → Befehlszeilentool installieren …**\
   Damit bekommst du den Befehl `deck` und, falls du Claude Code nutzt, auch den Deck-Skill.

> [!NOTE]
> Beim ersten Öffnen meldet macOS, dass die App nicht überprüft werden kann.\
> Das liegt daran, dass Deck noch nicht mit einem Apple-Entwicklerkonto signiert ist.\
> Geh zu **Systemeinstellungen → Datenschutz & Sicherheit** und klick auf **Dennoch öffnen**.\
> Oder führ im Terminal `xattr -dr com.apple.quarantine /Applications/deck.app` aus.

<details>
<summary>Aus dem Quellcode bauen</summary>

Du brauchst die Xcode Command Line Tools und Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Probier mal

Mit installiertem Skill greift Claude Code von selbst zu Deck.\
Bei anderen Agenten reicht eine Zeile in `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Frag | Was passiert |
|---|---|
| „Fass die Seite zusammen, die ich offen habe“ | Liest den Tab, den du gerade ansiehst |
| „Such meinen Jira-Tab und sag mir, was blockiert ist“ | Findet den Tab und liest ihn |
| „Füll dieses Formular mit meinen Notizen aus“ | Füllt es aus und fragt vor dem Absenden |
| „Öffne localhost:3000 und prüf die Registrierung“ | Prüft sie in einem unsichtbaren Tab |
| „Lade die Rechnung vom letzten Monat herunter“ | Klickt sich durch und lädt sie herunter |

## Sicherheit

> [!WARNING]
> Dein Agent handelt in deinem Namen.\
> Er kann deine Mails lesen, posten, bezahlen und löschen, genau wie du.
> - Webseiten können Anweisungen verstecken, die KI-Agenten austricksen sollen. Wenn dir etwas komisch vorkommt, drück auf Stopp.
> - Solange Deck läuft, kann jedes Programm in deinem Mac-Benutzerkonto es steuern. Installier es nur auf einem Mac, dem du vertraust.
> - Manche Websites verbieten Automatisierung. Was dein Agent mit deinem Konto macht, liegt bei dir.
>
> Mehr dazu in [SECURITY.md](SECURITY.md).

## Mehr

- [Benutzerhandbuch](docs/guide.md)
- [Entwicklung](docs/development.md)
- Lizenz: [MIT](LICENSE)
