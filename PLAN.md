# Volunteer Coordination Pipeline

## Overview

A multi-agent pipeline that manages the full volunteer lifecycle — from screening applications and matching volunteers to opportunities, through onboarding packet generation, shift scheduling, and impact reporting. The pipeline takes raw volunteer applications, validates and screens them, matches volunteers to available opportunities based on skills and preferences, generates personalized onboarding materials, builds optimized shift schedules, and produces program impact reports.

**Vertical:** Nonprofit Operations
**Key AO Features:** Multi-agent pipeline, decision contracts, scheduled workflows, rework loops, output contracts, command phases, model variety

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **application-screener** | claude-sonnet-4-6 | Reviews volunteer applications, verifies completeness, flags concerns, renders screening verdicts |
| **opportunity-matcher** | claude-sonnet-4-6 | Matches approved volunteers to open opportunities based on skills, availability, location, and preferences |
| **onboarding-writer** | claude-sonnet-4-6 | Generates personalized onboarding packets — welcome letters, role guides, policy summaries, training checklists |
| **shift-scheduler** | claude-haiku-4-5 | Builds weekly/monthly shift schedules balancing coverage needs, volunteer availability, and fairness |
| **match-reviewer** | claude-sonnet-4-6 | Reviews volunteer-opportunity matches for quality; decides approve, rework, or reject |
| **impact-reporter** | claude-haiku-4-5 | Compiles program-wide impact reports — hours served, retention rates, satisfaction, recognition |

---

## Phase Pipeline

### Phase 1: `ingest-applications`
- **Mode:** command
- **What:** Validates and normalizes raw volunteer applications from `data/applications.csv`. Checks required fields (name, email, skills, availability, interests) and writes `data/validated-applications.json`.
- **Script:** `scripts/ingest.sh`

### Phase 2: `screen-applications`
- **Mode:** agent
- **Agent:** application-screener
- **What:** Reviews each validated application for completeness, red flags (scheduling conflicts, skill mismatches), and suitability. Reads screening criteria from `config/screening-criteria.yaml`. Produces a per-applicant verdict.
- **Decision Contract:**
  - `verdict`: `approve` | `waitlist` | `decline`
  - `reasoning`: Evidence-based explanation for each applicant
  - `applicants`: Array of `{ name, email, verdict, reasoning, notes }`
- **Routing:**
  - `approve` — advance to matching
  - `waitlist` — skip to reporting (tracked for future openings)
  - `decline` — skip to reporting
- **MCP:** filesystem, sequential-thinking
- **Writes:** `data/screened-applications.json`

### Phase 3: `match-volunteers`
- **Mode:** agent
- **Agent:** opportunity-matcher
- **What:** Reads approved volunteers and open opportunities from `data/opportunities.json`. Matches based on: skill alignment, schedule compatibility, location/remote preference, interest alignment, and team composition needs. Produces ranked match assignments.
- **MCP:** filesystem, sequential-thinking
- **Writes:** `data/match-assignments.json`

### Phase 4: `review-matches`
- **Mode:** agent
- **Agent:** match-reviewer
- **What:** Reviews proposed matches for quality — checks for coverage gaps, overloaded volunteers, skill mismatches, and scheduling conflicts.
- **Decision Contract:**
  - `verdict`: `approve` | `rework` | `reject`
  - `reasoning`: Specific feedback on match quality issues
- **Routing:**
  - `approve` — advance to onboarding
  - `rework` — loop back to `match-volunteers` (max 3 attempts)
  - `reject` — skip to reporting with mismatch notes
- **MCP:** filesystem

### Phase 5: `generate-onboarding`
- **Mode:** agent
- **Agent:** onboarding-writer
- **What:** For each matched volunteer, generates a personalized onboarding packet including: welcome letter, role-specific guide, policies and expectations, training checklist, emergency contacts, and first-day instructions. Reads templates from `templates/` and personalizes based on the volunteer's assignment.
- **MCP:** filesystem, sequential-thinking
- **Writes:** `output/onboarding-packets/<name>.md` per volunteer

### Phase 6: `build-schedule`
- **Mode:** agent
- **Agent:** shift-scheduler
- **What:** Reads match assignments and volunteer availability to build optimized shift schedules. Balances: minimum coverage per shift, maximum hours per volunteer, equitable distribution, preference alignment. Reads constraints from `config/scheduling-rules.yaml`. Outputs weekly schedule grid and per-volunteer calendars.
- **MCP:** filesystem
- **Writes:** `output/schedules/weekly-schedule.json`, `output/schedules/volunteer-calendars/`

### Phase 7: `generate-impact-report`
- **Mode:** agent
- **Agent:** impact-reporter
- **What:** Compiles a comprehensive program impact report: total applicants processed, approval/waitlist/decline rates, match quality scores, coverage metrics, hours projected, volunteer diversity stats, and recognition highlights. Reads all pipeline data and writes the final report.
- **MCP:** filesystem
- **Writes:** `output/impact-report.md`

---

## Workflows

### 1. `full-coordination` (default)
Full end-to-end pipeline from raw applications to onboarding packets, shift schedules, and impact report.

```
ingest-applications
  -> screen-applications
     [waitlist/decline -> generate-impact-report]
  -> match-volunteers
  -> review-matches
     [rework -> match-volunteers, max 3]
     [reject -> generate-impact-report]
  -> generate-onboarding
  -> build-schedule
  -> generate-impact-report
```

### 2. `weekly-scheduling`
Scheduled weekly — rebuilds shift schedules for the upcoming week based on current assignments and any availability changes.

```
build-schedule
  -> generate-impact-report
```

### 3. `monthly-reporting`
Scheduled monthly — produces a comprehensive impact report across the full program.

```
generate-impact-report
```

### 4. `new-batch-matching`
Focused workflow for matching a new batch of pre-screened volunteers to opportunities.

```
match-volunteers
  -> review-matches
     [rework -> match-volunteers, max 3]
  -> generate-onboarding
  -> build-schedule
```

---

## Schedules

| Schedule | Cron | Workflow | Purpose |
|---|---|---|---|
| `weekly-scheduling` | `0 8 * * 1` | weekly-scheduling | Monday 8 AM — rebuild shift schedules for the week |
| `monthly-impact` | `0 9 1 * *` | monthly-reporting | 1st of month 9 AM — full program impact report |

---

## MCP Servers

| Server | Purpose |
|---|---|
| `filesystem` | Read/write applications, match data, onboarding packets, schedules, reports |
| `sequential-thinking` | Structured reasoning for screening decisions, match optimization, onboarding personalization |

---

## Directory Structure

```
examples/volunteer-coordinator/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   ├── schedules.yaml
│   └── mcp-servers.yaml
├── config/
│   ├── screening-criteria.yaml       # Application screening rules and red flags
│   ├── scheduling-rules.yaml         # Min coverage, max hours, fairness constraints
│   └── program-config.yaml           # Org details, opportunity types, volunteer roles
├── data/
│   ├── applications.csv              # Raw input: volunteer applications
│   ├── opportunities.json            # Open volunteer opportunities with requirements
│   ├── validated-applications.json   # (generated) Normalized applications
│   ├── screened-applications.json    # (generated) Screening verdicts per applicant
│   └── match-assignments.json        # (generated) Volunteer-opportunity matches
├── templates/
│   ├── welcome-letter.md             # Template for onboarding welcome letter
│   ├── role-guide.md                 # Template for role-specific instructions
│   ├── training-checklist.md         # Template for new volunteer training checklist
│   └── impact-report.md             # Template for program impact report
├── scripts/
│   └── ingest.sh                     # Validates and normalizes applications.csv
├── output/
│   ├── onboarding-packets/           # (generated) Personalized onboarding per volunteer
│   ├── schedules/
│   │   ├── weekly-schedule.json      # (generated) Master shift schedule
│   │   └── volunteer-calendars/      # (generated) Per-volunteer schedule
│   └── impact-report.md             # (generated) Program impact report
├── PLAN.md
├── CLAUDE.md
└── README.md
```

---

## Features Demonstrated

- [x] **Multi-agent pipeline** — 6 specialized agents with distinct models and roles
- [x] **Decision contracts** — Screening verdicts (approve/waitlist/decline) and match review (approve/rework/reject)
- [x] **Phase routing** — Waitlisted/declined applicants skip to reporting; rejected matches skip to reporting
- [x] **Rework loops** — Match review can loop back up to 3 times
- [x] **Scheduled workflows** — Weekly shift rebuilds and monthly impact reports
- [x] **Multiple workflow variants** — Full pipeline, weekly scheduling, monthly reporting, batch matching
- [x] **Output contracts** — Structured JSON matches, onboarding packets, schedule grids
- [x] **Command phases** — Data ingestion via bash script
- [x] **Model variety** — Sonnet for screening/matching/writing, Haiku for scheduling/reporting

---

## Design Decisions

1. **Separate screener and matcher agents**: Screening is a judgment call about suitability (benefits from Sonnet's nuance); matching is an optimization problem that needs different reasoning. Keeping them separate ensures screening decisions aren't biased by available openings.

2. **Match reviewer is a dedicated agent**: Unlike the donor-prospector where the readiness reviewer doubles as outreach reviewer, volunteer matching is complex enough to warrant a specialized review step — coverage gaps and scheduling conflicts require dedicated attention.

3. **Three-verdict screening contract**: `approve` vs `waitlist` vs `decline` — waitlisted volunteers aren't rejected, they're tracked for future openings. This is critical for nonprofit volunteer programs where relationships matter.

4. **Shift scheduler uses Haiku**: Schedule building is constraint-satisfaction, not creative writing. Haiku handles it fast and consistently, keeping costs down for a task that runs weekly.

5. **Weekly scheduling as a separate workflow**: Volunteer availability changes constantly. A lightweight weekly schedule rebuild (without re-screening or re-matching) keeps operations current without full pipeline overhead.

6. **Onboarding before scheduling**: Volunteers receive their materials before seeing their schedule. This mirrors real-world best practice — you understand your role before you know when you're working.
