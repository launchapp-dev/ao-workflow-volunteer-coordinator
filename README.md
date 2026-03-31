# Volunteer Coordinator

Automates the full volunteer lifecycle for a nonprofit — screen applications, match volunteers to opportunities, generate personalized onboarding packets, build shift schedules, and compile program impact reports.

## Workflow Diagram

```
                    applications.csv
                          |
                  [ingest-applications]
                    (command phase)
                          |
                          v
                [screen-applications]
                  application-screener
                          |
               +----------+----------+
               |          |          |
           approve     waitlist   decline
               |          |          |
               v          +--> [generate-impact-report]
        [match-volunteers]
          opportunity-matcher
               |
               v
          [review-matches]
           match-reviewer
               |
      +--------+--------+
      |        |        |
   approve   rework  reject
      |      (x3)       |
      |        |        +--> [generate-impact-report]
      |        v
      |  [match-volunteers]
      |        |
      v        v
  [generate-onboarding]
    onboarding-writer
         |
         v
   [build-schedule]
    shift-scheduler
         |
         v
[generate-impact-report]
    impact-reporter
         |
         v
   output/impact-report.md
```

## Quick Start

```bash
cd workflows/volunteer-coordinator
ao daemon start

# Run the full pipeline
ao queue enqueue \
  --title "volunteer-coordinator" \
  --description "Process spring 2026 volunteer applications" \
  --workflow-ref full-coordination

# Watch progress
ao daemon stream --pretty
```

## Agents

| Agent | Model | Role |
|---|---|---|
| **application-screener** | claude-sonnet-4-6 | Reviews each application against screening criteria; renders approve/waitlist/decline verdicts |
| **opportunity-matcher** | claude-sonnet-4-6 | Scores and matches approved volunteers to open opportunities by skills, schedule, and interest |
| **match-reviewer** | claude-sonnet-4-6 | Quality-controls proposed matches; checks coverage gaps, scheduling conflicts, and skill alignment |
| **onboarding-writer** | claude-sonnet-4-6 | Creates personalized welcome letters, role guides, training checklists, and first-day instructions |
| **shift-scheduler** | claude-haiku-4-5 | Builds optimized weekly shift schedules respecting coverage minimums and volunteer hour caps |
| **impact-reporter** | claude-haiku-4-5 | Aggregates pipeline data into comprehensive program impact reports for stakeholders |

## Workflows

| Workflow | Trigger | Purpose |
|---|---|---|
| `full-coordination` | On-demand | End-to-end pipeline: ingest → screen → match → onboard → schedule → report |
| `weekly-scheduling` | Mondays 8 AM | Rebuild shift schedules for the upcoming week |
| `monthly-reporting` | 1st of month 9 AM | Compile full program impact report |
| `new-batch-matching` | On-demand | Match a pre-screened batch of volunteers to open opportunities |

## AO Features Demonstrated

- **Multi-agent pipeline** — 6 specialized agents with distinct responsibilities and models
- **Decision contracts** — Screening (approve/waitlist/decline) and match review (approve/rework/reject) with enforced structured verdicts
- **Phase routing** — Waitlisted/declined applicants route directly to reporting; rejected matches skip to reporting
- **Rework loops** — Match review loops back to matcher up to 3 times with specific fix instructions
- **Scheduled workflows** — Autonomous weekly schedule rebuilds and monthly impact reports via cron
- **Multiple workflow variants** — Full pipeline, lightweight weekly and monthly variants, batch matching
- **Command phases** — Data ingestion via bash + Python script for CSV normalization
- **Output contracts** — Structured JSON at each stage; validated before advancing
- **Model variety** — Sonnet for reasoning-heavy tasks (screening, matching, writing), Haiku for structured output tasks (scheduling, reporting)

## Requirements

**No external API keys required** — this pipeline uses only local filesystem operations.

**MCP Servers (auto-installed via npx):**
- `@modelcontextprotocol/server-filesystem` — file read/write for all agents
- `@modelcontextprotocol/server-sequential-thinking` — structured reasoning for screening and matching

**System Requirements:**
- Node.js 18+ (for npx MCP servers)
- Python 3.8+ (for ingest.sh CSV processing)
- `ao` CLI installed and daemon configured

## Input Files

| File | Purpose |
|---|---|
| `data/applications.csv` | Raw volunteer applications — edit this to add new applicants |
| `data/opportunities.json` | Open volunteer opportunities — update as roles open/close |
| `config/screening-criteria.yaml` | Screening rules, minimum requirements, automatic disqualifiers |
| `config/scheduling-rules.yaml` | Coverage minimums, hour caps, fairness constraints |
| `config/program-config.yaml` | Organization details, contacts, policies |

## Generated Outputs

| File/Directory | Contents |
|---|---|
| `data/validated-applications.json` | Normalized applications with validation flags |
| `data/screened-applications.json` | Per-applicant verdicts from screening agent |
| `data/match-assignments.json` | Volunteer-opportunity match assignments with scores |
| `output/onboarding-packets/*.md` | Personalized onboarding packets per volunteer |
| `output/schedules/weekly-schedule.json` | Master shift schedule grid |
| `output/schedules/volunteer-calendars/*.json` | Per-volunteer shift calendars |
| `output/impact-report.md` | Program impact report for stakeholders |

## Customization

1. **Add new applications** — append rows to `data/applications.csv` and re-run
2. **Update opportunities** — edit `data/opportunities.json` and run `new-batch-matching`
3. **Adjust screening rules** — edit `config/screening-criteria.yaml`
4. **Change scheduling constraints** — edit `config/scheduling-rules.yaml`
5. **Update organization details** — edit `config/program-config.yaml`
