<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Un navegador ligero para macOS que compartes con tu agente de IA**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · **Español** · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck mientras Claude hace clic en un enlace: la página aparece marcada en amarillo y la barra lateral muestra el botón Detener" /></p>

Deck es un navegador para el día a día que también pueden usar Claude Code, Codex y otros agentes.\
Dile a tu agente "resume la página que estoy viendo" y mirará la pestaña que ya tienes abierta.\
Sin ventanas nuevas y sin volver a iniciar sesión.

- **Ligero.** 12 MB, hecho con el WebKit que ya trae macOS en lugar de Chromium.\
  Las pestañas que no estás mirando se suspenden y liberan memoria.
- **Sin iniciar sesión otra vez.** Tu agente usa las mismas pestañas que tú.\
  Sin extensiones ni un navegador aparte para automatizar.
- **Ves lo que hace.** Todo lo que pulsa el agente se marca en amarillo.\
  Un botón Detener lo para.
- **Las pruebas no se ven.** Cuando un agente revisa una página que ha hecho, abre una pestaña que nunca aparece en tu pantalla.

## Instalación

macOS 14 o posterior, Apple Silicon.

1. Descarga el zip desde [Releases](https://github.com/dimvi/deck/releases/latest) y descomprímelo.
2. Mueve `deck.app` a Aplicaciones y ábrelo.
3. En la barra de menús, elige **Deck → Instalar herramienta de línea de comandos…**\
   Se añade el comando `deck` y, si usas Claude Code, también la skill de Deck.

> [!NOTE]
> La primera vez que abras Deck, macOS dirá que no puede verificar la app.\
> Es porque Deck todavía no está firmado con una cuenta de desarrollador de Apple.\
> Ve a **Ajustes del Sistema → Privacidad y seguridad** y haz clic en **Abrir igualmente**.\
> O ejecuta `xattr -dr com.apple.quarantine /Applications/deck.app` en Terminal.

<details>
<summary>Compilar desde el código fuente</summary>

Necesitas las Command Line Tools de Xcode y Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Prueba a pedirle

Con la skill instalada, Claude Code usa Deck por su cuenta.\
Para otros agentes, añade una línea a `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Pídele | Qué hace |
|---|---|
| "Resume la página que estoy viendo" | Lee la pestaña que tienes delante |
| "Busca mi pestaña de Jira y dime qué está bloqueado" | Encuentra la pestaña y la lee |
| "Rellena este formulario con mis notas" | Lo rellena y te pregunta antes de enviarlo |
| "Abre localhost:3000 y revisa la página de registro" | Lo revisa en una pestaña oculta |
| "Descarga la factura del mes pasado" | Navega hasta ella y la descarga |

## Seguridad

> [!WARNING]
> Tu agente actúa como si fueras tú.\
> Puede leer tu correo, publicar, pagar y borrar, igual que tú.
> - Las páginas web pueden esconder instrucciones pensadas para engañar a los agentes de IA. Si algo te parece raro, pulsa Detener.
> - Mientras Deck esté abierto, cualquier programa de tu cuenta del Mac puede controlarlo. Instálalo solo en un Mac de confianza.
> - Algunos sitios no permiten la automatización. Lo que haga tu agente con tu cuenta es responsabilidad tuya.
>
> Más información en [SECURITY.md](SECURITY.md).

## Más

- [Guía de uso](docs/guide.md)
- [Desarrollo](docs/development.md)
- Licencia: [MIT](LICENSE)
