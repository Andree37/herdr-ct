#!/bin/sh
# The pane itself: ct see (the conversation graph), or a short note on what is missing.
# CT_SEE_SESSION / CT_SEE_AT: set by `ct panel` when it opens this pane as a popup
# on one prompt (Enter on a prompt in the code-tree panel).
export PATH="$HOME/go/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v ct >/dev/null 2>&1; then
    echo "ct is not installed:"
    echo "  go install github.com/Andree37/code-tree/cmd/ct@latest"
elif ct see ${CT_SEE_SESSION:+--session "$CT_SEE_SESSION"} ${CT_SEE_AT:+--at "$CT_SEE_AT"}; then
    exit 0
fi
printf '\npress enter to close '
read -r _
