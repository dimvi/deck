---
name: deck
description: Read and drive the user's Deck browser (the same tabs, the same logins) through the deck CLI. Use when the user points at a web page or tab they have open ("check this", "I have X open, take a look", "do Y in the browser", in any language), or asks you to check or operate a site that needs their login. Also use to test web pages you built, isolated from the user's screen (headless tabs).
---

# Deck

Deck is the browser the user uses every day. The `deck` CLI gives you the user's tabs and logins as they are.

## Start

Run `deck help` first. It lists every command and how to use it. It is the single source of truth for commands, so they are not repeated here.

## Rules

- Work out which tab the user means yourself. Look with `deck tabs` (the tab marked current, then recently viewed tabs) and `deck find <query>`. If several tabs match, ask the user.
- Reads (`tabs`, `find`, `read`, `shot`) never change the user's screen. When you only need to check something, use reads only.
- Testing that has nothing to do with the user's tabs (checking a page you built, for example) goes in a headless tab opened with `deck open <url> --headless`. It never touches the user's screen.
- Actions (`click`, `type`, …) happen in the user's real accounts. Before anything hard to undo, such as posting, paying, deleting or sending a message, ask the user.
- If a command fails because the user stopped agent actions, stop and ask the user.
- If a result says a dialog is open, read it with `deck dialog <tab>` and answer it. Permission requests (camera, location, opening an external app) and HTTP logins are the user's call: ask them.
- To see the screen, open the PNG path that `deck shot <tab>` prints with your Read tool.
