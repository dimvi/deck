<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**和 AI 智能体一起用的轻量 macOS 浏览器**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md) · **简体中文** · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Claude 正在点击链接的 Deck：页面被黄框圈出，边栏显示停止按钮" /></p>

Deck 是一个日常用的浏览器，Claude Code、Codex 等智能体也能用。\
让智能体“总结一下我正在看的页面”，它会直接看你已经打开的标签页。\
不用开新窗口，也不用重新登录。

- **小巧。** 只有 12 MB，用的是 macOS 自带的 WebKit，而不是 Chromium。\
  没在看的标签页会进入休眠，把内存腾出来。
- **不用再登录一次。** 智能体用的就是你正在用的标签页。\
  不需要扩展，也不需要单独的自动化浏览器。
- **它在做什么，一目了然。** 智能体点到的地方会亮起黄色。\
  按一下停止按钮就能让它停下。
- **测试不打扰你。** 智能体检查自己做的页面时，会开一个不会出现在你屏幕上的标签页。

## 安装

macOS 14 或更高版本，Apple 芯片。

1. 从 [Releases](https://github.com/dimvi/deck/releases/latest) 下载 zip 并解压。
2. 把 `deck.app` 移到“应用程序”文件夹，然后打开。
3. 在菜单栏中选择 **Deck → 安装命令行工具…**\
   这会添加 `deck` 命令；如果你用 Claude Code，还会装上 Deck 技能。

> [!NOTE]
> 第一次打开 Deck 时，macOS 会提示无法验证这个 App。\
> 这是因为 Deck 还没有用 Apple 开发者账号签名。\
> 前往 **系统设置 → 隐私与安全性**，点按 **仍要打开**。\
> 也可以在终端里运行 `xattr -dr com.apple.quarantine /Applications/deck.app`。

<details>
<summary>从源码构建</summary>

需要 Xcode Command Line Tools 和 Node.js。

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## 试着这样说

装好技能后，Claude Code 会自己用 Deck。\
其他智能体只需在 `AGENTS.md` 里加一行：*Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| 你说 | 它会做什么 |
|---|---|
| “总结一下我正在看的页面” | 读取你正在看的标签页 |
| “找到我的 Jira 标签页，告诉我哪些事卡住了” | 找到标签页并读取 |
| “按我的笔记把这个表单填好” | 填好后，提交前先问你 |
| “打开 localhost:3000，检查一下注册页面” | 在隐藏的标签页里检查 |
| “下载上个月的发票” | 一路点进去并下载 |

## 安全

> [!WARNING]
> 智能体是以你的身份在操作。\
> 你能做的它都能做：读邮件、发帖、付款、删除。
> - 网页里可能藏着专门用来骗 AI 智能体的指令。觉得不对劲就按停止。
> - Deck 运行时，你 Mac 账户里的任何程序都能控制它。只在你信任的 Mac 上安装。
> - 有些网站不允许自动化操作。智能体用你的账号做的事，由你负责。
>
> 详情见 [SECURITY.md](SECURITY.md)。

## 更多

- [使用指南](docs/guide.md)
- [开发文档](docs/development.md)
- 许可证：[MIT](LICENSE)
