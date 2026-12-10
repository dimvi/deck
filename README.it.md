<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Un browser leggero per macOS da usare insieme al tuo agente IA**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · **Italiano**

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck mentre Claude fa clic su un link: la pagina è evidenziata in giallo e la barra laterale mostra il pulsante Interrompi" /></p>

Deck è un browser per tutti i giorni che possono usare anche Claude Code, Codex e altri agenti.\
Chiedi al tuo agente "riassumi la pagina che sto guardando" e lui legge il pannello che hai già aperto.\
Niente finestre nuove, niente login da rifare.

- **Leggero.** 12 MB, basato sul WebKit incluso in macOS invece che su Chromium.\
  I pannelli che non stai guardando vanno in sospensione e liberano memoria.
- **Nessun secondo login.** Il tuo agente usa i tuoi stessi pannelli.\
  Nessuna estensione, nessun browser separato per l’automazione.
- **Vedi cosa fa.** Tutto ciò che l’agente clicca si illumina di giallo.\
  Basta il pulsante Interrompi per fermarlo.
- **I test restano nascosti.** Quando un agente controlla una pagina che ha creato, apre un pannello che non compare mai sul tuo schermo.

## Installazione

macOS 14 o successivo, Apple Silicon.

1. Scarica lo zip da [Releases](https://github.com/dimvi/deck/releases/latest) ed estrailo.
2. Sposta `deck.app` in Applicazioni e aprilo.
3. Dalla barra dei menu, scegli **Deck → Installa strumento da riga di comando…**\
   Aggiunge il comando `deck` e, se usi Claude Code, anche la skill di Deck.

> [!NOTE]
> La prima volta che apri Deck, macOS dice che non può verificare l’app.\
> Succede perché Deck non è ancora firmato con un account sviluppatore Apple.\
> Vai in **Impostazioni di Sistema → Privacy e sicurezza** e fai clic su **Apri comunque**.\
> Oppure esegui `xattr -dr com.apple.quarantine /Applications/deck.app` nel Terminale.

<details>
<summary>Compilare dal codice sorgente</summary>

Servono gli Xcode Command Line Tools e Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Prova a chiedere

Con la skill installata, Claude Code usa Deck da solo.\
Per gli altri agenti, aggiungi una riga ad `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Chiedi | Cosa succede |
|---|---|
| "Riassumi la pagina che sto guardando" | Legge il pannello che hai davanti |
| "Trova il mio pannello di Jira e dimmi cosa è bloccato" | Trova il pannello e lo legge |
| "Compila questo modulo con i miei appunti" | Lo compila, poi chiede prima di inviare |
| "Apri localhost:3000 e controlla la pagina di registrazione" | Lo controlla in un pannello nascosto |
| "Scarica la fattura del mese scorso" | Ci arriva e la scarica |

## Sicurezza

> [!WARNING]
> Il tuo agente agisce come se fossi tu.\
> Può leggere la tua posta, pubblicare, pagare ed eliminare, proprio come te.
> - Le pagine web possono nascondere istruzioni pensate per ingannare gli agenti IA. Se qualcosa non ti convince, premi Interrompi.
> - Finché Deck è aperto, qualsiasi programma del tuo account Mac può controllarlo. Installalo solo su un Mac di cui ti fidi.
> - Alcuni siti non permettono l’automazione. Quello che il tuo agente fa con il tuo account è una tua responsabilità.
>
> Maggiori dettagli in [SECURITY.md](SECURITY.md).

## Altro

- [Guida utente](docs/guide.md)
- [Sviluppo](docs/development.md)
- Licenza: [MIT](LICENSE)
