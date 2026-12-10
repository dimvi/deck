<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**AI 에이전트와 같이 쓰는 가벼운 macOS 브라우저**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · **한국어** · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Claude가 링크를 누르는 Deck 화면: 페이지에 노란 테두리, 사이드바에 정지 버튼" /></p>

Deck은 평소에 쓰는 브라우저이면서, Claude Code나 Codex 같은 에이전트도 같이 쓸 수 있는 브라우저입니다.\
에이전트한테 "지금 보는 페이지 정리해 줘"라고 하면 열어 둔 탭을 보고 답합니다.\
새 창을 띄우거나 다시 로그인할 필요가 없습니다.

- **가볍습니다.** 앱이 12MB이고, Chromium 대신 macOS에 들어 있는 WebKit을 씁니다.\
  안 보는 탭은 잠재워서 메모리를 비웁니다.
- **로그인을 다시 할 일이 없습니다.** 에이전트가 내가 쓰던 탭을 그대로 씁니다.\
  확장 프로그램도, 따로 띄우는 자동화용 브라우저도 필요 없습니다.
- **뭘 하는지 다 보입니다.** 에이전트가 누르는 곳이 노랗게 표시됩니다.\
  정지 버튼 하나로 바로 멈춥니다.
- **테스트는 안 보이는 탭에서.** 에이전트가 자기가 만든 페이지를 확인할 때는 내 화면에 뜨지 않는 탭을 따로 엽니다.

## 설치

macOS 14 이상, Apple Silicon 맥이 필요합니다.

1. [Releases](https://github.com/dimvi/deck/releases/latest)에서 zip을 받아 압축을 풉니다.
2. `deck.app`을 응용 프로그램 폴더로 옮기고 엽니다.
3. 메뉴 막대에서 **Deck → 명령줄 도구 설치…**를 누릅니다.\
   `deck` 명령이 생기고, Claude Code를 쓰면 Deck 스킬도 같이 깔립니다.

> [!NOTE]
> 처음 열면 macOS가 앱을 확인할 수 없다고 막습니다.\
> 아직 Apple 개발자 계정으로 서명하지 않아서 그렇습니다.\
> **시스템 설정 → 개인정보 보호 및 보안**에서 **확인 없이 열기**를 누르면 됩니다.\
> 터미널에서 `xattr -dr com.apple.quarantine /Applications/deck.app`을 실행해도 됩니다.

<details>
<summary>소스에서 빌드</summary>

Xcode Command Line Tools와 Node.js가 필요합니다.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # 처음 한 번
scripts/build.sh && scripts/install.sh
```

</details>

## 이렇게 시켜 보세요

스킬을 깔아 두면 Claude Code가 알아서 Deck을 씁니다.\
다른 에이전트는 `AGENTS.md`에 한 줄만 적어 주세요: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| 이렇게 말하면 | 이렇게 합니다 |
|---|---|
| "지금 보는 페이지 정리해 줘" | 보고 있는 탭을 읽습니다 |
| "Jira 탭 찾아서 막힌 일 알려 줘" | 탭을 찾아서 읽습니다 |
| "내 메모 보고 이 양식 채워 줘" | 채운 다음, 제출 전에 물어봅니다 |
| "localhost:3000 열어서 가입 화면 봐 줘" | 안 보이는 탭에서 확인합니다 |
| "지난달 청구서 받아 줘" | 찾아 들어가서 내려받습니다 |

## 조심할 점

> [!WARNING]
> 에이전트는 '나'로서 움직입니다.\
> 내가 할 수 있는 일이면 메일 읽기, 글쓰기, 결제, 삭제까지 다 할 수 있습니다.
> - 웹페이지에 AI를 속이려는 지시문이 숨어 있을 수 있습니다. 이상하다 싶으면 정지를 누르세요.
> - Deck이 켜져 있는 동안에는 내 맥 계정의 다른 프로그램도 Deck을 조작할 수 있습니다. 믿을 수 있는 맥에만 설치하세요.
> - 자동화를 막아 둔 사이트도 있습니다. 에이전트가 내 계정으로 한 일은 내 책임입니다.
>
> 자세한 내용은 [SECURITY.md](SECURITY.md)에 있습니다.

## 더 보기

- [사용 설명서](docs/guide.ko.md)
- [개발 문서](docs/development.ko.md)
- 라이선스: [MIT](LICENSE)
