<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**和 AI 代理一起用的輕量 macOS 瀏覽器**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Claude 正在點連結的 Deck：頁面被黃框圈起來，側邊欄顯示停止按鈕" /></p>

Deck 是平常用的瀏覽器，Claude Code、Codex 等 AI 代理也能用。\
請代理「幫我整理現在這一頁」，它就會直接看你已經開著的標籤頁。\
不用開新視窗，也不用重新登入。

- **輕巧。** 只有 12 MB，用的是 macOS 內建的 WebKit，不是 Chromium。\
  沒在看的標籤頁會進入休眠，把記憶體讓出來。
- **不用再登入一次。** 代理用的就是你正在用的標籤頁。\
  不需要延伸功能，也不需要另外的自動化瀏覽器。
- **它在做什麼，一看就知道。** 代理點到的地方會亮起黃色。\
  按一下停止按鈕就能讓它停下。
- **測試不打擾你。** 代理檢查自己做的頁面時，會開一個不會出現在你畫面上的標籤頁。

## 安裝

macOS 14 或以上版本，Apple 晶片。

1. 從 [Releases](https://github.com/dimvi/deck/releases/latest) 下載 zip 並解壓縮。
2. 把 `deck.app` 移到「應用程式」檔案夾，然後打開。
3. 從選單列選擇 **Deck → 安裝命令列工具…**\
   這會加入 `deck` 指令；如果你用 Claude Code，也會一併裝好 Deck 技能。

> [!NOTE]
> 第一次打開 Deck 時，macOS 會說無法驗證這個 App。\
> 這是因為 Deck 還沒有用 Apple 開發者帳號簽署。\
> 到 **系統設定 → 隱私權與安全性**，按一下 **強制打開**。\
> 也可以在「終端機」執行 `xattr -dr com.apple.quarantine /Applications/deck.app`。

<details>
<summary>從原始碼建置</summary>

需要 Xcode Command Line Tools 和 Node.js。

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## 試著這樣說

裝好技能後，Claude Code 會自己用 Deck。\
其他代理只要在 `AGENTS.md` 加一行：*Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| 你說 | 它會怎麼做 |
|---|---|
| 「幫我整理現在這一頁」 | 讀你正在看的標籤頁 |
| 「找到我的 Jira 標籤頁，告訴我哪些事卡住了」 | 找到標籤頁並讀取 |
| 「照我的筆記把這張表單填好」 | 填好後，送出前先問你 |
| 「打開 localhost:3000，檢查註冊頁面」 | 在隱藏的標籤頁裡檢查 |
| 「下載上個月的帳單」 | 一路點進去並下載 |

## 安全

> [!WARNING]
> 代理是以你的身分在操作。\
> 你能做的它都能做：讀信、發文、付款、刪除。
> - 網頁裡可能藏著專門騙 AI 代理的指令。覺得不對勁就按停止。
> - Deck 執行時，你 Mac 帳號裡的任何程式都能控制它。只在你信任的 Mac 上安裝。
> - 有些網站不允許自動化操作。代理用你的帳號做的事，由你負責。
>
> 詳情請見 [SECURITY.md](SECURITY.md)。

## 更多

- [使用指南](docs/guide.md)
- [開發文件](docs/development.md)
- 授權：[MIT](LICENSE)
