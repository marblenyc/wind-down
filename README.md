# wind-down

**Reclaim the memory a long Claude Code session leaves behind — without closing
the session.**

A big session is productive precisely because it accumulates: dev servers you
spun up, `node` processes, file watchers, background tasks, a preview or two. By
the time the work ships, half of them are still running — quietly holding
gigabytes you can't see and won't get back until you kill the window and lose
all your context with it.

`wind-down` gives you the other option. Say *"wind down"* and it finds what's
still running, shows you exactly what it found, and stops **only what you
approve** — one process at a time. Your session, your history, your place in the
work all stay open. You just get your machine back.

Built for heavy AI users on older or low-memory machines, where a single stray
watcher is the difference between fast and crawling. Useful anywhere a long
session outlives its processes.

---

## ⚠️ Read this first — safety & liability

`wind-down` **stops operating-system processes**. That is a real action with
real consequences.

- The scan is **read-only**. Nothing is ever stopped without your explicit,
  per-item approval — there is no automatic or bulk kill.
- **Stopping a process can lose unsaved work** in that process and can leave
  files or databases inconsistent if it was mid-write. Review each item before
  approving it.
- It excludes editors, browsers, terminals, system processes, and Claude Code
  itself, and re-verifies each process right before stopping it. These are
  safeguards, **not guarantees** — process identification is best-effort.
- Provided **"AS IS", with no warranty and no liability**. See
  **[DISCLAIMER.md](DISCLAIMER.md)** and **[LICENSE](LICENSE)**. By installing or
  running it you accept those terms. Use only on machines you are authorized to
  manage.

---

## How it works

1. **Harness-tracked first** — lists the background tasks and preview servers
   Claude Code already knows about, and stops those through their own tools
   (never OS-killed).
2. **Read-only scan** — `scripts/scan.ps1` (Windows) or `scripts/scan.sh`
   (macOS/Linux) inventories candidate processes: PID, command line, ports, RAM,
   and a confidence *tier* —
   - `session-descendant` — spawned by this session (high confidence it's yours).
   - `dev-signature` — a known dev-server / watcher pattern for this repo, or a
     process holding a listening port (likely leftover, maybe from earlier).
3. **You see a table and decide.** Label, PID, port, RAM, command line — then a
   confirmation prompt. Nothing stops until you choose. A "stop all" shortcut is
   there when you want it; so is "stop none."
4. **It stops only what you approved** — graceful first, force only for the ones
   that refuse, with a PID-reuse guard immediately before each one.
5. **It re-scans and reports** — what stopped, roughly how much memory came back,
   what was skipped, and anything that respawned (a sign a supervisor is
   restarting it — it'll offer to stop the parent instead, with your approval).

Find nothing? It says so and stops. An empty result is a good result.

## Install

**macOS / Linux**
```bash
mkdir -p ~/.claude/skills/wind-down ~/.claude/commands
cp -r SKILL.md scripts ~/.claude/skills/wind-down/
cp commands/wind-down.md ~/.claude/commands/wind-down.md
```

**Windows (PowerShell)**
```powershell
New-Item -ItemType Directory -Force "$HOME\.claude\skills\wind-down" | Out-Null
New-Item -ItemType Directory -Force "$HOME\.claude\commands" | Out-Null
Copy-Item SKILL.md, scripts -Destination "$HOME\.claude\skills\wind-down\" -Recurse -Force
Copy-Item commands\wind-down.md -Destination "$HOME\.claude\commands\wind-down.md" -Force
```

Then, in any Claude Code session:

```
/wind-down
```

or just say **"wind down this session."** Add a focus if you want to narrow it —
`/wind-down just the port 3000 server` or `/wind-down everything node`.

## What's in this repo

| Path | Purpose |
|------|---------|
| `SKILL.md` | The skill definition and the procedure Claude follows. |
| `commands/wind-down.md` | The `/wind-down` slash command. |
| `scripts/scan.ps1` | Read-only process/port inventory (Windows). |
| `scripts/scan.sh` | Read-only process/port inventory (macOS/Linux). |
| `DISCLAIMER.md` | Safety notice and liability terms. |
| `LICENSE` | MIT. |

## Requirements

- [Claude Code](https://claude.com/claude-code) — the skill runs inside a session.
- **Windows:** PowerShell 5+ or `pwsh`.
- **macOS / Linux:** `sh` and standard tools (`ps`, `ss`/`lsof`).

## Not affiliated

An independent community tool. Not an official product of, and not endorsed by,
Anthropic. Names are the property of their respective owners.

## License

[MIT](LICENSE) © 2026 Northline Office
