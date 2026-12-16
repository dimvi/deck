# Deck 개발

[English](development.md) · **한국어** · [README](../README.ko.md)

## 빌드

```sh
scripts/build.sh      # 결과: .build/deck/deck.app, .build/deck/deck
```

처음 한 번은 서명 인증서를 만듭니다.

```sh
scripts/setup-signing.sh   # 로그인 키체인에 자체 서명 인증서 "Deck Local"을 만든다
```

빌드 스크립트는 이 인증서로 앱을 서명합니다. 서명이 매번 같아야 macOS가 다시 빌드한 앱을 같은 앱으로 보고, 앞서 허용한 권한(다운로드 폴더 접근 등)을 다시 묻지 않습니다. 인증서가 없으면 임시 서명으로 빌드하고 경고를 출력합니다.

Xcode 없이 Command Line Tools의 `swiftc`로 빌드합니다. 지금 설치된 Command Line Tools는 SwiftPM 매니페스트 라이브러리와 인터페이스 버전이 맞지 않아 `swift build`가 실패합니다. 그래서 `Package.swift` 대신 빌드 스크립트를 씁니다.

## 릴리즈

```sh
scripts/release.sh   # 결과: .build/release/Deck-<버전>-macos-arm64.zip과 .sha256
```

릴리즈하기 전에 `CHANGELOG.md`의 **Unreleased** 섹션 제목을 버전과 날짜로 바꿉니다. `release.sh`는 그 섹션이 없으면 중단하고, 있으면 그 내용을 릴리즈 노트 파일로 만듭니다. 버전은 `Resources/Info.plist`의 `CFBundleShortVersionString`에서 읽습니다. 스크립트가 zip을 올리는 `gh release create` 명령을 출력합니다. 릴리즈는 Apple Developer ID가 아닌 로컬 "Deck Local" 인증서로 서명하므로 공증되지 않습니다. 사용자가 여는 방법은 README에 있습니다. 매번 같은 인증서로 서명해야 업데이트해도 macOS 권한이 유지됩니다.

Deck은 GitHub의 최신 릴리즈를 받아 스스로 업데이트합니다(`Updater`). `release.sh`가 만드는 `Deck-<버전>-macos-arm64.zip`과 `.zip.sha256` 파일 이름으로 릴리즈 파일을 찾으므로, 이 이름을 바꾸면 안 됩니다. 앱을 교체하기 전에 체크섬, 번들 ID와 버전, 그리고 새 앱이 실행 중인 앱과 같은 인증서로 서명되었는지를 확인합니다. 따라서 ad hoc 서명이나 다른 인증서로 서명한 빌드는 스스로 업데이트할 수 없습니다. 초안과 사전 릴리즈는 무시합니다. 격리 실행(`DECK_HOME`)에서는 업데이트를 확인하지 않습니다.

앱 안에 Claude 스킬(`Contents/Resources/skill/deck`)이 들어 있고, `scripts/install.sh`를 돌리지 않은 사용자는 **Deck → 명령줄 도구 설치…**로 CLI와 스킬을 연결합니다.

## 구조

```
Sources/
  DeckProtocol/    앱과 CLI가 주고받는 소켓 규약 (JSON 한 줄 요청 → JSON 한 줄 응답)
  deck/            CLI. 인자를 앱에 넘기고 결과를 출력한다
  DeckApp/
    Browser/       탭·동면·즐겨찾기·방문 기록·다운로드 상태(Browser), 탭의 저장소 종류(Models의 TabStorage), WKWebView 위임(WebController), 페이지 조작 스크립트(AgentScript)
                   사이트 권한 저장(SitePermissions), 권한·알림·로그인 요청 처리(SiteRequests), 키체인 비밀번호(Credentials),
                   로그인 양식·알림 심 스크립트(PageScripts), WebKit 사설 API 호출(WebKitSPI),
                   GitHub 릴리즈 자동 업데이트(Updater), 설정 저장·검색 엔진·앱 언어·다시 열기(Preferences)
    UI/            SwiftUI 화면: 사이드바, 주소창, 웹페이지 카드, 메뉴, 설정 화면(SettingsPage), 바꿀 수 있는 메뉴 단축키(Shortcuts), 활성 탭·메모리 팝오버(ResourcePanel). 헤드리스 탭을 붙이는 화면 밖 숨은 창(HeadlessHost), 격리 실행의 창·메뉴 숨기기(IsolatedWindows)
                   시트(Sheets), 오류·충돌 화면(SystemPages), 주소창 팝오버(Popovers), 토스트·확대 HUD·찾기 바·주소창 표시(Indicators)
    Control/       소켓 서버와 명령 레지스트리. 기능 모듈이 명령을 등록하면 help가 자동으로 만들어진다
    Design/        Tokens.swift(자동 생성)와 토큰 적용 도구(Theme.swift)
design/            tokens.js: 색·간격·글자 토큰의 단일 원천
tools/             gen-tokens.mjs: design/tokens.js → Tokens.swift
scripts/           build.sh(빌드), install.sh(설치), setup-signing.sh(서명 인증서 만들기)
skill/deck/        Claude 스킬
```

## 명령 추가

1. `Sources/DeckApp/Control/`에 명령 파일을 만들고 `Command`를 등록합니다. 설명(`summary`, `details`, `examples`)이 곧 `deck help` 내용입니다.
2. `CommandRegistry.standard`에서 그 모듈의 `register`를 부릅니다.
3. 페이지를 바꾸는 명령은 `mutates: true`로 둡니다. 정지 버튼에 막히고, 실행 중에 `markAgent`로 화면에 표시를 띄웁니다.

## 디자인 토큰

`design/tokens.js`를 고친 뒤 `node tools/gen-tokens.mjs`를 실행합니다. `scripts/build.sh`도 빌드 전에 이 생성기를 실행합니다. `Tokens.swift`는 직접 고치지 않습니다.

## 번역

영어가 기본 언어입니다. 앱 화면 문구는 `Sources/DeckApp/Design/Localization.swift`의 `L("English text")`를 거칩니다. 값은 `L("Close %d Tabs", n)`처럼 printf 자리표시자로 넣습니다.

한국어 번역은 `Resources/ko.lproj/Localizable.strings`에 `"English text" = "번역";`으로 적습니다. 번역이 없으면 영어 문구가 그대로 나옵니다. Info.plist 문구(카메라·마이크·위치 권한)는 `InfoPlist.strings`에서 번역합니다.

앞말에 따라 바뀌는 조사(을/를, 이/가, 과/와, 으로/로)는 `%@` 바로 뒤에 `"%@을(를) 열지 못했습니다"`처럼 표시를 붙입니다. 실행할 때 `Korean.resolveParticle`이 알맞은 조사로 바꾸므로 표시를 고치지 마세요.

`deck` CLI 출력은 영어로만 씁니다.
