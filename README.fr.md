<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Un navigateur macOS léger que vous partagez avec votre agent IA**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · **Français** · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck pendant que Claude clique sur un lien : la page est entourée de jaune et la barre latérale affiche un bouton Arrêter" /></p>

Deck est un navigateur de tous les jours que Claude Code, Codex et d’autres agents peuvent aussi utiliser.\
Dites à votre agent « Résume la page que je regarde » et il lit l’onglet que vous avez déjà ouvert.\
Pas de nouvelle fenêtre, pas besoin de vous reconnecter.

- **Léger.** 12 Mo, construit sur le WebKit fourni avec macOS plutôt que sur Chromium.\
  Les onglets que vous ne regardez pas se mettent en veille et libèrent leur mémoire.
- **Pas de seconde connexion.** Votre agent utilise vos onglets.\
  Ni extension, ni navigateur d’automatisation à part.
- **Vous voyez ce qu’il fait.** Tout ce que l’agent clique s’allume en jaune.\
  Un seul bouton Arrêter suffit à le stopper.
- **Les tests restent hors de vue.** Quand un agent vérifie une page qu’il a créée, il ouvre un onglet qui n’apparaît jamais à l’écran.

## Installation

macOS 14 ou ultérieur, Apple Silicon.

1. Téléchargez le zip depuis [Releases](https://github.com/dimvi/deck/releases/latest) et décompressez-le.
2. Placez `deck.app` dans Applications et ouvrez-le.
3. Dans la barre des menus, choisissez **Deck → Installer l’outil de ligne de commande…**\
   Cela ajoute la commande `deck`, ainsi que la skill Deck si vous utilisez Claude Code.

> [!NOTE]
> À la première ouverture, macOS indique qu’il ne peut pas vérifier l’app.\
> C’est parce que Deck n’est pas encore signé avec un compte développeur Apple.\
> Allez dans **Réglages Système → Confidentialité et sécurité** et cliquez sur **Ouvrir quand même**.\
> Ou lancez `xattr -dr com.apple.quarantine /Applications/deck.app` dans Terminal.

<details>
<summary>Compiler depuis les sources</summary>

Il vous faut les Command Line Tools de Xcode et Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Essayez de demander

Une fois la skill installée, Claude Code se sert de Deck tout seul.\
Pour les autres agents, ajoutez une ligne à `AGENTS.md` : *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Demande | Ce qui se passe |
|---|---|
| « Résume la page que je regarde » | Lit l’onglet affiché |
| « Trouve mon onglet Jira et dis-moi ce qui bloque » | Trouve l’onglet et le lit |
| « Remplis ce formulaire avec mes notes » | Le remplit, puis demande avant d’envoyer |
| « Ouvre localhost:3000 et vérifie la page d’inscription » | Vérifie dans un onglet caché |
| « Télécharge la facture du mois dernier » | Navigue jusqu’à elle et la télécharge |

## Sécurité

> [!WARNING]
> Votre agent agit en votre nom.\
> Il peut lire vos e-mails, publier, payer et supprimer, comme vous.
> - Des pages web peuvent cacher des instructions conçues pour piéger les agents IA. Si quelque chose vous semble louche, appuyez sur Arrêter.
> - Tant que Deck est ouvert, n’importe quel programme de votre compte Mac peut le contrôler. Ne l’installez que sur un Mac de confiance.
> - Certains sites interdisent l’automatisation. Ce que votre agent fait avec votre compte relève de votre responsabilité.
>
> Plus de détails dans [SECURITY.md](SECURITY.md).

## Plus

- [Guide d’utilisation](docs/guide.md)
- [Développement](docs/development.md)
- Licence : [MIT](LICENSE)
