# Ralph (Claude Code Edition)

Ralph is an autonomous AI agent loop that repeatedly executes Claude Code until all PRD items are completed.

Adapted from [snarktank/ralph](https://github.com/snarktank/ralph) to use **Claude Code CLI**.

## Prerequisites

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) installed and authenticated
- `jq` installed (`brew install jq` on macOS)
- A git repository for your project
- (Optional) `gh` CLI for auto-PR creation

## Quick Start

```bash
# 1. Copy Ralph to your project
cp -r ralph.sh prompt.md scripts/ skills/ your-project/

# 2. Run Ralph (will trigger setup wizard on first run)
./ralph.sh 10
```

On first run, Ralph will detect missing configuration and offer to run the setup wizard:

```
╔═══════════════════════════════════════════════════════════╗
║  ⚙️  Ralph needs to be configured for this project         ║
╚═══════════════════════════════════════════════════════════╝

Ralph can help you set up:
  • GitHub integration (auto-push, auto-PR)
  • Database connections (Supabase, PlanetScale, etc.)
  • API integrations (Stripe, Resend, etc.)
  • Environment file generation

Run setup wizard now? [Y/n]:
```

## Setup Options

### Option 1: Interactive Setup Wizard (Recommended)

Run the setup wizard directly:

```bash
./scripts/ralph/init.sh
```

Or trigger via Claude:

```
setup ralph
```

The wizard will guide you through configuring:
- **Project basics** - name, type, description
- **GitHub integration** - auto-push, auto-PR
- **Database** - Supabase, PlanetScale, Turso, etc.
- **APIs** - Stripe, Resend, OpenAI, custom

### Option 2: Manual Configuration

Create `.ralph/config.json` manually (see `.ralph/config.example.json` for reference).

### Option 3: Skip Setup

You can skip setup and Ralph will work in local-only mode (no auto-push, no database integration).

## File Structure

```
your-project/
├── ralph.sh                  # Main script (can run from root)
├── prompt.md                 # Instructions for each iteration
├── prd.json                  # Your PRD in Ralph format (generated)
├── progress.txt              # Auto-generated: progress history
├── AGENTS.md                 # Project patterns and gotchas
├── .ralph/
│   ├── config.json           # Your configuration (gitignored)
│   ├── config.example.json   # Example configuration
│   └── config.schema.json    # Configuration schema
├── tasks/
│   └── prd-*.md              # Markdown PRDs (source)
├── scripts/
│   └── ralph/
│       ├── ralph.sh          # Main script (alternate location)
│       ├── prompt.md         # Instructions for each iteration
│       ├── init.sh           # Setup wizard
│       ├── db-providers.sh   # Database abstraction
│       ├── .last-branch      # Auto-generated: branch tracking
│       └── archive/          # Auto-generated: previous runs
├── skills/
│   ├── prd/
│   │   └── SKILL.md          # PRD generation skill
│   ├── ralph-converter/
│   │   └── SKILL.md          # PRD to JSON converter
│   └── onboard/
│       └── SKILL.md          # Setup/onboarding skill
└── .claude/
    └── skills/               # Project-local skills (alternative)
```

## Configuration

### `.ralph/config.json`

Stores all project configuration including credentials (gitignored):

```json
{
  "version": "1.0",
  "project": {
    "name": "My Project",
    "type": "nodejs",
    "description": "A Next.js app with Supabase"
  },
  "git": {
    "enabled": true,
    "autoCommit": true,
    "autoPush": true,
    "remote": "origin",
    "repoUrl": "https://github.com/user/repo",
    "createPR": true,
    "prBaseBranch": "main"
  },
  "database": {
    "provider": "supabase",
    "autoMigrate": true,
    "supabase": {
      "projectUrl": "https://xxx.supabase.co",
      "projectRef": "xxx",
      "anonKey": "eyJ...",
      "serviceRoleKey": "eyJ..."
    }
  },
  "apis": {
    "stripe": {
      "enabled": true,
      "secretKey": "sk_...",
      "publishableKey": "pk_..."
    }
  },
  "env": {
    "autoGenerate": true,
    "mappings": {
      "DATABASE_URL": "database.connectionString",
      "STRIPE_SECRET_KEY": "apis.stripe.secretKey"
    }
  }
}
```

### Supported Database Providers

| Provider | CLI Support | Features |
|----------|-------------|----------|
| Supabase | `supabase` | Type generation, migrations |
| PlanetScale | `pscale` | Branch deploys |
| Turso | `turso` | Edge SQLite |
| Neon | - | Serverless Postgres |
| PostgreSQL | `psql` | Direct connection |
| MySQL | `mysql` | Direct connection |
| SQLite | `sqlite3` | Local file |

### Supported API Integrations

- **Stripe** - Payments (secret key, publishable key, webhook secret)
- **Resend** - Email (API key, from address)
- **OpenAI** - AI/LLM (API key, organization)
- **Custom** - Any API with base URL and key

## Complete Workflow

### Step 1: Setup (First Time Only)

```bash
./ralph.sh  # Will prompt for setup
# or
./scripts/ralph/init.sh
```

### Step 2: Generate PRD with Skill

```
Load the prd skill and create a PRD for:
[Your feature description]
```

The skill will ask clarifying questions and generate a structured PRD at `tasks/prd-[name].md`.

### Step 3: Convert PRD to Ralph format

```
Load the ralph-converter skill and convert tasks/prd-[name].md to prd.json
```

This creates `prd.json` with structured user stories for autonomous execution.

### Step 4: Run Ralph

```bash
./ralph.sh 10  # 10 max iterations
```

Ralph will:
1. Create branch if defined in PRD
2. Choose highest priority story with `passes: false`
3. Implement that single story
4. Run quality checks (typecheck, tests)
5. Commit if checks pass
6. **Auto-push to GitHub** (if configured)
7. Update `prd.json` marking `passes: true`
8. Add learnings to `progress.txt`
9. Repeat until complete or max iterations reached
10. **Auto-create PR** (if configured)

### Status Display

```
╔═══════════════════════════════════════════════════════════╗
║               🚂 Ralph Wiggum Agent Loop                  ║
╠═══════════════════════════════════════════════════════════╣
║  Max iterations : 10
║  Model          : claude-opus-4-5-20251101
║  Tools          : Edit,Bash,Write,Read
║  PRD            : prd.json
║  Progress       : progress.txt
║  Auto-push      : ✓ enabled
║  Auto-PR        : ✓ enabled (to main)
╚═══════════════════════════════════════════════════════════╝
```

## Included Skills

### PRD Skill (`skills/prd/`)

Generates structured PRDs from feature descriptions.

**Triggers:**
- "create a prd"
- "write a prd for..."
- "help me spec out..."

**Output:** `tasks/prd-[feature-name].md`

### Ralph Converter Skill (`skills/ralph-converter/`)

Converts markdown PRDs to `prd.json` format.

**Triggers:**
- "convert this prd"
- "create prd.json from this"
- "ralph json"

**Output:** `prd.json`

### Onboard Skill (`skills/onboard/`)

Interactive setup wizard for configuring Ralph.

**Triggers:**
- "setup ralph"
- "initialize ralph"
- "configure ralph"
- "connect github"
- "setup database"

**Output:** `.ralph/config.json`, `.env`

## GitHub Integration

When configured, Ralph will:

1. **Auto-push** commits after each successful iteration
2. **Auto-create PR** when all stories are complete

### Setup

During onboarding, provide:
- Repository URL (e.g., `https://github.com/user/repo`)
- Enable auto-push (Y/n)
- Enable auto-PR (Y/n)
- Base branch for PRs (default: `main`)

### Requirements

- Git remote configured
- `gh` CLI for PR creation (`brew install gh`)
- Authenticated: `gh auth login`

## Database Integration

Ralph can manage database connections and generate environment variables.

### Supabase Example

```bash
# During setup, provide:
# - Project URL
# - Project Ref
# - Anon Key
# - Service Role Key

# Ralph will:
# 1. Store in .ralph/config.json
# 2. Generate .env with proper variables
# 3. Enable migrations if requested
```

### Using Database Functions

```bash
# Source the database providers
source scripts/ralph/db-providers.sh

# Check status
db_status

# Get connection string
db_get_connection_string

# Run migrations (auto-detects Prisma, Drizzle, Alembic, etc.)
db_run_migrations

# Supabase-specific
supabase_gen_types
```

## Environment Variables

### Runtime Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `RALPH_MODEL` | `claude-opus-4-5-20251101` | Claude model to use |
| `RALPH_TOOLS` | `Edit,Bash,Write,Read` | Allowed tools |

```bash
# Different model
RALPH_MODEL=claude-sonnet-4-20250514 ./ralph.sh 20

# Restricted tools (no bash)
RALPH_TOOLS="Edit,Read,Write" ./ralph.sh 10
```

### Auto-Generated `.env`

When configured, Ralph generates `.env` from your config:

```bash
# Generated by Ralph onboarding
NEXT_PUBLIC_SUPABASE_URL=https://xxx.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
SUPABASE_SERVICE_ROLE_KEY=eyJ...
STRIPE_SECRET_KEY=sk_...
```

## Key Concepts

### Each Iteration = Clean Context

Each iteration is a **new Claude instance** with no memory of previous iterations. Memory persists only via:

- Git history (previous commits)
- `progress.txt` (learnings)
- `prd.json` (story status)
- `AGENTS.md` (project patterns)

### Small Tasks

Each story must be completable in one iteration. If too large, Claude runs out of context.

**Right size:**
- Add DB column and migration
- Add UI component to existing page
- Create an API endpoint

**Too large (split these):**
- "Build the entire dashboard"
- "Add authentication"

### AGENTS.md is Critical

Ralph updates `AGENTS.md` with learnings. Claude automatically reads this in future iterations.

### Termination Signals

- `<promise>COMPLETE</promise>`: All stories have `passes: true`
- `<promise>STUCK</promise>`: Ralph is blocked and needs human help

## Debugging

```bash
# Current story status
cat prd.json | jq '.userStories[] | {id, title, passes}'

# View configuration
cat .ralph/config.json | jq '.'

# Learnings from previous iterations
cat progress.txt

# Git history
git log --oneline -10

# Reconfigure
./scripts/ralph/init.sh --force
```

## Security

- `.ralph/config.json` is **gitignored** (contains secrets)
- `.env` is **gitignored**
- Never commit API keys or database passwords
- Use environment variables in CI/CD

## Credits

- Original pattern: [Geoffrey Huntley](https://ghuntley.com/ralph/)
- Amp implementation: [snarktank/ralph](https://github.com/snarktank/ralph)
- Reference skills: [snarktank/amp-skills](https://github.com/snarktank/amp-skills)
- Claude Code adaptation: This version
