#!/bin/bash
# Dev Orchestrator Status Dashboard v1
# Real-time view of sprints, agents, projects, and ideas
#
# Usage: ./status.sh [--watch]
#   --watch: auto-refresh every 30s

set -euo pipefail

# ── Config ────────────────────────────────────────────
AGENT_DIR="${HOME}/.claude/agents"
IDEAS_DIR="${HOME}/ideas"

# ── Colors & Drawing ─────────────────────────────────
BOLD='\033[1m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BLUE='\033[0;34m'
DIM='\033[2m'
RESET='\033[0m'
BG_GREEN='\033[42;30m'
BG_YELLOW='\033[43;30m'
BG_RED='\033[41;37m'
BG_BLUE='\033[44;37m'
BG_MAGENTA='\033[45;37m'

# ── Helpers ───────────────────────────────────────────
clear_screen() { printf '\033[2J\033[H'; }

hr() {
  local width=${1:-70}
  printf "${DIM}"
  printf '%*s' "$width" '' | tr ' ' '─'
  printf "${RESET}\n"
}

section() {
  local title="$1"
  echo ""
  printf "  ${BOLD}${CYAN}▐ ${title}${RESET}\n"
  hr 70
}

badge() {
  local color="$1" text="$2"
  printf "${color} ${text} ${RESET}"
}

# ── Header ────────────────────────────────────────────
draw_header() {
  printf "\n"
  printf "  ${BOLD}┌────────────────────────────────────────────────────────────────┐${RESET}\n"
  printf "  ${BOLD}│  ${MAGENTA}◆${RESET}${BOLD}  Dev Orchestrator Dashboard              ${DIM}%s${RESET}${BOLD}  │${RESET}\n" "$(date '+%Y-%m-%d %H:%M:%S')"
  printf "  ${BOLD}└────────────────────────────────────────────────────────────────┘${RESET}\n"
}

# ── Active Projects (curated list) ────────────────────
ACTIVE_PROJECTS=(
  "tquick/dnd-tools"
  "tquick/meeting-scribe"
  "tquick/wasteland-infra"
  "tquick/wasteland-orchestrator"
)

# ── Active Sprints ────────────────────────────────────
show_sprints() {
  section "ACTIVE SPRINT"

  python3 << 'PYEOF'
import json, subprocess, sys

BOLD = '\033[1m'
GREEN = '\033[0;32m'
YELLOW = '\033[0;33m'
RED = '\033[0;31m'
CYAN = '\033[0;36m'
DIM = '\033[2m'
RESET = '\033[0m'

ACTIVE_REPOS = [
    "tquick/dnd-tools",
    "tquick/meeting-scribe",
    "tquick/wasteland-infra",
    "tquick/wasteland-orchestrator",
]

def gh_issues(repo, state="open", label=""):
    try:
        cmd = ['gh', 'issue', 'list', '-R', repo, '--state', state, '--json', 'number,title,labels,state', '--limit', '50']
        if label:
            cmd.extend(['--label', label])
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
        return json.loads(r.stdout) if r.stdout.strip() else []
    except:
        return []

# Collect in-sprint issues across active repos
sprint_issues = []
for repo in ACTIVE_REPOS:
    issues = gh_issues(repo, "open", "in-sprint")
    if not isinstance(issues, list):
        continue
    for issue in issues:
        labels = [l['name'] for l in issue.get('labels', [])]
        sprint_issues.append({
            'repo': repo.split('/')[1],
            'number': issue['number'],
            'title': issue['title'],
            'labels': labels,
            'state': issue['state'],
        })

if not sprint_issues:
    print(f'  {DIM}No active sprint (tag issues with "in-sprint"){RESET}')
    sys.exit(0)

# Also count closed in-sprint (for progress)
closed_count = 0
for repo in ACTIVE_REPOS:
    closed = gh_issues(repo, "closed", "in-sprint")
    if isinstance(closed, list):
        closed_count += len(closed)

total = len(sprint_issues) + closed_count
pct = (closed_count / total * 100) if total > 0 else 0
bar_width = 25
filled = int(bar_width * pct / 100)
bar = '\u2588' * filled + '\u2591' * (bar_width - filled)
color = GREEN if pct >= 75 else YELLOW if pct >= 25 else RED

print(f'  {color}{bar}{RESET}  {closed_count}/{total} done ({pct:.0f}%)')
print()

# Table header
hdr = f'  {"#":>4}  {"Repo":<22} {"Title":<44} {"Size":<7} {"Flags"}'
print(f'  {BOLD}{hdr.strip()}{RESET}')
print(f'  {"─"*4}  {"─"*22} {"─"*44} {"─"*7} {"─"*18}')

for item in sorted(sprint_issues, key=lambda x: (x['repo'], x['number'])):
    labels = item['labels']
    complexity = next((l.replace('complexity:', '') for l in labels if l.startswith('complexity:')), '')
    flags = []
    if any('brainstorm' in l for l in labels):
        flags.append('brainstorm')
    if any('design' in l for l in labels):
        flags.append('design')
    if any('clarif' in l for l in labels):
        flags.append('clarify')

    size_color = {'small': GREEN, 'medium': YELLOW, 'large': RED, 'epic': f'{BOLD}{RED}'}.get(complexity, DIM)
    flag_str = ', '.join(flags) if flags else ''

    num = f'#{item["number"]}'
    title = item['title'][:44]
    repo = item['repo'][:22]

    print(f'  {DIM}{num:>4}{RESET}  {CYAN}{repo:<22}{RESET} {title:<44} {size_color}{complexity:<7}{RESET} {DIM}{flag_str}{RESET}')

print()
PYEOF
}

# ── Agent Status ──────────────────────────────────────
show_agents() {
  section "AGENT STATUS"

  # Primary: read from structured status files
  local status_dir="${HOME}/.claude/agents/status"
  local has_status=false

  if [[ -d "$status_dir" ]] && ls "$status_dir"/*.json >/dev/null 2>&1; then
    source "${HOME}/.claude/lib/agent-status.sh" 2>/dev/null || true
    agent_status_list 2>/dev/null | python3 -c "
import json, sys

GREEN = '\033[0;32m'
YELLOW = '\033[0;33m'
RED = '\033[0;31m'
BLUE = '\033[0;34m'
MAGENTA = '\033[0;35m'
BOLD = '\033[1m'
DIM = '\033[2m'
RESET = '\033[0m'

agents = json.load(sys.stdin)
if not agents:
    sys.exit(1)

state_colors = {
    'working': GREEN, 'idle': BLUE, 'reviewing': MAGENTA,
    'brainstorming': YELLOW, 'meeting': MAGENTA,
    'blocked': RED, 'starting': DIM, 'stopping': DIM,
}
state_icons = {
    'working': '⚙', 'idle': '◌', 'reviewing': '⊙',
    'brainstorming': '◆', 'meeting': '⊕',
    'blocked': '✕', 'starting': '↑', 'stopping': '↓',
}

for a in agents:
    state = a.get('state', '?')
    color = state_colors.get(state, DIM)
    icon = state_icons.get(state, '?')
    name = a.get('agent', '?')
    task = a.get('task', '')[:50]
    repo = a.get('repo', '')
    issue = a.get('issue')
    pid = a.get('pid', '?')
    alive = a.get('process_alive', False)
    stale = a.get('stale', False)
    hb_age = a.get('heartbeat_age_sec', 0)

    if stale and not alive:
        color = RED
        icon = '✕'
        task = f'STALE ({hb_age}s ago)'

    issue_str = f' #{issue}' if issue else ''
    repo_str = f' {DIM}{repo}{issue_str}{RESET}' if repo else ''

    print(f'  {color}{icon}{RESET}  {BOLD}{name}{RESET}  {task}{repo_str}  {DIM}pid:{pid}{RESET}')
" 2>/dev/null && has_status=true
  fi

  # Fallback: detect from process list if no status files
  if [[ "$has_status" == "false" ]]; then
    local agents_found=false
    while IFS= read -r line; do
      if [[ -n "$line" ]]; then
        agents_found=true
        local agent_name pid
        pid=$(echo "$line" | awk '{print $2}')
        agent_name=$(echo "$line" | grep -oE '\-\-agent[= ]+[^ ]+' | sed 's/--agent[= ]*//' || echo "unknown")
        local runtime
        runtime=$(ps -p "$pid" -o etime= 2>/dev/null | xargs || echo "?")
        printf "  ${YELLOW}?${RESET}  ${BOLD}%s${RESET}  ${RED}(no status file!)${RESET}  ${DIM}pid:%s  uptime:%s${RESET}\n" "$agent_name" "$pid" "$runtime"
      fi
    done < <(ps aux 2>/dev/null | grep -E "claude.*(--agent)" | grep -v "grep" || true)

    while IFS= read -r line; do
      if [[ -n "$line" ]]; then
        agents_found=true
        local pid
        pid=$(echo "$line" | awk '{print $2}')
        local runtime
        runtime=$(ps -p "$pid" -o etime= 2>/dev/null | xargs || echo "?")
        printf "  ${BLUE}◌${RESET}  ${BOLD}claude (interactive)${RESET}  ${DIM}pid:%s  uptime:%s${RESET}\n" "$pid" "$runtime"
      fi
    done < <(ps aux 2>/dev/null | grep -E "claude --allow" | grep -v -E "grep|--agent" || true)

    if [[ "$agents_found" == "false" ]]; then
      printf "  ${DIM}No agents currently running${RESET}\n"
    fi
  fi

  # Show active transactions
  local tx_dir="${HOME}/.claude/agents/transactions"
  if [[ -d "$tx_dir" ]] && ls "$tx_dir"/*.current.json >/dev/null 2>&1; then
    echo ""
    printf "  ${BOLD}Active Transactions:${RESET}\n"
    python3 -c "
import json, os, glob, datetime

DIM = '\033[2m'
BOLD = '\033[1m'
CYAN = '\033[0;36m'
GREEN = '\033[0;32m'
YELLOW = '\033[0;33m'
RESET = '\033[0m'

now = datetime.datetime.now(datetime.timezone.utc)
for f in sorted(glob.glob(os.path.expanduser('~/.claude/agents/transactions/*.current.json'))):
    try:
        with open(f) as fh:
            tx = json.load(fh)
        agent = tx.get('agent', '?')
        intent = tx.get('intent', '?')[:50]
        justification = tx.get('justification', '')[:40]
        actions = tx.get('actions', [])
        repo = tx.get('repo', '')
        issue = tx.get('issue')
        started = tx.get('started_at', '')

        # Duration
        dur_str = ''
        if started:
            try:
                st = datetime.datetime.fromisoformat(started.replace('Z', '+00:00'))
                dur = int((now - st).total_seconds())
                if dur < 60:
                    dur_str = f'{dur}s'
                elif dur < 3600:
                    dur_str = f'{dur//60}m'
                else:
                    dur_str = f'{dur//3600}h{(dur%3600)//60}m'
            except: pass

        issue_str = f'#{issue}' if issue else ''

        print(f'  {CYAN}{BOLD}{agent}{RESET}: {intent}')
        print(f'    {DIM}{justification}  {repo} {issue_str}  ({len(actions)} actions, {dur_str}){RESET}')

        # Show last 2 actions
        for a in actions[-2:]:
            what = a.get('what', '')[:45]
            why = a.get('why', '')[:35]
            print(f'    {GREEN}→{RESET} {what}  {DIM}({why}){RESET}')
    except:
        pass
" 2>/dev/null
  fi

  # Show recent completed transactions
  local tx_log_dir="${HOME}/.claude/agents/transactions/log"
  if [[ -d "$tx_log_dir" ]] && ls "$tx_log_dir"/*.json >/dev/null 2>&1; then
    echo ""
    printf "  ${BOLD}Recent Completed:${RESET}\n"
    python3 -c "
import json, os, glob

DIM = '\033[2m'
GREEN = '\033[0;32m'
RED = '\033[0;31m'
YELLOW = '\033[0;33m'
RESET = '\033[0m'

outcome_icons = {'success': '${GREEN}✓${RESET}', 'partial': '${YELLOW}~${RESET}', 'failed': '${RED}✕${RESET}', 'cancelled': '${DIM}○${RESET}'}

files = sorted(glob.glob(os.path.expanduser('~/.claude/agents/transactions/log/*.json')), reverse=True)[:3]
for f in files:
    try:
        with open(f) as fh:
            tx = json.load(fh)
        agent = tx.get('agent', '?')
        intent = tx.get('intent', '?')[:45]
        outcome = tx.get('outcome', '?')
        icon = outcome_icons.get(outcome, '?')
        actions = tx.get('action_count', 0)
        print(f'  {icon} {agent}: {intent}  {DIM}({actions} actions){RESET}')
    except:
        pass
" 2>/dev/null
  fi

  # Show agent persona files
  echo ""
  printf "  ${BOLD}Agent Personas:${RESET}\n"
  if [[ -d "$AGENT_DIR" ]]; then
    for f in "$AGENT_DIR"/CLAUDE.*.md; do
      [[ -f "$f" ]] || continue
      local name
      name=$(basename "$f" | sed 's/CLAUDE\.//;s/\.md//')
      local modified
      modified=$(stat -f "%Sm" -t "%b %d %H:%M" "$f" 2>/dev/null || stat -c "%y" "$f" 2>/dev/null | cut -c1-16)
      local size
      size=$(wc -c < "$f" | xargs)
      # Check if this agent has a status file (protocol compliant)
      if [[ -f "${status_dir}/${name}.json" ]]; then
        printf "  ${GREEN}✓${RESET} %-20s ${DIM}%s  (%s bytes)${RESET}\n" "$name" "$modified" "$size"
      else
        printf "  ${DIM}-${RESET} %-20s ${DIM}%s  (%s bytes)${RESET}\n" "$name" "$modified" "$size"
      fi
    done
  fi
}

# ── Project Overview ──────────────────────────────────
show_projects() {
  section "PROJECTS"

  python3 << 'PYEOF'
import json, subprocess

BOLD = '\033[1m'
GREEN = '\033[0;32m'
YELLOW = '\033[0;33m'
CYAN = '\033[0;36m'
DIM = '\033[2m'
RESET = '\033[0m'

ACTIVE_REPOS = [
    "tquick/dnd-tools",
    "tquick/meeting-scribe",
    "tquick/wasteland-infra",
    "tquick/wasteland-orchestrator",
]

def gh_issues(repo, state="open", label=""):
    try:
        cmd = ['gh', 'issue', 'list', '-R', repo, '--state', state, '--json', 'number,title,labels', '--limit', '50']
        if label:
            cmd.extend(['--label', label])
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
        return json.loads(r.stdout) if r.stdout.strip() else []
    except:
        return []

# Table header
hdr_repo = "Repo"
hdr_open = "Open"
hdr_sprint = "Sprint"
hdr_tiers = "Tiers"
print(f'  {BOLD}{hdr_repo:<26} {hdr_open:>5}  {hdr_sprint:>6}  {hdr_tiers}{RESET}')
print(f'  {"─"*26} {"─"*5}  {"─"*6}  {"─"*28}')

for repo_name in ACTIVE_REPOS:
    short = repo_name.split('/')[1]

    # Get all open issues
    issues = gh_issues(repo_name, "open")
    if not isinstance(issues, list):
        issues = []

    open_issues = len(issues)

    # Count tiers and sprint issues
    tiers = {}
    sprint_count = 0
    for issue in issues:
        labels = [l['name'] for l in issue.get('labels', [])]
        if 'in-sprint' in labels:
            sprint_count += 1
        for l in labels:
            if l.startswith('tier:'):
                tier = l.replace('tier:', '')
                tiers[tier] = tiers.get(tier, 0) + 1

    tier_str = '  '.join(f'{t}:{c}' for t, c in sorted(tiers.items()))
    sprint_color = GREEN if sprint_count > 0 else DIM
    issue_color = YELLOW if open_issues > 0 else DIM

    print(f'  {CYAN}{short:<26}{RESET} {issue_color}{open_issues:>5}{RESET}  {sprint_color}{sprint_count:>6}{RESET}  {DIM}{tier_str}{RESET}')

print()
PYEOF
}

# ── Brainstorm Queue ──────────────────────────────────
show_brainstorm() {
  section "NEEDS BRAINSTORM"

  python3 << 'PYEOF'
import json, subprocess

BOLD = '\033[1m'
YELLOW = '\033[0;33m'
RED = '\033[0;31m'
CYAN = '\033[0;36m'
DIM = '\033[2m'
MAGENTA = '\033[0;35m'
RESET = '\033[0m'

ACTIVE_REPOS = [
    "tquick/dnd-tools",
    "tquick/meeting-scribe",
    "tquick/wasteland-infra",
    "tquick/wasteland-orchestrator",
]

def gh_issues(repo, state="open"):
    try:
        cmd = ['gh', 'issue', 'list', '-R', repo, '--state', state, '--json', 'number,title,labels', '--limit', '50']
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
        return json.loads(r.stdout) if r.stdout.strip() else []
    except:
        return []

brainstorm_count = 0
clarification_count = 0

for name in ACTIVE_REPOS:
    issues = gh_issues(name, "open")
    if not isinstance(issues, list):
        continue
    short = name.split('/')[1]

    for issue in issues:
        labels = [l['name'] for l in issue.get('labels', [])]
        if 'needs:brainstorm' in labels or 'needs-brainstorm' in labels:
            brainstorm_count += 1
            complexity = next((l.replace('complexity:', '') for l in labels if l.startswith('complexity:')), '?')
            num = f'#{issue["number"]}'
            print(f'  {MAGENTA}\u25c6{RESET}  {num:>4}  {CYAN}{short:<22}{RESET} {issue["title"][:44]}  {DIM}[{complexity}]{RESET}')
        elif 'needs:clarification' in labels or 'needs-clarification' in labels:
            clarification_count += 1
            num = f'#{issue["number"]}'
            print(f'  {YELLOW}?{RESET}  {num:>4}  {CYAN}{short:<22}{RESET} {issue["title"][:44]}  {DIM}[clarify]{RESET}')

if brainstorm_count == 0 and clarification_count == 0:
    print(f'  {DIM}No items pending brainstorm or clarification{RESET}')
else:
    print()
    print(f'  {MAGENTA}{brainstorm_count}{RESET} need brainstorm  {YELLOW}{clarification_count}{RESET} need clarification')

PYEOF
}

# ── Intake Queue ──────────────────────────────────────
show_intake() {
  section "INTAKE QUEUE"

  local count=0
  if [[ -d "$IDEAS_DIR" ]]; then
    count=$(find "$IDEAS_DIR" -maxdepth 1 -type f -not -name README.md -not -name '.*' 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$count" -gt 0 ]]; then
      printf "  ${YELLOW}${count}${RESET} unprocessed ideas in ~/ideas/\n"
      find "$IDEAS_DIR" -maxdepth 1 -type f -not -name README.md -not -name '.*' -printf "  ${DIM}├ %f${RESET}\n" 2>/dev/null || \
      find "$IDEAS_DIR" -maxdepth 1 -type f -not -name README.md -not -name '.*' -exec basename {} \; 2>/dev/null | while read -r f; do
        printf "  ${DIM}├ %s${RESET}\n" "$f"
      done
    else
      printf "  ${DIM}No unprocessed ideas${RESET}\n"
    fi
  else
    printf "  ${DIM}~/ideas/ directory not found${RESET}\n"
  fi
}

# ── Services Health ───────────────────────────────────
show_services() {
  section "SERVICES"

  # Check each service
  check_service() {
    local name="$1" url="$2" auth="${3:-}"
    local status
    if [[ -n "$auth" ]]; then
      status=$(curl -sf -u "$auth" -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
    else
      status=$(curl -sf -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
    fi

    if [[ "$status" == "200" || "$status" == "401" ]]; then
      printf "  ${GREEN}●${RESET}  %-30s ${DIM}%s${RESET}\n" "$name" "$url"
    else
      printf "  ${RED}●${RESET}  %-30s ${DIM}%s (HTTP %s)${RESET}\n" "$name" "$url" "$status"
    fi
  }

  check_service "Wekan" "https://turtles.wastelandwares.com"
  check_service "DungeonCrawler" "https://dungeoncrawler.wastelandwares.com"

  # Check Ollama (local)
  local ollama_status
  ollama_status=$(curl -sf -o /dev/null -w "%{http_code}" "http://localhost:11434/api/tags" 2>/dev/null || echo "000")
  if [[ "$ollama_status" == "200" ]]; then
    local models
    models=$(curl -sf "http://localhost:11434/api/tags" 2>/dev/null | python3 -c "
import json, sys
try:
    data = json.load(sys.stdin)
    names = [m['name'] for m in data.get('models', [])]
    print(', '.join(names[:5]))
except: print('?')
" 2>/dev/null)
    printf "  ${GREEN}●${RESET}  %-30s ${DIM}models: %s${RESET}\n" "Ollama (local)" "$models"
  else
    printf "  ${RED}●${RESET}  %-30s ${DIM}not running${RESET}\n" "Ollama (local)"
  fi

}

# ── Server Resources (via SSH) ────────────────────────
show_server() {
  section "SERVER (turtles)"

  local server_info
  server_info=$(ssh -o ConnectTimeout=3 -o BatchMode=yes turtles-admin '
    echo "UPTIME:$(uptime -s 2>/dev/null || uptime | head -1)"
    echo "LOAD:$(cat /proc/loadavg 2>/dev/null | cut -d" " -f1-3 || echo "?")"
    echo "MEM:$(free -h 2>/dev/null | grep Mem | awk "{print \$3\"/\"\$2}" || echo "?")"
    echo "DISK:$(df -h / 2>/dev/null | tail -1 | awk "{print \$3\"/\"\$2\" (\"\$5\")\"}" || echo "?")"
    echo "SERVICES:$(sudo systemctl is-active caddy snap.wekan.wekan 2>/dev/null | tr "\n" " ")"
  ' 2>/dev/null || echo "OFFLINE")

  if [[ "$server_info" == "OFFLINE" ]]; then
    printf "  ${RED}●${RESET}  ${DIM}Cannot reach turtles.wastelandwares.com${RESET}\n"
    return
  fi

  while IFS= read -r line; do
    local key="${line%%:*}"
    local val="${line#*:}"
    case "$key" in
      UPTIME)   printf "  %-12s %s\n" "Uptime:" "$val" ;;
      LOAD)     printf "  %-12s %s\n" "Load:" "$val" ;;
      MEM)      printf "  %-12s %s\n" "Memory:" "$val" ;;
      DISK)     printf "  %-12s %s\n" "Disk:" "$val" ;;
      SERVICES)
        printf "  %-12s" "Services:"
        for svc_status in $val; do
          if [[ "$svc_status" == "active" ]]; then
            printf "${GREEN}●${RESET} "
          else
            printf "${RED}●${RESET} "
          fi
        done
        printf "${DIM}(caddy wekan)${RESET}\n"
        ;;
    esac
  done <<< "$server_info"
}

# ── Main ──────────────────────────────────────────────
run_dashboard() {
  clear_screen
  draw_header
  show_sprints
  show_agents
  show_projects
  show_brainstorm
  show_intake
  show_services
  show_server
  echo ""
  printf "  ${DIM}Last refreshed: %s${RESET}\n\n" "$(date '+%H:%M:%S')"
}

if [[ "${1:-}" == "--watch" ]]; then
  while true; do
    run_dashboard
    sleep 30
  done
else
  run_dashboard
fi
