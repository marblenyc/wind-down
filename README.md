# wind-down

A [Claude Code](https://claude.com/claude-code) skill that frees the memory and
CPU a session left behind — dev servers, `node` processes, file watchers,
background tasks — **without closing the session**. It scans, shows you exactly
what it found, and stops **only what you approve**, one process at a time.

Built for older, low-memory machines, useful anywhere a long session accumulates
stray processes.

---

## ⚠️ Read this first — safety & liability

wind-down **stops operating-system processes**. That is a real action with real
consequences.

- The scan is **read-only**. Nothing is ever stopped without your explicit,
  per-item approval — there is no automatic or bulk kill.
- **Stopping a process can lose unsaved work** in that process and can leave
  files or databases inconsistent if it was mid-write. Review each item before
  approving it.
- The tool excludes editors, browsers, terminals, system processes, and Claude
  Code itself, and re-verifies each process right before stopping it. These are
  safeguards, **not guarantees** — process identification is best-effort.
- Provided **"AS IS", with no warranty and no liability**. See
  **[DISCLAIMER.md](DISCLAIMER.md)** and **[LICENSE](LICENSE)**. By installing or
  running it you accept those terms. Use only on machines you are authorized to
  manage.

---

## What it does

1. **Harness-tracked first** — lists Claude Code background tasks and Browser
   preview servers, stopped through their own tools (never OS-killed).
2. **Read-only OS scan** — `scripts/scan.ps1` (Windows) or `scripts/scan.sh`
   (macOS/Linux) prints a JSON inventory of candidate processes: PID, command
   line, ports, RAM, and a confidence *tier* (`session-descendant` = spawned by
   this session; `dev-signature` = a known dev-server/watcher pattern for this
   repo or a listening port). Protected PIDs are marked "never touch."
3. **Shows you a table** and asks — via a confirmation prompt — which items to
   stop. Nothing is stopped until you choose.
4. **Stops only what you approved** — graceful stop first, force only for
   survivors, with a PID-reuse guard before each one.
5. **Re-scans and reports** — what stopped, how much memory was freed, what was
   skipped, and anything that respawned.

If the scan finds nothing, it says so and stops. An empty result is a good
result.

## Install

Copy the skill into your Claude Code config directory:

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

Then, in a Claude Code session, run `/wind-down` (optionally with a focus, e.g.
`/wind-down just the port 3000 server`) or simply say *"wind down this session."*

## What's in this repo

| Path | Purpose |
|------|---------|
| `SKILL.md` | The skill definition and procedure Claude follows. |
| `commands/wind-down.md` | The `/wind-down` slash command. |
| `scripts/scan.ps1` | Read-only process/port inventory (Windows). |
| `scripts/scan.sh` | Read-only process/port inventory (macOS/Linux). |
| `DISCLAIMER.md` | Safety notice and liability terms. |
| `LICENSE` | MIT. |

## Requirements

- Claude Code (the skill is invoked from a session).
- Windows: PowerShell 5+ or `pwsh`. macOS/Linux: `sh`, plus standard tools
  (`ps`, `ss`/`lsof`).

## Not affiliated

Independent community tool. Not an official product of, and not endorsed by,
Anthropic. Names are the property of their respective owners.

## License

[MIT](LICENSE) © 2026 Northline Office
