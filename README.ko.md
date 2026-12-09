<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**macOS용 가벼운 AI 브라우저.<br>코딩 에이전트가 로그인된 내 탭에서 그대로 일합니다.**

<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/Swift-WebKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift + WebKit" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB app" />
<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT license" /></a>

[English](README.md) · **한국어**

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Claude가 링크를 누르는 Deck 화면: 페이지에 노란 테두리, 대상 링크에 'Click · @e15' 노란 링, 사이드바에 'Claude is in control'과 정지 버튼" /></p>

Deck은 매일 쓸 수 있는 작은 macOS 네이티브 브라우저입니다. Claude Code, Codex처럼 셸 명령을 실행할 수 있는 에이전트라면 `deck` CLI로 Deck을 다룹니다. 지금 보고 있는 탭을 읽고, 내 로그인으로 클릭하고 입력하며, 모든 조작이 화면에 노란색으로 표시됩니다.

에이전트에게 웹을 맡기면 보통 무언가를 포기해야 합니다. 헤드리스 브라우저는 어디에도 로그인되어 있지 않습니다. 확장 프로그램은 일하는 동안 내 Chrome을 차지합니다. Chromium 기반 AI 브라우저는 무겁고 자체 에이전트가 따라옵니다. Deck은 브라우저 자체입니다. 가볍고, 내 세션을 그대로 쓰고, 이미 쓰는 에이전트 무엇이든 붙일 수 있습니다.

## 왜 Deck인가

- **가볍습니다.** 시스템 WebKit 위의 네이티브 Swift이고, Chromium을 싣지 않습니다. 앱은 12MB입니다. 뒤쪽 탭은 동면해 메모리를 돌려주고, 깨어 있는 탭은 최대 6개입니다.
- **내 에이전트, 내 로그인.** 확장 프로그램도, 원격 디버깅 포트도, 자동화용 프로필도 없습니다. 에이전트가 내가 쓰는 바로 그 탭에서 일합니다.
- **모든 조작이 보이고, 멈출 수 있습니다.** 탭, 페이지 테두리, 대상 요소가 노랗게 표시됩니다. 사이드바의 **정지**를 누르면 조작이 모두 막히고 읽기만 계속됩니다.
- **검수용 헤드리스 탭.** 에이전트가 화면 밖 탭을 빈 저장소나 내 로그인으로 열어, 내 화면을 건드리지 않고 자기 작업을 확인합니다.

## 설치

macOS 14 이상(Apple Silicon)이 필요합니다.

1. [Releases](https://github.com/dimvi/deck/releases/latest)에서 `Deck-<버전>-macos-arm64.zip`을 받아 압축을 풉니다.
2. `deck.app`을 응용 프로그램 폴더로 옮기고 엽니다. 처음에는 macOS가 막습니다(아래 참고).
3. Deck에서 **Deck → 명령줄 도구 설치…**를 누릅니다. `deck` 명령을 `~/.local/bin`에 연결하고(`PATH`에 들어 있어야 합니다), Claude Code를 쓰면 Deck 스킬도 설치합니다.
4. 원하면 **Deck → 기본 브라우저로 설정**.

> [!NOTE]
> **macOS가 경고하는 이유.** Deck 릴리즈는 아직 Apple Developer ID로 서명하거나 Apple 공증을 받지 않았습니다. 그래서 처음 열 때 *"Apple은 'deck'에 악성 코드가 없음을 확인할 수 없습니다"*가 뜹니다. 아래 중 하나를 한 번만 하면 열립니다.
> - Deck을 한 번 열어 본 뒤 **시스템 설정 → 개인정보 보호 및 보안**에서 **확인 없이 열기**를 누릅니다.
> - 또는 터미널에서 `xattr -dr com.apple.quarantine /Applications/deck.app`을 실행합니다.
>
> 앱 코드는 전부 이 저장소에 있고, 직접 빌드해서 써도 됩니다. 서명·공증된 릴리즈는 준비 중입니다.

### 소스에서 빌드

Xcode Command Line Tools(`xcode-select --install`)와 Node.js가 필요합니다.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh            # 한 번만: 로컬 서명 인증서
scripts/build.sh && scripts/install.sh
```

`scripts/install.sh`는 앱을 `~/Applications`에 넣고 `deck` 명령과 Claude 스킬까지 연결합니다.

## 에이전트에게 시키기

스킬을 설치하면 Claude Code가 알아서 Deck을 씁니다. 다른 에이전트는 `AGENTS.md`에 한 줄만 적으면 됩니다: *"Use the `deck` CLI to read and drive my browser. Run `deck help` first."*

| 이렇게 말하면 | 에이전트가 실행 |
|---|---|
| "지금 열어 둔 페이지 요약해 줘" | `deck tabs` → `deck read current` |
| "Jira 탭 찾아서 막힌 일 알려 줘" | `deck find jira` → `deck read 5` |
| "내 메모 보고 이 양식 채워 줘" | `deck read 3` → `deck type 3 @e7 "…"` (제출 전에 물어봄) |
| "localhost:3000 열어서 가입 화면 확인해 줘" | `deck open localhost:3000 --headless` → `deck shot 9` |
| "지난달 청구서 받아 줘" | `deck click 4 @e21` → `deck downloads` |

글 올리기, 결제, 삭제, 메시지 보내기처럼 되돌리기 어려운 일은 하기 전에 묻습니다. 전체 명령은 `deck help`에 있습니다.

## 안전

> [!WARNING]
> **Deck 안의 에이전트는 '나'로서 움직입니다.** 실제 로그인을 쓰기 때문에 내가 할 수 있는 일, 즉 메일 읽기, 글 올리기, 결제, 삭제를 모두 할 수 있습니다.
> - 웹페이지에는 AI 에이전트를 조종하려고 쓴 글이 숨어 있을 수 있습니다(프롬프트 인젝션). 노란 표시를 지켜보고, 이상하면 **정지**를 누르세요. 실수하면 손해가 큰 사이트에서는 에이전트를 혼자 두지 마세요.
> - Deck이 켜져 있는 동안에는 내 macOS 계정으로 실행되는 어떤 프로그램이든 소켓으로 Deck을 조작할 수 있습니다. 믿을 수 있는 맥에만 설치하세요.
> - 자동화를 금지하는 사이트도 있습니다. 에이전트가 내 계정으로 한 일의 책임은 나에게 있습니다.
> - Deck은 초기 소프트웨어이며, 어떤 보증도 없이 있는 그대로 제공됩니다.
>
> 자세한 내용과 취약점 신고 방법: [SECURITY.md](SECURITY.md)

## 동작 방식

- 앱이 로컬 유닉스 소켓(권한 600)으로 명령을 받습니다. CLI는 명령마다 JSON 한 줄을 보내고 답을 출력합니다.
- `deck read`는 페이지 본문과 함께 조작할 수 있는 요소마다 번호(`@e1`, `@e2`, …)를 붙여 돌려줍니다. 조작 명령은 이 번호를 받습니다.
- 에이전트 스크립트는 별도 WebKit content world에서 돌아서 페이지가 보거나 건드릴 수 없습니다.
- 동면한 탭은 웹 프로세스를 시스템에 돌려주고, 다시 열면 보던 자리에서 불러옵니다.

## 문서

- [사용 설명서](docs/guide.ko.md): 탭과 동면, 시크릿·헤드리스 탭, 대화상자와 권한, 데이터 파일, 설정, 한계
- [개발](docs/development.ko.md): 빌드, 구조, 명령 추가, 디자인 토큰, 번역

## 상태

Deck은 초기 버전(0.1)입니다. 릴리즈는 아직 Apple Developer ID로 서명하지 않았습니다([설치](#설치) 참고). 알려진 한계는 [사용 설명서](docs/guide.ko.md#한계)에 있습니다. 이슈와 PR 환영합니다.

## 라이선스

[MIT](LICENSE). 함께 넣은 Pretendard 글꼴은 SIL Open Font License를 따릅니다.
