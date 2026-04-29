#!/usr/bin/env bash
# ClaudeBar end-to-end smoke test.
#
# WARNING: This script has real side effects on this machine:
#   - Copies ClaudeBar.app to /Applications/ (replaces existing)
#   - Installs ~/.claudebar/bin/cb-hook
#   - Writes hook entries into ~/.claude/settings.json (merged, non-destructive
#     for other keys but previous claudebar entries will be refreshed)
#   - Launches the app (menubar)
#
# Run only when you want a real install.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "==> 1/6 build"
make

echo "==> 2/6 install"
make install

echo "==> 3/6 launch app"
open "/Applications/ClaudeBar.app"
sleep 3

echo "==> 4/6 verify socket exists"
if [ ! -S "$HOME/.claudebar/run/app.sock" ]; then
    echo "FAIL: socket $HOME/.claudebar/run/app.sock missing"
    exit 1
fi
echo "    socket ok"

echo "==> 5/6 send synthetic SessionStart via cb-hook"
hook_exit=0
echo '{"hook_type":"SessionStart","session_id":"smoke-test","cli_source":"claude"}' \
    | "$HOME/.claudebar/bin/cb-hook" --source claude || hook_exit=$?
echo "    cb-hook exit: $hook_exit"
if [ "$hook_exit" -ne 0 ]; then
    echo "FAIL: cb-hook returned non-zero for SessionStart (should allow)"
    exit 1
fi

echo "==> 6/6 check log + hooks configuration"
sleep 1
if ! grep -q "SessionStart" "$HOME/Library/Logs/ClaudeBar/app.log"; then
    echo "FAIL: SessionStart event not logged in ~/Library/Logs/ClaudeBar/app.log"
    echo "    (last 20 lines follow)"
    tail -n 20 "$HOME/Library/Logs/ClaudeBar/app.log" 2>/dev/null || echo "    (log file missing)"
    exit 1
fi
echo "    log ok"

if ! grep -q "__claudebar_managed" "$HOME/.claude/settings.json"; then
    echo "FAIL: managed hook marker not found in ~/.claude/settings.json"
    exit 1
fi
echo "    hooks installed"

echo
echo "SMOKE TEST PASSED"
echo
echo "Manual verification still recommended:"
echo "  1. Open a Claude Code session; run a tool (e.g. 'ls')."
echo "  2. An approval window should appear."
echo "  3. Click Allow — the tool should execute."
echo "  4. Repeat and click Deny — the tool should be blocked."
echo "  5. Check the menu bar icon for session count and Claude Max usage."
