# herdr-ct

A [herdr](https://herdr.dev) plugin that opens a live [code-tree](https://github.com/Andree37/code-tree)
pane (`ct watch`) next to the agent you are working with.

From the pane you see what needs you, what agents proposed, what is ready or stale, and act with single
keys: answer, accept, reject, decide, add sub-tasks, and **talk to the agent in the same tab about the
selected node** (through [intercom](https://github.com/Andree37/intercom)). `n` starts a separate agent
on a node in its own tab, when you want one.

## Install

```sh
go install github.com/Andree37/code-tree/cmd/ct@latest
go install github.com/Andree37/intercom/cmd/ic@latest && ic install claude
herdr plugin install Andree37/herdr-ct
```

Bind a key in `~/.config/herdr/config.toml`:

```toml
[[keys.command]]
key = "prefix+t"
type = "plugin_action"
command = "andree37.ct.open"          # or andree37.ct.open-below, andree37.ct.open-tab
description = "code-tree beside this agent"
```

The pane opens in the focused pane's folder, so it shows that project's `.tree/`. Close it like any pane;
nothing keeps running.

## The panel

A narrow pane on the right of each tab with a Claude: `ct panel --live`, a short read of that tab's
conversation (what waits for you, the chapters, where Claude is now, the latest decisions).

```toml
[[keys.command]]
key = "prefix+shift+b"
type = "plugin_action"
command = "andree37.ct.panel"
description = "code-tree panel in every tab (show or hide)"
```

The key shows it in every tab with a Claude, or, pressed in a tab that shows one, closes them all.
Shown or hidden is remembered: while shown, a tab that gets a Claude gets a panel too, and it comes
back after a restart. Focus it like any pane; `j`/`k` move, `Enter` opens or closes a chapter or opens
`ct see` at a prompt in a popup, `q` closes it. Every panel is as wide as herdr's sidebar (`sidebar_width`) and keeps that width through window
resizes and splits; `CT_PANEL_WIDTH` sets another width.

## Keys (in the pane)

`↑ ↓` move · `tab` Next / Tree · `enter` full node · `a` answer · `y` accept / done / still holds ·
`x` reject / send back · `c` decide · `t` talk · `w` ask the agent to work on it · `n` new agent ·
`+` sub-task · `e` note · `m` your intercom inbox · `s` sync · `?` help · `q` quit

## While you were away

```toml
[[keys.command]]
key = "prefix+shift+a"
type = "plugin_action"
command = "andree37.ct.away"
description = "what every Claude did while you were away"
```

A popup with every Claude herdr runs, the ones waiting on you first (with their question), and for each
what it did since you last closed the popup: prompts, busy time, files and lines changed, chapters.
Enter goes to that agent; `q` or Esc closes it.

