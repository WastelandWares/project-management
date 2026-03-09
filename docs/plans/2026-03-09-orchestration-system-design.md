# Multi-Project AI Development Orchestration System

**Date:** 2026-03-09
**Status:** Approved
**Participants:** Thomas (user), Claude (design partner)

## Problem Statement

The neuroscript-rs project developed a battle-tested multi-agent workflow (planner, implementer, worktree isolation, CI guards, test-driven planning). However, several pain points remain:

1. **Documentation drift** — CLAUDE.md, changelog, and version numbers fall out of sync with reality after sprints
2. **Idea capture friction** — ideas arrive at random but there's no async intake pipeline; ideas get lost
3. **No UI/UX verification** — obvious visual/functional regressions aren't caught automatically
4. **Sprint planning overhead** — manual batching, worktree creation, agent coordination
5. **Lack of visibility** — no dashboard to see what all agents are doing across projects

## Core Principles

- **Nothing is discarded** — every idea is preserved, at minimum in an icebox tier
- **Agent personas matter** — themed names, individual memory files, longitudinal performance tracking
- **Incremental evolution** — build on working Claude Code primitives (agents, hooks, skills, worktrees), evolve toward a custom orchestration server
- **Wide-mouth funnel** — multiple intake channels, one source of truth
- **Human-gated merging** — agents work in drafts, only humans merge

## Architecture

### System Overview

```
┌─────────────────────────────────────────────────────┐
│                     Thomas / Hoyt                   │
│  (chat, Obsidian, file drops, Discord, GH issues)   │
└──────────────────────┬──────────────────────────────┘
                       ▼
┌─────────────────────────────────────────────────────┐
│              Project Manager Agent                  │
│  (shared across projects, single point of contact)  │
│  • Intake funnel processing                         │
│  • Issue refinement & triage                        │
│  • Sprint design & backlog grooming                 │
│  • CLAUDE.PM.md (own memory/learnings)              │
└───────┬──────────────────┬──────────────────────────┘
        ▼                  ▼
┌───────────────┐  ┌───────────────┐
│  Project A    │  │  Project B    │
│  Dev Team     │  │  Dev Team     │
└───────┬───────┘  └───────┬───────┘
        ▼                  ▼
┌─────────────────────────────────────────────────────┐
│              Per-Project Agent Team                  │
│                                                     │
│  Dev Team Lead ──┬── Test Agent                     │
│                  ├── Dev Agent 1..3                  │
│                  ├── UI/UX Agent                    │
│                  └── Documentation Agent            │
│                                                     │
│  Each agent has CLAUDE.{persona-name}.md            │
│  All work in isolated worktrees                     │
└─────────────────────────────────────────────────────┘
```

### Chain of Command

```
Thomas / Hoyt → Project Manager

Project Manager → Dev Team Lead (per project)
               → Documentation Agent

Dev Team Lead → Dev Agent 1..N
             → Test Agent
             → UI/UX Agent
             → claude-review (GitHub Actions)
             → Documentation Agent
```

### Scale Target

- 3-4 agents per project, 2-3 projects concurrent
- PM agent shared across all projects
- Local models handle low-difficulty, high-context tasks (summarization, meeting notes, intake pre-processing)

## Intake Funnel

### Channels

```
Thomas (chat/CLI) ──────┐
Thomas (Obsidian inbox) ┤
Thomas (file drop) ─────┤         ┌──────────┐           ┌──────────────┐
Hoyt (Discord) ─────────┼────────▶│ PM Agent │──────────▶│  Source of   │
Hoyt (meeting notes) ───┤         │          │           │  Truth (hub) │
GH Issues (direct) ─────┤         └──────────┘           └──────────────┘
NeuroScript outputs ────┘              │
                              Refinement steps:
                              • Raw → structured idea
                              • Estimate complexity
                              • Tag to project
                              • Flag if needs brainstorm
                              • Slot into backlog
```

### Meeting Decomposition

- Local model transcribes/summarizes meeting → Obsidian notes (already in progress)
- PM agent periodically scans Obsidian inbox, extracts actionable items
- Items needing clarification get flagged for next check-in, not guessed at

### Idea Preservation Policy

- Every idea gets an issue, no exceptions
- Tier labels: `now`, `next`, `later`, `icebox` — never `wontdo`
- Icebox items get periodic resurface prompts ("You had this idea 3 months ago — still interesting?")
- Raw phrasing preserved in issue body even after refinement adds structure

## Agent Personas

Each agent gets a `CLAUDE.{persona-name}.md` containing:

- **Identity** — themed name, role description, communication style
- **History** — projects/sprints worked on, notable contributions
- **Learnings** — patterns discovered, mistakes made
- **Performance log** — tasks completed, time-to-completion, review feedback trends

Per-agent memory files are self-managed by each agent. Documentation Agent aggregates learnings into shared conventions at end-of-sprint.

## Documentation Pipeline

### Post-Merge (automated via hook)

```
PR merges ─▶ Doc Agent triggers
            • Append changelog entry (from PR title + body)
            • Bump version if needed (semver rules)
            • Update CLAUDE.md module/file lists if structure changed
            • Commit + push doc updates
```

### End-of-Sprint (triggered by Dev Team Lead)

```
All PRs merged ─▶ Doc Agent runs reconciliation
                  • Diff CLAUDE.md against actual codebase
                  • Update architecture descriptions
                  • Reconcile stale references
                  • Collect learnings from each CLAUDE.{persona}.md
                  • Write sprint retrospective summary
                  • Tag release version
```

### CLAUDE.md Maintenance

- Doc Agent diffs what CLAUDE.md claims against what actually exists
- Proposes changes as a PR for human review (too important to auto-commit)
- Per-agent memory files are self-managed; Doc Agent aggregates learnings into shared conventions

## UI/UX Verification

### Agent: "Pixel"

```
Trigger: PR opened/updated for web-facing project

1. Spin up local dev server
2. Screenshot suite (key pages/states)
3. Compare against baseline screenshots
4. Console error scan
5. Viewport sweep (375px, 768px, 1024px, 1440px)
6. Basic interaction checks (clicks, navigation)
7. Report as PR comment with visual diffs
```

### Baseline Management

- Baselines stored in repo (`.ui-baselines/`)
- Updated when PR merges (becomes new truth)
- Visual diff threshold configurable per project

### Scope (v1)

**Catches:** layout breakage, console errors, broken navigation, responsive issues, unintended visual changes

**Doesn't attempt:** design critique, accessibility audits, performance profiling (future enhancements)

**Tools:** claude-in-chrome for browser automation; Playwright for headless/CI contexts

## Status Dashboard

### v0 — Terminal Dashboard (build first)

```
┌─ Dev Orchestrator ──────────────────────────────────┐
│                                                     │
│  neuroscript-rs          dnd-tools                  │
│  ├─ Sprint 4 [████████░░] 80%  ├─ Sprint 1 [██░░] │
│  ├─ Agents:                    ├─ Agents:           │
│  │  Ava (impl) ● task #42      │  Rex (impl) ●     │
│  │  Roy (impl) ● task #43      │  Pixel (ui) ◌     │
│  │  Vision (plan) ◌ idle       │                    │
│  ├─ Pending PRs: 2             ├─ Pending PRs: 0   │
│  └─ Last merge: 12m ago        └─ Last merge: 2h   │
│                                                     │
│  Intake Queue: 3 raw │ 2 refining │ 14 backlog     │
│  Icebox: 47 ideas                                   │
│  Local models: llama3 ● (meeting listener active)   │
└─────────────────────────────────────────────────────┘
```

Implementation: script polling agent status files + project hub API + process list. Could be Rust TUI (ratatui) or auto-refreshing HTML.

### v0.5 — NeuroScript Integration

Agent status classification, task priority scoring, sprint health assessment as bespoke NeuroScript neurons.

### v1 — Web Dashboard (Approach B evolution)

- Real-time via WebSocket from orchestration server
- Agent logs streaming, sprint burndown charts
- Idea pipeline visualization, click-through to issues/PRs

## Local Model Integration

- **Meeting transcription/summarization** (already in progress)
- **Intake pre-processing** (structuring raw notes into rough issue format)
- **Context digestion** (summarizing large diffs, long conversations)
- **NeuroScript inference** for custom classification/routing tasks
- Hardware: M2 Max 32GB with MPS acceleration

## Project Structure

### Global Configuration (~/.claude/)

```
~/.claude/
├── agents/
│   ├── project-manager.md        # Shared PM agent
│   ├── dev-team-lead.md          # Template for per-project leads
│   ├── documentation-agent.md    # Doc pipeline agent
│   └── ui-ux-agent.md            # "Pixel"
├── skills/
│   ├── intake-processing/        # Funnel logic
│   ├── doc-pipeline/             # Post-merge + end-of-sprint
│   ├── ui-verification/          # Screenshot/console/viewport
│   └── sprint-management/        # Planning, batching, tracking
├── hooks/
│   ├── post-merge-docs.sh        # Trigger doc updates
│   └── idea-intake-scan.sh       # Periodic inbox scan
└── CLAUDE.md                     # Global conventions
```

### Per-Project Repository

```
repo/
├── .claude/
│   ├── agents/
│   │   ├── CLAUDE.dev-lead.md    # Lead persona for this project
│   │   ├── CLAUDE.{persona}.md   # Each agent's memory file
│   │   └── ...
│   ├── settings.json             # Project hooks
│   └── conventions.md            # Project-specific conventions
├── .ui-baselines/                # Screenshot baselines (web projects)
└── docs/plans/                   # Design docs
```

## Evolution Path

**Phase A (now):** Build on Claude Code primitives — agents, hooks, skills, worktrees. Self-hosted Gitea for project management hub.

**Phase B (future):** Custom orchestration server (Rust or Python) using Claude SDK / agent SDK. REST API, WebSocket dashboard, programmatic agent lifecycle management, resource-aware scheduling.

The transition happens when the system proves its value and the limitations of shell scripts + hooks become the bottleneck.
