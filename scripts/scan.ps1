# wind-down scan (Windows) — read-only inventory of leftover session processes.
# Emits one JSON object on stdout. Never kills anything. Exit 0 even when empty.
# Usage: pwsh -File scan.ps1 [-Roots "C:\path\to\repo","C:\path\to\scratchpad"]
param([string[]]$Roots = @())

$ErrorActionPreference = 'SilentlyContinue'

$all = Get-CimInstance Win32_Process |
    Select-Object ProcessId, ParentProcessId, Name, CommandLine, WorkingSetSize, CreationDate

$byId = @{}
$kids = @{}
foreach ($p in $all) {
    $id = [int]$p.ProcessId
    $byId[$id] = $p
    $pp = [int]$p.ParentProcessId
    if (-not $kids.ContainsKey($pp)) { $kids[$pp] = New-Object System.Collections.Generic.List[int] }
    $kids[$pp].Add($id)
}

# --- protected ancestry chain: this script -> shell -> claude -> terminal -> ...
$chain = New-Object System.Collections.Generic.List[int]
$cur = [int]$PID
while ($cur -gt 0 -and $byId.ContainsKey($cur) -and -not $chain.Contains($cur)) {
    $chain.Add($cur)
    $cur = [int]$byId[$cur].ParentProcessId
}

# --- session root = nearest ancestor that looks like Claude Code.
# Skip the scan's own shell (index 0): its command line can mention "claude"
# via the scratchpad path passed in -Roots.
$sessionRoot = $null
for ($i = 1; $i -lt $chain.Count; $i++) {
    $pr = $byId[$chain[$i]]
    if ("$($pr.Name) $($pr.CommandLine)" -match '(?i)claude') { $sessionRoot = $chain[$i]; break }
}

function Get-Subtree([int]$root, [hashtable]$kids) {
    $seen = @{}
    $queue = New-Object System.Collections.Generic.Queue[int]
    $queue.Enqueue($root)
    while ($queue.Count -gt 0) {
        $n = $queue.Dequeue()
        if ($seen.ContainsKey($n)) { continue }
        $seen[$n] = $true
        if ($kids.ContainsKey($n)) { foreach ($c in $kids[$n]) { $queue.Enqueue($c) } }
    }
    return $seen
}

# scan's own subtree (this shell and below) is never a candidate
$scanTree = Get-Subtree ([int]$PID) $kids
$descend = @{}
if ($null -ne $sessionRoot) { $descend = Get-Subtree ([int]$sessionRoot) $kids }

# --- listening TCP ports by owning PID
$portsBy = @{}
foreach ($c in (Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue)) {
    $op = [int]$c.OwningProcess
    if (-not $portsBy.ContainsKey($op)) { $portsBy[$op] = New-Object System.Collections.Generic.List[int] }
    if (-not $portsBy[$op].Contains([int]$c.LocalPort)) { $portsBy[$op].Add([int]$c.LocalPort) }
}

$sigRe   = '(?i)\b(node|deno|bun|wrangler|n8n|vite|nodemon|serve)\b|python[\d.]*\s+-m\s+http\.server|next\s+dev|webpack|esbuild.*--watch|tsc.*--watch'
$denyRe  = '(?i)^(explorer|WindowsTerminal|Code|devenv|idea64|idea|conhost|OpenConsole|svchost|csrss|winlogon|services|lsass|dwm|sihost|RuntimeBroker|SearchHost|ssh|sshd|tmux)(\.exe)?$'
$browsRe = '(?i)^(chrome|msedge|firefox|brave)(\.exe)?$'
$shellRe = '(?i)^(bash|sh|zsh|pwsh|powershell|cmd)(\.exe)?$'

$candidates = @()
foreach ($p in $all) {
    $id = [int]$p.ProcessId
    if ($id -le 4) { continue }
    if ($chain.Contains($id)) { continue }
    if ($scanTree.ContainsKey($id)) { continue }

    $name = "$($p.Name)"
    $cmd  = "$($p.CommandLine)"
    $isDesc = $descend.ContainsKey($id)

    # hard denylist — match the claude executable/CLI, not mere paths that
    # contain a "claude" directory (e.g. the session scratchpad under Temp\claude\)
    if ($name -match '(?i)^claude') { continue }
    if ($cmd -match '(?i)claude-code|@anthropic-ai|[\\/]claude(\.exe|\.cmd|\.ps1|\.js|\.mjs)?["'']?(\s|$)') { continue }
    # session plumbing: MCP servers and harness tool shells are not cleanup targets
    if ($cmd -match '(?i)shell-snapshots|modelcontextprotocol|--host=claude|(^|[^a-z0-9])mcp([^a-z0-9]|$)') { continue }
    if ($name -match $denyRe) { continue }
    if ($name -match $browsRe) {
        if (-not ($isDesc -and $cmd -match '--headless')) { continue }
    }
    # harness tool shells: bare shells hanging directly off the claude process
    if ($isDesc -and $name -match $shellRe -and [int]$p.ParentProcessId -eq $sessionRoot -and $cmd -notmatch $sigRe) { continue }

    $ports = @()
    if ($portsBy.ContainsKey($id)) { $ports = @($portsBy[$id] | Sort-Object) }
    $hasSig  = ($cmd -match $sigRe) -or ($name -match $sigRe)
    $inRoots = $false
    foreach ($r in $Roots) { if ($r -and $cmd -like "*$r*") { $inRoots = $true; break } }

    $tier = $null
    $signals = @()
    if ($isDesc) {
        $tier = 'session-descendant'
        $signals += 'descendant-of-session'
    }
    elseif ($hasSig -and ($inRoots -or $ports.Count -gt 0)) {
        # a non-descendant shell may be another live session's tool shell:
        # only surface it if it actually holds a listening port
        if ($name -match $shellRe -and $ports.Count -eq 0) { continue }
        $tier = 'dev-signature'
    }
    if ($null -eq $tier) { continue }

    if ($hasSig)  { $signals += ('sig:' + $name.ToLower().Replace('.exe','')) }
    if ($inRoots) { $signals += 'in-root-path' }
    foreach ($pt in $ports) { $signals += "listening:$pt" }

    $short = $name -replace '(?i)\.exe$', ''
    $labelCmd = if ($cmd) { ($cmd -replace '^.*[\\/]', '' ) } else { $short }
    if ($labelCmd.Length -gt 40) { $labelCmd = $labelCmd.Substring(0, 40) + '…' }
    $label = if ($ports.Count -gt 0) { "$short :$($ports[0])" } else { $short }

    $started = $null
    if ($p.CreationDate) { $started = $p.CreationDate.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }

    $candidates += [pscustomobject]@{
        pid        = $id
        ppid       = [int]$p.ParentProcessId
        name       = $name
        cmdline    = if ($cmd.Length -gt 300) { $cmd.Substring(0, 300) + '…' } else { $cmd }
        ports      = $ports
        rss_mb     = [math]::Round($p.WorkingSetSize / 1MB, 1)
        started_at = $started
        tier       = $tier
        signals    = $signals
        label      = $label
    }
}

$ordered = @($candidates | Sort-Object @{e = { if ($_.tier -eq 'session-descendant') { 0 } else { 1 } }}, @{e = 'rss_mb'; Descending = $true })

$out = [pscustomobject]@{
    platform         = 'windows'
    scanned_at       = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    session_root_pid = $sessionRoot
    protected_pids   = @($chain)
    candidates       = $ordered
}
$out | ConvertTo-Json -Depth 5
exit 0
