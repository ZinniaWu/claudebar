# ClaudeBar

Personal macOS menubar app for Claude Code: permission approvals, terminal jumping, Max usage display.

## Build

    make

Output: `dist/ClaudeBar.app`

## Install

    make install

Copies `ClaudeBar.app` to `/Applications/` and `cb-hook` to `~/.claudebar/bin/`, then writes hooks to `~/.claude/settings.json`.

## Dev

    make test

MIT License.
