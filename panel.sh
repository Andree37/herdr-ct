#!/bin/sh
# The code-tree panel: `ct panel --live` in a narrow pane on the right of each
# tab with a Claude, like a side panel. On or off is remembered (in the plugin's
# state dir), so it stays that way across sessions and restarts.
#
#   panel.sh toggle   this tab shows a panel: close every panel (off); else on,
#                     with one in each tab with a Claude
#   panel.sh ensure   when on: a panel in each tab with a Claude that has none
#                     (startup); in an event hook, only the event's own tab, so
#                     a panel you closed with q stays closed
#   panel.sh fit      every panel back to its width (after a resize or a split)
#   panel.sh prune    close every panel left alone in its tab (you closed the
#                     rest), so the tab goes with it
#
# Every panel is as wide as herdr's sidebar (`sidebar_width` in herdr's config,
# else herdr's default 26); CT_PANEL_WIDTH sets another width.
#
# Panels are found by their terminal title, which ct panel --live sets.
export PATH="$HOME/go/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
herdr="${HERDR_BIN_PATH:-herdr}"
title="code-tree panel"
config="${HERDR_CONFIG_PATH:-${XDG_CONFIG_HOME:-$HOME/.config}/herdr/config.toml}"
width="${CT_PANEL_WIDTH:-$(sed -n 's/^[[:space:]]*sidebar_width[[:space:]]*=[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$config" 2>/dev/null | head -1)}"
case "$width" in ''|*[!0-9]*) width=26 ;; esac
state="${HERDR_PLUGIN_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/herdr-ct}"
mkdir -p "$state"
on="$state/panel-on"

panes() { "$herdr" pane list 2>/dev/null | jq -c '.result.panes[]' 2>/dev/null; }

# tabs that run a Claude and have no panel, one "tab<TAB>rightmost pane" per line
missing() {
    panes | jq -rs --arg t "$title" '
        group_by(.tab_id)[]
        | select(any(.[]; .agent == "claude") and (any(.[]; .terminal_title == $t) | not))
        | .[0].tab_id' 2>/dev/null
}

# open a panel at the right of a tab: split its rightmost pane, then size it
open_in() {
    tab=$1
    layout=$("$herdr" pane layout --pane "$(panes | jq -r --arg tab "$tab" 'select(.tab_id == $tab) | .pane_id' | head -1)" 2>/dev/null)
    target=$(printf '%s' "$layout" | jq -r '.result.layout.panes | max_by(.rect.x + .rect.width) | .pane_id' 2>/dev/null)
    w=$(printf '%s' "$layout" | jq -r '.result.layout.panes | max_by(.rect.x + .rect.width) | .rect.width' 2>/dev/null)
    [ -n "$target" ] && [ "$target" != null ] || return 0
    cwd=$(panes | jq -r --arg p "$target" 'select(.pane_id == $p) | .foreground_cwd // .cwd // empty')
    before=$(panes | jq -r --arg tab "$tab" 'select(.tab_id == $tab) | .pane_id' | sort)
    "$herdr" plugin pane open --plugin andree37.ct --entrypoint panel --placement split \
        --direction right --target-pane "$target" ${cwd:+--cwd "$cwd"} --no-focus >/dev/null 2>&1 || return 0
    printf '%s\n' "$before" > "$state/.before"
    new=$(panes | jq -r --arg tab "$tab" 'select(.tab_id == $tab) | .pane_id' | sort | comm -13 "$state/.before" - | head -1)
    rm -f "$state/.before"
    [ -n "$new" ] || return 0
    # wait for ct to title it, so the next ensure sees this tab has a panel
    for _ in $(seq 20); do
        [ "$(panes | jq -r --arg p "$new" 'select(.pane_id == $p) | .terminal_title')" = "$title" ] && break
        sleep 0.2
    done
    fit_one "$new"
}

# fit_one PANE: resize a panel to exactly $width columns. herdr gives the
# split's ratio and width; its left side is round(width * ratio) columns, so
# the ratio for an exact panel width is known and one resize gets there (a
# second only if herdr rounds the other way). Never more: a panel that cannot
# be exact is left alone rather than jumping back and forth.
fit_one() {
    for _ in 1 2; do
        l=$("$herdr" pane layout --pane "$1" 2>/dev/null) || return 0
        read -r cur ratio span <<EOF
$(printf '%s' "$l" | jq -r --arg p "$1" '
    .result.layout as $L
    | ($L.panes[] | select(.pane_id == $p) | .rect) as $r
    | ([$L.splits[]? | select(.direction == "right" and .rect.x < $r.x
          and .rect.x + .rect.width == $r.x + $r.width
          and .rect.y <= $r.y and .rect.y + .rect.height >= $r.y + $r.height)]
       | min_by(.rect.width)) as $s
    | if $s == null then "" else "\($r.width) \($s.ratio) \($s.rect.width)" end' 2>/dev/null)
EOF
        [ -n "${span:-}" ] || return 0
        [ "$cur" -eq "$width" ] && return 0
        # the left side should be span - width columns: aim at the middle of that
        amount=$(awk -v r="$ratio" -v s="$span" -v w="$width" 'BEGIN {
            t = (s - w) / s; d = r - t; if (d < 0) d = -d; printf "%.6f", d }')
        if [ "$cur" -lt "$width" ]; then dir=left; else dir=right; fi
        "$herdr" pane resize --pane "$1" --direction "$dir" --amount "$amount" >/dev/null 2>&1 || return 0
    done
}

# a panel is beside something: once everything else in its tab is closed, it
# closes too
prune() {
    for p in $(panes | jq -rs --arg t "$title" '
        group_by(.tab_id)[] | select(all(.[]; .terminal_title == $t)) | .[].pane_id' 2>/dev/null); do
        "$herdr" pane close "$p" >/dev/null 2>&1
    done
}

fit() {
    for p in $(panes | jq -r --arg t "$title" 'select(.terminal_title == $t) | .pane_id'); do fit_one "$p"; done
}

ensure() {
    [ -f "$on" ] || return 0
    command -v ct >/dev/null 2>&1 || return 0
    only=""
    if [ -n "${HERDR_PLUGIN_EVENT_JSON:-}" ] && [ "${HERDR_PLUGIN_EVENT:-}" != startup ]; then
        pane=$(printf '%s' "$HERDR_PLUGIN_EVENT_JSON" | jq -r '[.. | .pane_id? // empty] | .[0] // empty' 2>/dev/null)
        only=$(panes | jq -r --arg p "$pane" 'select(.pane_id == $p) | .tab_id')
        [ -n "$only" ] || return 0
    fi
    for tab in $(missing); do
        [ -z "$only" ] || [ "$tab" = "$only" ] || continue
        open_in "$tab"
    done
}

# one at a time: startup and a burst of agent events would open two panels in a tab
# A lock older than a minute is from a run that was killed: taken over.
lock="$state/panel.lock"
got=""
# fit runs on every layout change, its own resizes included: when another run
# holds the lock, that run leaves the panels fitted.
tries=100; [ "${1:-}" = fit ] && tries=1
for _ in $(seq "$tries"); do
    if mkdir "$lock" 2>/dev/null; then got=1; break; fi
    [ -n "$(find "$lock" -maxdepth 0 -mmin +1 2>/dev/null)" ] && rmdir "$lock" 2>/dev/null
    sleep 0.1
done
[ -n "$got" ] || exit 0   # another run is still at it: it does the same work
trap 'rmdir "$lock" 2>/dev/null' EXIT
trap 'exit 1' INT TERM HUP

case "${1:-toggle}" in
toggle)
    ids=$(panes | jq -r --arg t "$title" 'select(.terminal_title == $t) | .pane_id')
    here=$(panes | jq -r --arg t "$title" --arg tab "${HERDR_TAB_ID:-}" 'select(.terminal_title == $t and .tab_id == $tab) | .pane_id')
    if [ -n "$here" ]; then
        rm -f "$on"
        for p in $ids; do "$herdr" pane close "$p" >/dev/null 2>&1; done
    else
        : > "$on"
        ensure
    fi ;;
ensure) prune; ensure; fit ;;
prune) prune ;;
fit) [ -f "$on" ] && fit ;;
esac
