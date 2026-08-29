---
description: Scan for leftover session processes/servers and stop only what you approve (invokes the wind-down skill)
argument-hint: [optional focus, e.g. "just the port 3000 server" or "everything node"]
allowed-tools: Skill, Bash, PowerShell, AskUserQuestion, TaskStop
---

Invoke the **wind-down** skill.

- If the Skill tool is available, call `Skill` with skill name `wind-down` and follow its instructions.
- Otherwise follow `~/.claude/skills/wind-down/SKILL.md` directly: harness-tracked
  background tasks and preview servers first, then run the platform scan script from its
  `scripts/` directory (scan.ps1 on Windows, scan.sh on macOS/Linux, passing the repo root
  and session scratchpad as roots), present the inventory, confirm with AskUserQuestion,
  stop only approved items (graceful, then force; PID-reuse guard before each kill),
  re-scan and report memory freed.

Never kill Claude Code itself, its ancestor shells, editors, browsers, or anything the
user did not approve. If the scan finds nothing, say so and stop.

Focus:
$ARGUMENTS
