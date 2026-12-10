<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**AIエージェントと一緒に使える、軽いmacOSブラウザ**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · **日本語** · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Claudeがリンクをクリックしているところ: ページが黄色の枠で囲まれ、サイドバーに停止ボタンが出ている" /></p>

Deckは普段使いのブラウザで、Claude CodeやCodexなどのエージェントも使えます。\
エージェントに「今見ているページをまとめて」と頼むと、開いているタブをそのまま見て答えます。\
新しいウインドウも、ログインし直しも要りません。

- **軽い。** 12 MBで、ChromiumではなくmacOS標準のWebKitで動きます。\
  見ていないタブはスリープして、メモリを空けます。
- **ログインし直さなくていい。** エージェントはあなたが使っているタブをそのまま使います。\
  拡張機能も、自動化専用のブラウザも要りません。
- **何をしているか見える。** エージェントがクリックしたところは黄色く光ります。\
  停止ボタンひとつで止まります。
- **テストは見えないところで。** エージェントが自分で作ったページを確認するときは、画面に出ないタブを開きます。

## インストール

macOS 14以降、Apple Silicon。

1. [Releases](https://github.com/dimvi/deck/releases/latest)からzipをダウンロードして展開します。
2. `deck.app`を「アプリケーション」に移して開きます。
3. メニューバーから **Deck → コマンドラインツールをインストール…** を選びます。\
   `deck`コマンドが入り、Claude Codeを使っていればDeckスキルも入ります。

> [!NOTE]
> 初めて開くと、macOSが「アプリを検証できない」と表示します。\
> DeckがまだApple Developerアカウントで署名されていないためです。\
> **システム設定 → プライバシーとセキュリティ** で **このまま開く** をクリックしてください。\
> または、ターミナルで `xattr -dr com.apple.quarantine /Applications/deck.app` を実行します。

<details>
<summary>ソースからビルド</summary>

Xcode Command Line ToolsとNode.jsが必要です。

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## 頼んでみよう

スキルを入れておけば、Claude Codeは自分からDeckを使います。\
ほかのエージェントには、`AGENTS.md`に1行足してください: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| 頼むこと | どうなるか |
|---|---|
| 「今見ているページをまとめて」 | 見ているタブを読みます |
| 「Jiraのタブを探して、止まっているものを教えて」 | タブを探して読みます |
| 「メモを見てこのフォームを埋めて」 | 入力して、送信する前に確認します |
| 「localhost:3000を開いてサインアップ画面を確認して」 | 見えないタブで確認します |
| 「先月の請求書をダウンロードして」 | 画面をたどってダウンロードします |

## 安全のために

> [!WARNING]
> エージェントは「あなた」として動きます。\
> あなたと同じように、メールを読み、投稿し、支払い、削除できます。
> - Webページには、AIエージェントをだますための指示が隠れていることがあります。おかしいと思ったら停止を押してください。
> - Deckが起動している間は、そのMacアカウントのどのプログラムからでも操作できます。信頼できるMacにだけインストールしてください。
> - 自動操作を禁止しているサイトもあります。エージェントがあなたのアカウントでしたことは、あなたの責任です。
>
> 詳しくは[SECURITY.md](SECURITY.md)へ。

## その他

- [ユーザガイド](docs/guide.md)
- [開発](docs/development.md)
- ライセンス: [MIT](LICENSE)
