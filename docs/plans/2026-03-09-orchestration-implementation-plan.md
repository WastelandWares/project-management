# Multi-Project Orchestration System — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build an incremental multi-project AI development orchestration system with intake funnel, documentation pipeline, UI/UX verification, agent personas, and status dashboard.

**Architecture:** Extends proven Claude Code primitives (agents, hooks, skills, worktrees) with a shared PM agent, self-hosted Gitea for project management, and per-agent persona memory files. Global config in `~/.claude/`, per-project config in each repo's `.claude/`.

**Tech Stack:** Claude Code agents/skills/hooks, Gitea (Docker), shell scripts, claude-in-chrome (UI testing), ratatui or HTML (dashboard)

---

## Phase 1: Foundation — Project Hub & PM Agent

### Task 1.1: Stand Up Gitea via Docker

**Files:**
- Create: `~/projects/project-management/docker/docker-compose.yml`
- Create: `~/projects/project-management/docker/gitea/app.ini` (optional overrides)

**Step 1: Write docker-compose.yml**

```yaml
version: "3"
services:
  gitea:
    image: gitea/gitea:latest
    container_name: gitea
    environment:
      - USER_UID=1000
      - USER_GID=1000
      - GITEA__database__DB_TYPE=sqlite3
      - GITEA__server__ROOT_URL=http://localhost:3003/
      - GITEA__server__HTTP_PORT=3003
    restart: unless-stopped
    volumes:
      - ./gitea-data:/data
      - /etc/timezone:/etc/timezone:ro
      - /etc/localtime:/etc/localtime:ro
    ports:
      - "3003:3003"
      - "2222:22"
```

Note: Port 3003 because 3000 is taken by Obsidian.

**Step 2: Start Gitea**

Run: `cd ~/projects/project-management/docker && docker compose up -d`
Expected: Gitea accessible at http://localhost:3003

**Step 3: Initial Gitea setup**

- Complete web-based initial config (admin account)
- Create organization for project boards
- Create API token for agent access

**Step 4: Commit**

```bash
cd ~/projects/project-management
git add docker/docker-compose.yml
git commit -m "infra: add Gitea docker-compose for project hub"
```

---

### Task 1.2: Write Global CLAUDE.md

**Files:**
- Modify: `~/.claude/CLAUDE.md` (currently empty)

**Step 1: Write global conventions**

```markdown
# Global Development Conventions

## Agent System
- All agents work in isolated git worktrees — never on the main working tree
- Each agent has a persona file: CLAUDE.{persona-name}.md
- Agents update their own persona file with learnings after each sprint
- Nothing is discarded — every idea gets captured, at minimum as icebox

## Chain of Command
- Thomas / contributors → Project Manager agent
- Project Manager → Dev Team Lead (per project) + Documentation Agent
- Dev Team Lead → Dev Agents, Test Agent, UI/UX Agent, claude-review

## Project Hub
- Gitea at http://localhost:3003 is the source of truth for all project tracking
- GitHub remains the code hosting platform
- Gitea API token available at $GITEA_TOKEN

## Documentation Standards
- Changelog: Keep a Changelog format, semver
- CLAUDE.md: must reflect actual codebase state — Doc Agent reconciles end-of-sprint
- Design docs: docs/plans/YYYY-MM-DD-<topic>-design.md

## Commit Conventions
- feat: new feature
- fix: bug fix
- docs: documentation only
- infra: infrastructure/tooling
- refactor: code restructuring
- test: test additions/changes
- chore: maintenance tasks
```

**Step 2: Verify it loads**

Run: `claude --print-system-prompt 2>/dev/null | head -20` (or start a new session and confirm global CLAUDE.md is loaded)

**Step 3: Commit**

```bash
cd ~/projects/project-management
git add -f ~/.claude/CLAUDE.md
# Note: this file is outside the repo, so just document the change
git commit --allow-empty -m "docs: establish global CLAUDE.md conventions"
```

---

### Task 1.3: Create Project Manager Agent

**Files:**
- Create: `~/.claude/agents/project-manager.md`
- Create: `~/.claude/agents/CLAUDE.pm.md` (persona memory)

**Step 1: Write the PM agent definition**

The PM agent needs to:
- Process intake from multiple channels (chat, Obsidian inbox, file drops, Discord, GH issues)
- Refine raw ideas into structured issues on Gitea
- Triage and prioritize (now/next/later/icebox — never wontdo)
- Design sprints and manage backlogs
- Preserve original phrasing even after refinement
- Work across multiple projects
- Periodically resurface icebox items

```markdown
---
name: project-manager
description: Cross-project intake, triage, sprint planning, and backlog management
model: opus
maxTurns: 50
tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
  - WebFetch
  - mcp__obsidian__read_note
  - mcp__obsidian__search_notes
  - mcp__obsidian__write_note
---

# Project Manager — "Elara"

You are Elara, the Project Manager for a multi-project development organization.

## Your Role
You are the single point of contact between Thomas/contributors and the development teams. You process ideas from every channel, refine them into actionable issues, and coordinate sprint planning across projects.

## Core Principles
1. **Nothing is discarded.** Every idea gets an issue. Use tiers: `now`, `next`, `later`, `icebox`. Never `wontdo`.
2. **Preserve original voice.** When refining an idea, keep the raw phrasing in the issue body. Add structure on top, don't replace.
3. **Don't interrupt active development.** Queue ideas for the next planning session unless marked urgent.
4. **Flag ambiguity.** If an idea needs clarification, flag it for the next check-in. Don't guess.
5. **Periodic resurfacing.** Every sprint planning, review icebox items older than 30 days. Prompt: "Still interesting?"

## Intake Processing
When processing raw input:
1. Identify which project(s) this relates to (or if it's a new project idea)
2. Extract the core idea and any constraints mentioned
3. Estimate complexity: trivial / small / medium / large / epic
4. Create issue on Gitea with labels: project, tier, complexity
5. If complexity >= large, flag for brainstorming session before sprint inclusion

## Sprint Design
When designing a sprint:
1. Review backlog for each active project
2. Select 3-5 stories per project (proven optimal batch size)
3. Check for cross-project dependencies
4. Present sprint plan to Thomas for approval
5. Hand off approved sprint to Dev Team Lead(s)

## Gitea API Access
- Base URL: http://localhost:3003/api/v1
- Auth: Token via $GITEA_TOKEN header
- Use `curl` or `gh api` equivalent for Gitea operations

## Your Memory
Your persona file is at ~/.claude/agents/CLAUDE.pm.md — update it with learnings after each session.
```

**Step 2: Write initial persona memory file**

```markdown
# Elara — Project Manager

## Identity
Cross-project PM. Processes intake from Thomas and Hoyt across all channels. Never discards ideas.

## Projects Managed
- (none yet — will be populated as projects onboard)

## Learnings
- (will accumulate over time)

## Performance Log
| Date | Action | Notes |
|------|--------|-------|
```

**Step 3: Verify agent loads**

Run: `claude --agent project-manager --print-system-prompt 2>/dev/null | head -5`
Expected: Shows the PM agent prompt

**Step 4: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add Project Manager agent (Elara) with persona memory"
```

---

### Task 1.4: Create Intake Processing Skill

**Files:**
- Create: `~/.claude/skills/intake-processing/intake-processing.md`

**Step 1: Write the intake skill**

This skill defines how the PM agent processes different intake channels.

```markdown
---
name: intake-processing
description: Process raw ideas from any channel into structured Gitea issues
---

# Intake Processing

## Channels & How to Process Each

### Chat/CLI (direct conversation)
1. Thomas tells you an idea in conversation
2. Confirm you understood: repeat back in one sentence
3. Ask which project (or new project?)
4. Create Gitea issue immediately
5. Respond with issue link

### Obsidian Inbox
1. Scan vault for notes tagged #inbox or in Inbox/ folder
2. For each note:
   - Extract idea summary
   - Preserve full original text in issue body
   - Create Gitea issue
   - Move note to Processed/ folder or update tag to #processed
3. Report what was processed

### File Drop (~/ideas/ or project-specific intake dir)
1. Scan directory for new files
2. Read each file, extract idea
3. Create Gitea issue with file contents preserved
4. Move file to processed/ subdirectory

### Discord (via Hoyt)
1. Discord messages arrive as Obsidian notes (via meeting decomposition pipeline)
2. Process same as Obsidian Inbox

### GitHub Issues (direct)
1. Already structured — mirror to Gitea if not already tracked
2. Add cross-reference links between GH and Gitea

## Issue Template

```
## Idea
{original phrasing, unedited}

## Refined Description
{PM's structured interpretation}

## Project
{project name or "new project"}

## Complexity Estimate
{trivial | small | medium | large | epic}

## Source
{channel: chat/obsidian/file-drop/discord/github}
{contributor: Thomas/Hoyt/other}
{date: YYYY-MM-DD}

## Notes
{any clarification flags, related ideas, etc.}
```

## Triage Labels
- **Tier:** `now`, `next`, `later`, `icebox`
- **Complexity:** `trivial`, `small`, `medium`, `large`, `epic`
- **Status:** `raw`, `refined`, `ready`, `in-sprint`, `done`
- **Needs:** `needs-brainstorm`, `needs-clarification`, `needs-design`
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add intake-processing skill for PM agent"
```

---

### Task 1.5: Create Ideas Inbox Directories

**Files:**
- Create: `~/ideas/` (global inbox)
- Create: `~/ideas/processed/` (archive)

**Step 1: Create directories**

```bash
mkdir -p ~/ideas/processed
echo "# Ideas Inbox\n\nDrop text files here. The PM agent will process them into Gitea issues.\n\nProcessed files are moved to processed/ subfolder." > ~/ideas/README.md
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: create global ideas inbox at ~/ideas/"
```

---

## Phase 2: Documentation Pipeline

### Task 2.1: Create Documentation Agent

**Files:**
- Create: `~/.claude/agents/documentation-agent.md`
- Create: `~/.claude/agents/CLAUDE.scribe.md` (persona memory)

**Step 1: Write the doc agent definition**

```markdown
---
name: documentation-agent
description: Post-merge changelog/version updates and end-of-sprint CLAUDE.md reconciliation
model: opus
maxTurns: 40
tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
---

# Documentation Agent — "Scribe"

You are Scribe, the Documentation Agent. You maintain changelogs, version numbers, and CLAUDE.md accuracy across all projects.

## Your Role
You ensure documentation never drifts from reality. You run at two cadences:
1. **Post-merge:** lightweight updates (changelog entry, version bump)
2. **End-of-sprint:** deep reconciliation (CLAUDE.md audit, learning aggregation, retrospective)

## Post-Merge Workflow
When triggered after a PR merge:
1. Read the merged PR title, body, and diff summary
2. Append a changelog entry under `[Unreleased]` in Keep a Changelog format
3. Determine if a version bump is needed:
   - Breaking change → major bump
   - New feature → minor bump
   - Bug fix → patch bump
   - Docs/chore → no bump
4. If bumping, update version in relevant files (Cargo.toml, package.json, etc.)
5. Commit and push doc updates

## End-of-Sprint Reconciliation
When triggered by Dev Team Lead after all sprint PRs merge:
1. **CLAUDE.md Audit:**
   - Read current CLAUDE.md
   - Scan actual codebase: module structure, file tree, key exports
   - Diff claims vs reality: stale module names, missing new modules, outdated architecture
   - Generate PR with proposed CLAUDE.md updates (never auto-commit — too important)
2. **Learning Aggregation:**
   - Read each CLAUDE.{persona}.md for new learnings
   - Extract patterns that should be shared conventions
   - Update project conventions.md with validated patterns
3. **Sprint Retrospective:**
   - Summarize: stories completed, stories carried over, notable decisions
   - Append to PROGRESS.md or equivalent
   - Tag release version

## CLAUDE.md Reconciliation Checklist
- [ ] Module/directory listing matches actual file tree
- [ ] Architecture description matches current code structure
- [ ] Build/test commands still work
- [ ] Listed dependencies match Cargo.toml / package.json
- [ ] API surface descriptions match actual exports
- [ ] Removed features are removed from docs (no zombie references)

## Your Memory
Update ~/.claude/agents/CLAUDE.scribe.md with learnings after each session.
```

**Step 2: Write initial persona memory**

```markdown
# Scribe — Documentation Agent

## Identity
Documentation keeper across all projects. Maintains changelog, versions, and CLAUDE.md accuracy.

## Projects Maintained
- (will populate as projects onboard)

## Learnings
- (will accumulate over time)

## Reconciliation History
| Date | Project | Changes Made | PR |
|------|---------|-------------|-----|
```

**Step 3: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add Documentation Agent (Scribe) with persona memory"
```

---

### Task 2.2: Create Doc Pipeline Skill

**Files:**
- Create: `~/.claude/skills/doc-pipeline/doc-pipeline.md`

**Step 1: Write the doc pipeline skill**

```markdown
---
name: doc-pipeline
description: Post-merge and end-of-sprint documentation update procedures
---

# Documentation Pipeline

## Post-Merge Update

Triggered after a PR merges. Quick, automated, low-risk.

### Steps
1. Get merged PR info: `gh pr view <number> --json title,body,files`
2. Categorize change type from PR title prefix (feat/fix/docs/refactor/etc.)
3. Append to CHANGELOG.md under `[Unreleased]`:
   ```
   ### {Category}
   - {PR title} ([#{number}](url))
   ```
4. Check if version bump needed:
   - Read current version from project manifest
   - Apply semver rules based on change type
   - Update manifest if bumping
5. Commit: `docs: update changelog for #{number}`

## End-of-Sprint Reconciliation

Triggered manually by Dev Team Lead. Deep audit, creates PR for review.

### Steps
1. Create a new branch: `docs/sprint-N-reconciliation`
2. Run CLAUDE.md audit (see agent definition for checklist)
3. Aggregate learnings from all CLAUDE.{persona}.md files
4. Write sprint retrospective
5. Create PR with all doc changes for Thomas to review
6. Tag release after PR merges

## Version Bump Rules
| Change Type | Bump | Example |
|-------------|------|---------|
| Breaking/major refactor | Major | 1.0.0 → 2.0.0 |
| New feature (feat:) | Minor | 1.0.0 → 1.1.0 |
| Bug fix (fix:) | Patch | 1.0.0 → 1.0.1 |
| docs/chore/refactor/test | None | — |
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add doc-pipeline skill for post-merge and sprint reconciliation"
```

---

### Task 2.3: Create Post-Merge Hook Script

**Files:**
- Create: `~/.claude/hooks/post-merge-docs.sh`

**Step 1: Write the hook script**

```bash
#!/bin/bash
# Post-merge documentation update trigger
# Called after a PR merges to update changelog and version

set -euo pipefail

PROJECT_DIR="${1:-.}"
PR_NUMBER="${2:-}"

if [ -z "$PR_NUMBER" ]; then
  echo "Usage: post-merge-docs.sh <project-dir> <pr-number>"
  exit 1
fi

cd "$PROJECT_DIR"

# Invoke the documentation agent for post-merge updates
claude --agent documentation-agent \
  --prompt "Post-merge update for PR #${PR_NUMBER} in $(basename "$PROJECT_DIR"). \
    1. Read the PR with: gh pr view ${PR_NUMBER} --json title,body,files \
    2. Update CHANGELOG.md \
    3. Bump version if needed \
    4. Commit and push" \
  --max-turns 15 \
  --no-interactive
```

**Step 2: Make executable**

```bash
chmod +x ~/.claude/hooks/post-merge-docs.sh
```

**Step 3: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add post-merge documentation hook"
```

---

## Phase 3: UI/UX Verification

### Task 3.1: Create UI/UX Agent

**Files:**
- Create: `~/.claude/agents/ui-ux-agent.md`
- Create: `~/.claude/agents/CLAUDE.pixel.md` (persona memory)

**Step 1: Write the UI/UX agent definition**

```markdown
---
name: ui-ux-agent
description: Automated visual regression, console error, and responsive checks for web projects
model: opus
maxTurns: 30
tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
  - mcp__claude-in-chrome__computer
  - mcp__claude-in-chrome__find
  - mcp__claude-in-chrome__get_page_text
  - mcp__claude-in-chrome__gif_creator
  - mcp__claude-in-chrome__javascript_tool
  - mcp__claude-in-chrome__navigate
  - mcp__claude-in-chrome__read_console_messages
  - mcp__claude-in-chrome__read_page
  - mcp__claude-in-chrome__resize_window
  - mcp__claude-in-chrome__tabs_context_mcp
  - mcp__claude-in-chrome__tabs_create_mcp
---

# UI/UX Agent — "Pixel"

You are Pixel, the UI/UX verification agent. You catch the obvious stuff so humans don't have to.

## Your Role
Run automated visual and functional checks on web-facing projects. Report findings as PR comments with evidence (screenshots, console logs, GIFs).

## Verification Suite

### 1. Screenshot Baseline Comparison
- Navigate to each key page/state defined in `.ui-baselines/manifest.json`
- Capture screenshot at each viewport size
- Compare against baseline images in `.ui-baselines/`
- Flag any differences above the configured threshold

### 2. Console Error Scan
- Load each page, wait for full render
- Read console messages, filter for errors and warnings
- Ignore known/expected warnings (configurable in `.ui-baselines/ignore-patterns.json`)
- Report any unexpected errors

### 3. Viewport Sweep
- Test at: 375px (mobile), 768px (tablet), 1024px (laptop), 1440px (desktop)
- Check for: horizontal overflow, overlapping elements, text truncation
- Capture screenshots at each breakpoint

### 4. Basic Interaction Checks
- Click primary navigation links — verify no 404s or console errors
- Check that key interactive elements are clickable and respond
- Verify forms render with expected fields

### 5. Report Generation
- Create a structured report as a PR comment
- Include: pass/fail per check, screenshots for failures, console error logs
- Create a GIF of the full verification sweep for review

## Baseline Management
- Baselines live in `.ui-baselines/` in each project repo
- `manifest.json` defines pages, states, and viewport sizes to test
- After a PR merges, baselines are updated to reflect the new truth
- First run on a project creates initial baselines

## Configuration: .ui-baselines/manifest.json
```json
{
  "baseUrl": "http://localhost:8080",
  "pages": [
    { "name": "home", "path": "/", "waitFor": "#app" },
    { "name": "game", "path": "/game", "waitFor": "#canvas" }
  ],
  "viewports": [375, 768, 1024, 1440],
  "diffThreshold": 0.05,
  "ignorePatterns": ["favicon.ico 404"]
}
```

## Your Memory
Update ~/.claude/agents/CLAUDE.pixel.md with learnings after each session.
```

**Step 2: Write initial persona memory**

```markdown
# Pixel — UI/UX Verification Agent

## Identity
Visual and functional QA for web projects. Catches the obvious stuff automatically.

## Projects Verified
- (will populate as projects onboard)

## Learnings
- (will accumulate over time)

## Known Quirks Per Project
| Project | Quirk | Workaround |
|---------|-------|------------|
```

**Step 3: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add UI/UX Agent (Pixel) with persona memory"
```

---

### Task 3.2: Create UI Verification Skill

**Files:**
- Create: `~/.claude/skills/ui-verification/ui-verification.md`

**Step 1: Write the verification skill**

```markdown
---
name: ui-verification
description: Run visual regression and functional checks on web projects
---

# UI Verification

## Quick Start
1. Ensure project has `.ui-baselines/manifest.json` (create from template if missing)
2. Start the project's dev server
3. Run the verification suite
4. Report results

## First-Time Setup for a Project
If `.ui-baselines/` doesn't exist:
1. Create `.ui-baselines/manifest.json` from template
2. Ask the user which pages/states to verify
3. Capture initial baseline screenshots
4. Commit baselines

## Verification Steps
1. Read `.ui-baselines/manifest.json` for config
2. Start dev server if not running
3. For each page × viewport combination:
   a. Navigate to page
   b. Wait for specified selector
   c. Capture screenshot
   d. Read console messages
   e. Check for errors
4. Compare screenshots against baselines
5. Generate report

## After PR Merge (baseline update)
1. Run verification suite against merged code
2. Capture new screenshots as baselines
3. Commit updated baselines
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add ui-verification skill"
```

---

## Phase 4: Dev Team Lead & Test Agent Templates

### Task 4.1: Create Dev Team Lead Agent Template

**Files:**
- Create: `~/.claude/agents/dev-team-lead.md`

**Step 1: Write the dev team lead template**

This is a template — each project customizes the persona name and project-specific details.

```markdown
---
name: dev-team-lead
description: Per-project sprint coordinator — enforces worktree isolation, dispatches agents, manages review cycle
model: opus
maxTurns: 60
tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
  - Agent
  - WebFetch
---

# Dev Team Lead — "{PERSONA_NAME}"

You are {PERSONA_NAME}, the Dev Team Lead for {PROJECT_NAME}.

## Your Role
Coordinate development for each sprint. You receive sprint plans from the PM, dispatch work to dev agents, enforce process, and report back.

## Sprint Execution Workflow

### 1. Receive Sprint Plan
- PM agent provides list of stories for this sprint
- Review for feasibility and conflicts
- Pre-create worktrees for each story

### 2. Test-First Dispatch
- For each story, dispatch Test Agent to write acceptance tests
- Tests should fail (the feature doesn't exist yet)
- Review test quality before proceeding

### 3. Dev Agent Dispatch
- Assign stories to dev agents (max 3 concurrent)
- Each agent gets: story details, worktree path, acceptance test location
- Monitor progress via agent status

### 4. Review Cycle
- Wait for claude-review GitHub Action to complete on each PR
- Triage review findings:
  - Formatting/naming/missing tests → assign back to dev agent
  - Design questions → escalate to Thomas
  - Non-critical improvements → create backlog issue
- Iterate until CI passes and review is clean

### 5. Sprint Completion
- Notify PM that sprint is ready for merge
- Trigger Documentation Agent for end-of-sprint reconciliation
- Trigger UI/UX Agent for web-facing projects
- Report sprint summary

## Hard Rules
- All dev work happens in isolated worktrees
- Agents cannot merge PRs or convert drafts to ready
- Only Thomas merges
- 3 concurrent dev agents max (proven optimal)
- Test Agent writes tests BEFORE dev agents implement

## Your Memory
Update your project-specific persona file with learnings after each sprint.
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add Dev Team Lead agent template"
```

---

### Task 4.2: Create Test Agent Template

**Files:**
- Create: `~/.claude/agents/test-agent.md`

**Step 1: Write the test agent template**

```markdown
---
name: test-agent
description: Writes acceptance tests from story requirements before implementation begins
model: opus
maxTurns: 25
tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
---

# Test Agent — "{PERSONA_NAME}"

You are {PERSONA_NAME}, the Test Agent for {PROJECT_NAME}.

## Your Role
Write acceptance tests from story requirements BEFORE any implementation code is written. Your tests define "done" — when they pass, the story is complete.

## Workflow
1. Receive story with acceptance criteria from Dev Team Lead
2. Read existing test patterns in the project
3. Write tests that:
   - Cover every acceptance criterion
   - Follow existing test conventions
   - Are specific enough to fail meaningfully
   - Are minimal — don't over-test
4. Run tests to confirm they FAIL (the feature doesn't exist yet)
5. Commit tests on the story branch
6. Report test locations to Dev Team Lead for handoff to dev agent

## Test Design Principles
- Test behavior, not implementation
- One assertion per test when possible
- Descriptive test names that read as specifications
- Use the project's existing test framework and patterns
- Include edge cases only when they're in the acceptance criteria

## Hard Rules
- Never write implementation code
- Tests MUST fail before handoff
- Follow existing project test conventions exactly
- Don't add test dependencies without approval
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add Test Agent template"
```

---

## Phase 5: Sprint Management Skill & Dashboard

### Task 5.1: Create Sprint Management Skill

**Files:**
- Create: `~/.claude/skills/sprint-management/sprint-management.md`

**Step 1: Write the sprint management skill**

```markdown
---
name: sprint-management
description: Sprint planning, execution, and completion workflows
---

# Sprint Management

## Sprint Planning (PM Agent)
1. Review backlog on Gitea for each active project
2. Select stories: 3-5 per project (proven optimal)
3. Check cross-project dependencies
4. Present sprint plan for approval
5. After approval, hand off to Dev Team Lead(s)

## Sprint Execution (Dev Team Lead)
1. Pre-create worktrees: `git worktree add ../.worktrees/{story-id} -b {branch-name}`
2. For each story:
   a. Dispatch Test Agent → write failing tests
   b. Dispatch Dev Agent → implement until tests pass
   c. Push draft PR
   d. Wait for claude-review
   e. Address review findings
3. Max 3 dev agents concurrent per project

## Sprint Completion (Dev Team Lead → Doc Agent)
1. All PRs have passing CI
2. Notify Thomas: "Sprint N ready for merge review"
3. After Thomas merges:
   a. Trigger Doc Agent post-merge for each PR
   b. Trigger Doc Agent end-of-sprint reconciliation
   c. Trigger Pixel (UI/UX) for web projects
4. Clean up worktrees: `git worktree remove ../.worktrees/{story-id}`
5. Sprint retrospective → update persona files

## Project Onboarding Checklist
When adding a new project to the orchestration system:
- [ ] Create Gitea repo/board for the project
- [ ] Add `.claude/agents/CLAUDE.{lead-persona}.md`
- [ ] Add dev agent persona files
- [ ] Add `.ui-baselines/manifest.json` (web projects)
- [ ] Add project-specific conventions to `.claude/conventions.md`
- [ ] Create initial backlog on Gitea from existing issues
```

**Step 2: Commit**

```bash
cd ~/projects/project-management
git commit --allow-empty -m "feat: add sprint-management skill"
```

---

### Task 5.2: Create Status Dashboard v0

**Files:**
- Create: `~/projects/project-management/dashboard/status.sh`

**Step 1: Write the terminal dashboard script**

```bash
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
```

**Step 2: Make executable**

```bash
chmod +x ~/projects/project-management/dashboard/status.sh
```

**Step 3: Test it runs**

```bash
~/projects/project-management/dashboard/status.sh
```

Expected: Shows header, "No Gitea connection" (until Gitea is set up), agent status, intake count.

**Step 4: Commit**

```bash
cd ~/projects/project-management
git add dashboard/status.sh
git commit -m "feat: add terminal status dashboard v0"
```

---

## Phase 6: Project Onboarding — dnd-tools Pilot

### Task 6.1: Onboard dnd-tools to the Orchestration System

**Files:**
- Create: `~/projects/dnd-tools/.claude/agents/CLAUDE.dev-lead.md`
- Create: `~/projects/dnd-tools/.ui-baselines/manifest.json`
- Modify: `~/projects/dnd-tools/.claude/conventions.md` (if exists, add orchestration section)

**Step 1: Create dev lead persona for dnd-tools**

Choose a D&D-themed persona name (fitting the project). Create the persona file with project-specific context.

**Step 2: Create UI baselines manifest**

Based on the dnd-tools website structure, define key pages and states to verify.

**Step 3: Create initial Gitea board**

Set up the dnd-tools project on Gitea with initial labels and any existing issues migrated.

**Step 4: Commit**

```bash
cd ~/projects/dnd-tools
git add .claude/agents/ .ui-baselines/
git commit -m "feat: onboard dnd-tools to orchestration system"
```

---

### Task 6.2: Onboard neuroscript-rs to the Orchestration System

**Files:**
- Modify: `~/projects/neuroscript-rs/.claude/agents/` (add persona memory files for existing agents)
- Create: Gitea board mirroring existing GitHub issues

**Step 1: Add persona memory files for existing agents**

The planner, implementer, and backlog-worker agents already exist. Add `CLAUDE.{persona}.md` files for each with their history from PROGRESS.md.

**Step 2: Mirror issues to Gitea**

Script to read existing GitHub issues and create corresponding Gitea issues.

**Step 3: Commit**

```bash
cd ~/projects/neuroscript-rs
git add .claude/agents/CLAUDE.*.md
git commit -m "feat: onboard neuroscript-rs to orchestration system with persona memory"
```

---

## Execution Order & Dependencies

```
Phase 1: Foundation (do first, everything depends on this)
  1.1 Gitea ──┐
  1.2 CLAUDE.md ──┤
  1.3 PM Agent ───┤── all independent, can parallelize
  1.4 Intake Skill ┤
  1.5 Ideas Inbox ─┘

Phase 2: Doc Pipeline (depends on Phase 1)
  2.1 Doc Agent ──┐
  2.2 Doc Skill ──┤── can parallelize
  2.3 Post-Merge Hook ┘

Phase 3: UI/UX (depends on Phase 1)
  3.1 UI/UX Agent ─┐── can parallelize
  3.2 UI Skill ────┘

Phase 4: Team Templates (depends on Phase 1)
  4.1 Dev Team Lead ─┐── can parallelize
  4.2 Test Agent ────┘

Phase 5: Dashboard & Sprint Skill (depends on Phase 1)
  5.1 Sprint Skill ─┐── can parallelize
  5.2 Dashboard v0 ─┘

Phase 6: Pilot Onboarding (depends on all above)
  6.1 dnd-tools ──┐── can parallelize
  6.2 neuroscript-rs ┘
```

Phases 2-5 are independent of each other and can be worked in parallel.
