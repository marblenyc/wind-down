#!/bin/sh
# wind-down scan (POSIX) — read-only inventory of leftover session processes.
# Emits one JSON object on stdout. Never kills anything. Exit 0 even when empty.
# Usage: sh scan.sh [rootpath ...]   (e.g. repo root, session scratchpad)

SELF=$$

ROOTS=""
for r in "$@"; do
  [ -n "$r" ] && ROOTS="${ROOTS}${ROOTS:+|}$r"
done

PS_C=$(ps -eo pid=,ppid=,rss=,etime=,comm= 2>/dev/null)
PS_A=$(ps -eo pid=,args= 2>/dev/null)

PORTS=""
if command -v lsof >/dev/null 2>&1; then
  PORTS=$(lsof -nP -iTCP -sTCP:LISTEN -Fpn 2>/dev/null | awk '
    /^p/ { pid = substr($0, 2) }
    /^n/ { n = $0; sub(/.*:/, "", n); if (n ~ /^[0-9]+$/ && pid != "") print pid, n }')
elif command -v ss >/dev/null 2>&1; then
  PORTS=$(ss -tlnp 2>/dev/null | awk 'NR > 1 {
    port = $4; sub(/.*:/, "", port)
    if (port ~ /^[0-9]+$/ && match($0, /pid=[0-9]+/))
      print substr($0, RSTART + 4, RLENGTH - 4), port }')
fi

{
  printf '%s\n' "$PS_C" | sed 's/^[[:space:]]*/C /'
  printf '%s\n' "$PS_A" | sed 's/^[[:space:]]*/A /'
  [ -n "$PORTS" ] && printf '%s\n' "$PORTS" | sed 's/^/L /'
} | awk -v self="$SELF" -v roots="$ROOTS" '
function jesc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/[^ -~]/, " ", s); return s }
function subtree(rootp, mark,   q, h, t, n, k, kn, i) {
  h = 1; t = 1; q[t++] = rootp
  while (h < t) {
    n = q[h++]
    if (n in mark) continue
    mark[n] = 1
    if (n in kids) {
      kn = split(kids[n], k, " ")
      for (i = 1; i <= kn; i++) q[t++] = k[i]
    }
  }
}
$1 == "C" {
  pid = $2 + 0; ppidOf[pid] = $3 + 0; rss[pid] = $4 + 0; elapsed[pid] = $5
  nm = ""; for (i = 6; i <= NF; i++) nm = nm (nm == "" ? "" : " ") $i
  name[pid] = nm; known[pid] = 1
  kids[$3 + 0] = kids[$3 + 0] " " pid
  next
}
$1 == "A" {
  pid = $2 + 0
  a = $0; sub(/^A[ ]+[0-9]+[ ]?/, "", a)
  args[pid] = a
  next
}
$1 == "L" {
  pid = $2 + 0
  if (index(" " plist[pid] " ", " " $3 " ") == 0) plist[pid] = plist[pid] (plist[pid] == "" ? "" : " ") $3
  next
}
END {
  sigre  = "(^|[ /])(node|deno|bun|wrangler|n8n|vite|nodemon|serve)( |$)|python[0-9.]* -m http\\.server|next dev|webpack|esbuild .*--watch|tsc .*--watch"
  denyre = "^(launchd|systemd|systemd-.*|init|kthreadd|finder|dock|windowserver|loginwindow|xorg|sshd|ssh|tmux|screen|terminal|iterm2?|explorer|conhost|code|code helper.*|electron|idea.*|devenv)$"
  browre = "chrome|chromium|msedge|edge|firefox|brave|safari"
  shellre = "^(bash|sh|dash|zsh|ksh|fish|pwsh|powershell|cmd)$"

  # protected ancestry chain from this scan upward
  nc = 0; c = self
  while (c > 0 && (c in known) && !(c in chainSet)) {
    chainSet[c] = 1; chainOrder[++nc] = c; c = ppidOf[c]
  }
  # Skip the scan shell itself (index 1): its args can mention "claude" via a
  # scratchpad root path argument.
  root = ""
  for (i = 2; i <= nc; i++) {
    p = chainOrder[i]
    if (tolower(name[p] " " args[p]) ~ /claude/) { root = p; break }
  }
  subtree(self, scanTree)
  if (root != "") subtree(root, desc)

  nr = split(roots, rootArr, "|")

  n1 = 0; n2 = 0
  for (pid in known) {
    pid = pid + 0
    if (pid <= 4) continue
    if (pid in chainSet) continue
    if (pid in scanTree) continue
    a = args[pid]; ln = tolower(name[pid]); la = tolower(a)
    if (a ~ /^\[.*\]$/) continue
    # deny the claude executable/CLI, not mere paths containing a claude dir
    if (ln ~ /^claude/) continue
    if (la ~ /claude-code|@anthropic-ai/ || la ~ /(^|[\/ ])claude(\.exe|\.cmd|\.js|\.mjs)?( |$)/) continue
    # session plumbing: MCP servers and harness tool shells are not cleanup targets
    if (la ~ /shell-snapshots|modelcontextprotocol|--host=claude/) continue
    if (la ~ /(^|[^a-z0-9])mcp([^a-z0-9]|$)/) continue
    if (ln ~ denyre) continue
    isdesc = (pid in desc) ? 1 : 0
    if (ln ~ browre && !(isdesc && la ~ /--headless/)) continue
    hassig = (la ~ sigre || ln ~ sigre) ? 1 : 0
    if (isdesc && ln ~ shellre && ppidOf[pid] == root && !hassig) continue
    inroot = 0
    for (i = 1; i <= nr; i++) if (rootArr[i] != "" && index(a, rootArr[i]) > 0) { inroot = 1; break }
    hasport = (plist[pid] != "") ? 1 : 0
    tier = ""
    if (isdesc) tier = "session-descendant"
    else if (hassig && (inroot || hasport)) {
      # a non-descendant shell may be another live session tool shell:
      # only surface it if it actually holds a listening port
      if (ln ~ shellre && !hasport) continue
      tier = "dev-signature"
    }
    if (tier == "") continue
    if (tier == "session-descendant") sel1[++n1] = pid; else sel2[++n2] = pid
    tierOf[pid] = tier
  }

  # naive rss-desc sort within each tier
  for (i = 1; i <= n1; i++) for (j = i + 1; j <= n1; j++)
    if (rss[sel1[j]] > rss[sel1[i]]) { t = sel1[i]; sel1[i] = sel1[j]; sel1[j] = t }
  for (i = 1; i <= n2; i++) for (j = i + 1; j <= n2; j++)
    if (rss[sel2[j]] > rss[sel2[i]]) { t = sel2[i]; sel2[i] = sel2[j]; sel2[j] = t }

  printf "{\n  \"platform\": \"posix\",\n"
  printf "  \"session_root_pid\": %s,\n", (root == "" ? "null" : root)
  printf "  \"protected_pids\": ["
  for (i = 1; i <= nc; i++) printf "%s%s", (i > 1 ? ", " : ""), chainOrder[i]
  printf "],\n  \"candidates\": ["
  first = 1
  for (pass = 1; pass <= 2; pass++) {
    np = (pass == 1) ? n1 : n2
    for (i = 1; i <= np; i++) {
      pid = (pass == 1) ? sel1[i] : sel2[i]
      a = args[pid]; if (length(a) > 300) a = substr(a, 1, 300)
      short = name[pid]; sub(/.*\//, "", short)
      pn = split(plist[pid], parr, " ")
      lbl = short; if (pn > 0) lbl = short " :" parr[1]
      sigs = "\"" (tierOf[pid] == "session-descendant" ? "descendant-of-session" : "sig:" jesc(tolower(short))) "\""
      for (j = 1; j <= pn; j++) sigs = sigs ", \"listening:" parr[j] "\""
      if (!first) printf ","
      first = 0
      printf "\n    { \"pid\": %d, \"ppid\": %d, \"name\": \"%s\", \"cmdline\": \"%s\", \"ports\": [", pid, ppidOf[pid], jesc(name[pid]), jesc(a)
      for (j = 1; j <= pn; j++) printf "%s%s", (j > 1 ? ", " : ""), parr[j]
      printf "], \"rss_mb\": %.1f, \"started_at\": null, \"elapsed\": \"%s\", \"tier\": \"%s\", \"signals\": [%s], \"label\": \"%s\" }", rss[pid] / 1024, jesc(elapsed[pid]), tierOf[pid], sigs, jesc(lbl)
    }
  }
  printf "\n  ]\n}\n"
}'
exit 0
