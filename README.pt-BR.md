<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**Um navegador leve para macOS que você divide com o seu agente de IA**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · **Português** · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck enquanto o Claude clica em um link: a página fica com contorno amarelo e a barra lateral mostra um botão Parar" /></p>

O Deck é um navegador para o dia a dia que o Claude Code, o Codex e outros agentes também podem usar.\
Peça ao seu agente "resume a página que estou vendo" e ele olha a aba que você já tem aberta.\
Sem janela nova, sem fazer login de novo.

- **Pequeno.** 12 MB, feito com o WebKit que já vem no macOS, e não com Chromium.\
  As abas que você não está olhando entram em suspensão e liberam memória.
- **Sem login duplo.** O seu agente usa as mesmas abas que você.\
  Sem extensão, sem navegador separado para automação.
- **Você vê o que ele está fazendo.** Tudo o que o agente clica fica destacado em amarelo.\
  Um botão Parar interrompe tudo.
- **Testes ficam fora da vista.** Quando um agente confere uma página que ele mesmo fez, ele abre uma aba que nunca aparece na sua tela.

## Instalação

macOS 14 ou posterior, Apple Silicon.

1. Baixe o zip em [Releases](https://github.com/dimvi/deck/releases/latest) e descompacte.
2. Mova o `deck.app` para Aplicativos e abra.
3. Na barra de menus, escolha **Deck → Instalar Ferramenta de Linha de Comando…**\
   Isso adiciona o comando `deck` e, se você usa o Claude Code, também a skill do Deck.

> [!NOTE]
> Na primeira vez que você abrir o Deck, o macOS vai dizer que não consegue verificar o app.\
> Isso acontece porque o Deck ainda não é assinado com uma conta de desenvolvedor da Apple.\
> Vá em **Ajustes do Sistema → Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.\
> Ou rode `xattr -dr com.apple.quarantine /Applications/deck.app` no Terminal.

<details>
<summary>Compilar a partir do código-fonte</summary>

Você precisa das Xcode Command Line Tools e do Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Experimente pedir

Com a skill instalada, o Claude Code usa o Deck por conta própria.\
Para outros agentes, adicione uma linha ao `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Peça | O que acontece |
|---|---|
| "Resume a página que estou vendo" | Lê a aba que você está olhando |
| "Acha minha aba do Jira e me diz o que está travado" | Encontra a aba e lê |
| "Preenche este formulário com as minhas notas" | Preenche e pergunta antes de enviar |
| "Abre localhost:3000 e confere a página de cadastro" | Confere em uma aba oculta |
| "Baixa a fatura do mês passado" | Navega até ela e baixa |

## Segurança

> [!WARNING]
> O seu agente age como se fosse você.\
> Ele pode ler seus e-mails, postar, pagar e apagar, do mesmo jeito que você.
> - Páginas da web podem esconder instruções feitas para enganar agentes de IA. Se algo parecer estranho, clique em Parar.
> - Enquanto o Deck estiver aberto, qualquer programa na sua conta do Mac pode controlá-lo. Só instale em um Mac de confiança.
> - Alguns sites não permitem automação. O que o seu agente faz com a sua conta é responsabilidade sua.
>
> Mais detalhes em [SECURITY.md](SECURITY.md).

## Mais

- [Guia do usuário](docs/guide.md)
- [Desenvolvimento](docs/development.md)
- Licença: [MIT](LICENSE)
