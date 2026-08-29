# Disclaimer & Safety Notice

**wind-down** is a tool that stops operating-system processes. Read this before
installing or running it.

## No warranty, no liability

This software is provided **"AS IS", without warranty of any kind**, express or
implied. To the maximum extent permitted by applicable law, the authors and
copyright holders are **not liable** for any claim, damage, data loss, service
interruption, or other liability arising from the use of, or inability to use,
this software. See [LICENSE](LICENSE) for the full terms. By installing or
running wind-down you accept those terms.

## What this tool does

- The **scan scripts** (`scripts/scan.ps1`, `scripts/scan.sh`) are strictly
  **read-only**. They inspect running processes and listening ports and print a
  JSON inventory. They do not stop, kill, modify, or delete anything.
- **Stopping a process happens only after you approve it.** The workflow
  presents what it found and waits for your explicit selection before any
  process is stopped. Nothing is stopped automatically or in bulk.

## What you are responsible for

Stopping a process is a real system action with real consequences. Even with
per-item confirmation:

- **Stopping a process can lose unsaved work** in that process, and can leave
  files, caches, or databases in an inconsistent state if the process was
  mid-write.
- **You are responsible for what you approve.** Review each listed item — its
  name, command line, and port — before selecting it. When unsure, don't stop it.
- The tool tries to **exclude** editors, browsers, terminals, SSH/tmux, system
  processes, and the Claude Code session itself, and re-checks each process
  immediately before stopping it (PID-reuse guard). These are safeguards, **not
  guarantees**. Process identification is best-effort and can be wrong on any
  given system.
- Run it only against machines and processes **you are authorized to manage**.

## Not affiliated

This is an independent, community tool. It is not an official product of, and is
not endorsed by, Anthropic or any other company whose software it may interact
with. "Claude Code" and other names are the property of their respective owners.

If you do not accept these terms, do not install or use this software.
