#!/bin/sh
# A file's history, opened from the code-tree panel's file list. CT_FILE is
# relative to the session's repo (the pane's folder) or absolute. In the file's
# own git repo: lazygit filtered to it, else git log with its patches; a file
# outside any repo is shown as it is.
export PATH="$HOME/go/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
f="${CT_FILE:-}"
[ -n "$f" ] || { echo "no file"; sleep 2; exit 1; }
case "$f" in
/*) ;;
*) f="$PWD/$f" ;;
esac
dir=$(dirname "$f")
# the real folder (git gives its top level without symlinks, like /private/tmp)
[ -d "$dir" ] && dir=$(cd "$dir" && pwd -P) && f="$dir/$(basename "$f")"
if [ -d "$dir" ] && root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null); then
    cd "$root" || exit 1
    rel=${f#"$root"/}
    if command -v lazygit >/dev/null 2>&1; then
        exec lazygit --filter "$rel"
    fi
    git log --follow -p --color=always -- "$rel" | less -R
elif [ -f "$f" ]; then
    less "$f"
else
    printf '%s\nis gone, and was not in a git repo.\n\npress enter to close ' "$f"
    read -r _
fi
