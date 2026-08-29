---
name: wind-down
description: >-
  Free the memory and CPU a Claude Code session left behind — dev servers,
  node processes, watchers, background tasks — without closing the session.
  Always lists what it found and asks before stopping anything. Use when the
  user says wind down, session cleanup, clean up this window/session, free
  memory, kill the dev servers, stop leftover processes, or asks what's still
  running after a task or shippable is complete.
---

# Wind-Down

Scan for processes and servers still consuming memory/CPU after the session's
work is done, show the user exactly what was found, and stop **only what they
approve**. The session itself stays open. Built for older low-memory machines,
useful everywhere.

## When this fires

"Wind down", "/wind-down", "clean up this session/window", "free up memory",
"what's still running?", "kill the dev servers", or after delivering a
shippable when the user asks to release resources. Not for closing the session
itself, deleting files, or git cleanup — processes and servers only.

## Procedure

1. **Harness-managed first.** Enumerate anything the harness already tracks:
   background Bash tasks (stoppable via `TaskStop`) and Browser-pane preview
   servers (`preview_list` / `preview_stop`). These are stopped through their
   own tools, never OS-killed. Note their PIDs if visible so step 3 can dedupe.
2. **Run the platform scan.** The scripts live in the `scripts/` directory next
   to this SKILL.md (installed: `~/.claude/skills/wind-down/scripts/`).
   - Windows: `powershell/pwsh -File <dir>/scripts/scan.ps1 -Roots "<repo root>","<session scratchpad dir>"`
   - macOS/Linux: `sh <dir>/scripts/scan.sh "<repo root>" "<session scratchpad dir>"`
   Pass the current repo root (or cwd) and the session scratchpad path as
   roots. The script is read-only and prints one JSON inventory:
   `candidates[]` with `pid, ppid, name, cmdline, ports, rss_mb, tier,
   signals, label`, plus `protected_pids` (never touch these). Tiers:
   `session-descendant` = spawned under this session (high confidence);
   `dev-signature` = a known dev-server/watcher pattern tied to this repo or a
   listening port (likely leftover, possibly from an earlier session).
3. **Merge and render.** Dedupe harness items against OS candidates by PID.
   If nothing was found anywhere, say "nothing to clean" and stop. Otherwise
   show a table: label, PID, port(s), RAM (MB), tier, trimmed command line.
4. **Ask before stopping anything.** Use AskUserQuestion:
   - 1–3 items: one multiSelect question — one option per item (label = name +
     port; description = cmdline + RAM + tier) plus a "Stop all listed" option.
   - 4+ items: triage first — "Stop all N" / "Let me pick" / "Stop none". If
     picking, follow up with multiSelect questions, 4 items per question
     (session-descendant items first), looping past 16 as needed.
5. **Stop only approved items.**
   - Harness items: `TaskStop` / `preview_stop`.
   - OS items, one visible command per PID — never a bulk kill:
     - **PID-reuse guard:** immediately before each kill, re-read that PID's
       name/cmdline (`Get-Process -Id` / `ps -p`). If it no longer matches the
       inventory or is already gone, skip it and note that.
     - Graceful first: `Stop-Process -Id <pid>` (Windows) / `kill <pid>`
       (POSIX). Wait ~3 seconds, then force only survivors:
       `Stop-Process -Id <pid> -Force` / `kill -9 <pid>`.
     - Access denied → report it; never elevate.
6. **Verify and report.** Re-run the scan. Report: what was stopped, memory
   freed (sum of pre-kill `rss_mb` of confirmed-dead PIDs), anything skipped,
   survived, or respawned (a respawn means a supervisor/watcher is restarting
   it — offer to stop the parent instead, again with confirmation).

## Never touch

- Anything in `protected_pids` or not in the user-approved list. When in
  doubt, list — don't kill.
- Claude Code itself, its ancestor shells/terminals, harness tool shells.
- Editors/IDEs, explorer/Finder, browsers (unless headless AND spawned by this
  session), ssh/tmux/screen, system processes. The scan script already
  excludes these; do not hand-add targets it didn't emit unless the user
  explicitly names one.

## Scaling

- Huge lists (>16): triage question first; offer sensible groups ("all
  fixture hosts", "everything on ports 3000–4999") before per-item picking.
- A user focus argument (e.g. "just the port 3000 server") filters the
  rendered list, but the full scan still runs so the report can mention what
  else was left running.
- Empty scan is a valid, good result — report it plainly.

## Return

One-line summary: `N stopped, ~X MB freed, M skipped/left running`, followed
by the per-item outcomes and anything that needs the user's attention.

---
Install: copy this directory to `~/.claude/skills/wind-down/` and
`commands/wind-down.md` to `~/.claude/commands/wind-down.md`.
