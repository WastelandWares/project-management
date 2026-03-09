#!/bin/bash
# Dev Orchestrator Status Dashboard v0
# Polls Gitea API + agent status files for a mile-high view

set -euo pipefail

GITEA_URL="${GITEA_URL:-http://localhost:3003}"
GITEA_TOKEN="${GITEA_TOKEN:-}"

# Colors
BOLD='\033[1m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
DIM='\033[2m'
RESET='\033[0m'

# Box drawing
H_LINE='─'
V_LINE='│'
TL='┌'
TR='┐'
BL='└'
BR='┘'

clear_screen() { printf '\033[2J\033[H'; }

draw_header() {
  local width=60
  printf "${BOLD}${TL}"
  printf '%*s' "$width" '' | tr ' ' "$H_LINE"
  printf "${TR}\n"
  printf "${V_LINE} Dev Orchestrator %*s${V_LINE}\n" $((width - 18)) "$(date '+%H:%M:%S')"
  printf "${BL}"
  printf '%*s' "$width" '' | tr ' ' "$H_LINE"
  printf "${BR}${RESET}\n"
}

get_gitea_projects() {
  if [ -n "$GITEA_TOKEN" ]; then
    curl -s -H "Authorization: token $GITEA_TOKEN" \
      "${GITEA_URL}/api/v1/repos/search?limit=10" 2>/dev/null | \
      python3 -c "
import json, sys
try:
    data = json.load(sys.stdin)
    repos = data.get('data', data) if isinstance(data, dict) else data
    for r in repos:
        print(f\"{r['full_name']}|{r.get('open_issues_count', 0)}|{r.get('description', '')}\")
except: pass
" 2>/dev/null
  fi
}

get_running_agents() {
  # Check for running claude agent processes
  ps aux 2>/dev/null | grep -i "claude.*--agent" | grep -v grep | \
    awk '{for(i=1;i<=NF;i++) if($i=="--agent") print $(i+1)}' 2>/dev/null || true
}

show_project() {
  local name="$1"
  local issues="$2"
  local desc="$3"
  printf "  ${CYAN}${BOLD}%s${RESET}\n" "$name"
  printf "  ${DIM}%s${RESET}\n" "$desc"
  printf "  Open issues: %s\n" "$issues"
}

show_agents() {
  local agents
  agents=$(get_running_agents)
  if [ -n "$agents" ]; then
    printf "\n  ${BOLD}Active Agents:${RESET}\n"
    echo "$agents" | while read -r agent; do
      printf "  ${GREEN}●${RESET} %s\n" "$agent"
    done
  else
    printf "\n  ${DIM}No agents currently running${RESET}\n"
  fi
}

show_intake() {
  local inbox_dir="${HOME}/ideas"
  local count=0
  if [ -d "$inbox_dir" ]; then
    count=$(find "$inbox_dir" -maxdepth 1 -type f -not -name README.md -not -name '.*' 2>/dev/null | wc -l | tr -d ' ')
  fi
  printf "\n  ${BOLD}Intake Queue:${RESET} %s unprocessed ideas\n" "$count"
}

# Main
clear_screen
draw_header
echo ""

projects=$(get_gitea_projects)
if [ -n "$projects" ]; then
  echo "$projects" | while IFS='|' read -r name issues desc; do
    show_project "$name" "$issues" "$desc"
    echo ""
  done
else
  printf "  ${DIM}No Gitea connection or no projects yet${RESET}\n"
  printf "  ${DIM}Set GITEA_URL and GITEA_TOKEN to connect${RESET}\n\n"
fi

show_agents
show_intake

printf "\n${DIM}  Press Ctrl+C to exit. Refresh: re-run script.${RESET}\n"
