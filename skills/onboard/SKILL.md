---
name: onboard
description: Initialize and configure Ralph for a new project. Sets up GitHub integration, database connections, API keys, and generates environment files. Use when first setting up Ralph or when adding new integrations.
triggers:
  - setup ralph
  - initialize ralph
  - onboard this project
  - configure ralph
  - ralph setup
  - init ralph
  - connect github
  - setup database
  - add integration
---

# Ralph Onboarding Skill

Interactive setup wizard for configuring Ralph on a new project. This skill guides users through connecting GitHub, databases, and external APIs so Ralph can work autonomously.

## When to Use

- First time setting up Ralph on a project
- Adding a new integration (GitHub, Supabase, Stripe, etc.)
- Reconfiguring existing integrations
- Generating or updating `.env` files from config

## Configuration File

All settings are stored in `.ralph/config.json` (gitignored by default).

**Schema:** `.ralph/config.schema.json`
**Example:** `.ralph/config.example.json`

## Onboarding Flow

### Step 0: Check Existing Configuration

First, check if `.ralph/config.json` exists:

```bash
# Check for existing config
if [ -f ".ralph/config.json" ]; then
  # Config exists - ask what to do
fi
```

**If config exists:**
```
I found an existing Ralph configuration.

What would you like to do?
A) View current configuration
B) Update specific settings (GitHub, database, APIs)
C) Reset and start fresh
D) Generate .env file from current config
```

**If no config exists:**
```
Welcome to Ralph! Let's set up your project for autonomous development.

I'll ask you a few questions to configure:
1. Project basics
2. GitHub integration (for auto-push and PRs)
3. Database connection (optional)
4. External APIs (optional)

You can skip any section and add it later.

Ready? Let's start!
```

### Step 1: Project Basics

**Detect automatically where possible:**

```bash
# Detect project type
if [ -f "package.json" ]; then
  PROJECT_TYPE="nodejs"
elif [ -f "pyproject.toml" ] || [ -f "requirements.txt" ]; then
  PROJECT_TYPE="python"
elif [ -f "go.mod" ]; then
  PROJECT_TYPE="go"
elif [ -f "Cargo.toml" ]; then
  PROJECT_TYPE="rust"
else
  PROJECT_TYPE="other"
fi

# Detect project name
if [ -f "package.json" ]; then
  PROJECT_NAME=$(jq -r '.name' package.json)
fi
```

**Questions:**

```
PROJECT BASICS
==============

I detected this is a [nodejs/python/go/rust] project.

1. Project name?
   Detected: [name from package.json]
   (Press Enter to accept or type a new name)

2. Brief description (1-2 sentences)?
```

### Step 2: GitHub Integration

**Check git status:**

```bash
# Check if git is initialized
if [ -d ".git" ]; then
  REMOTE_URL=$(git remote get-url origin 2>/dev/null || echo "")
fi
```

**Questions:**

```
GITHUB INTEGRATION
==================

This enables Ralph to:
- Push commits automatically after each iteration
- Create pull requests when work is complete
- Keep your remote repository in sync

Current git status:
- Repository: [initialized/not initialized]
- Remote URL: [url or "not configured"]
```

**If no remote:**
```
Would you like to set up GitHub integration?

1. Enter your GitHub repository URL:
   (e.g., https://github.com/username/repo)
   Or press Enter to skip

2. Auto-push commits after each iteration?
   A) Yes - push after each successful story (Recommended)
   B) No - keep commits local, I'll push manually

3. Auto-create PR when all stories complete?
   A) Yes - create PR to [main/master] branch (Recommended)
   B) No - I'll create PRs manually

4. What's your base branch for PRs?
   (default: main)
```

**If remote exists:**
```
I found an existing remote: [url]

1. Use this repository for Ralph?
   A) Yes, use [url]
   B) No, I want to use a different repository

2. Auto-push commits after each iteration?
   A) Yes (Recommended)
   B) No

3. Auto-create PR when all stories complete?
   A) Yes (Recommended)
   B) No
```

### Step 3: Database Configuration

**Questions:**

```
DATABASE CONFIGURATION
======================

Does your project need a database?

A) Supabase (Recommended for new projects)
B) PlanetScale (MySQL)
C) Turso (SQLite edge)
D) Neon (Postgres)
E) Direct PostgreSQL connection
F) Direct MySQL connection
G) SQLite (local file)
H) Skip - no database needed
```

#### Supabase Flow

```
SUPABASE SETUP
==============

I'll need a few details from your Supabase dashboard.
Go to: https://supabase.com/dashboard/project/[your-project]/settings/api

1. Project URL:
   (e.g., https://xxxxx.supabase.co)

2. Project Reference ID:
   (Found in project settings - the xxxxx part of your URL)

3. Anon/Public Key:
   (Safe to expose in frontend)

4. Service Role Key:
   (Keep secret - used for admin operations)

5. Database Password (optional):
   (For direct Postgres connection)

Would you like Ralph to auto-run migrations?
A) Yes - run migrations automatically when schema changes
B) No - I'll run migrations manually
```

#### PlanetScale Flow

```
PLANETSCALE SETUP
=================

1. Organization name:

2. Database name:

3. Branch (default: main):

4. Connection credentials:
   Host:
   Username:
   Password:
```

#### Turso Flow

```
TURSO SETUP
===========

1. Database URL:
   (e.g., libsql://your-db-your-org.turso.io)

2. Auth Token:
```

### Step 4: External APIs (Optional)

```
EXTERNAL API INTEGRATIONS
=========================

Would you like to configure any external APIs?
(Select all that apply, or press Enter to skip)

[ ] Stripe - Payment processing
[ ] Resend - Email delivery
[ ] OpenAI - AI/LLM features
[ ] Custom API - Other services
```

#### Stripe Flow

```
STRIPE SETUP
============

Get your keys from: https://dashboard.stripe.com/apikeys

1. Secret Key (sk_test_... or sk_live_...):

2. Publishable Key (pk_test_... or pk_live_...):

3. Webhook Secret (optional - whsec_...):
   Get from: https://dashboard.stripe.com/webhooks
```

#### Resend Flow

```
RESEND SETUP
============

Get your API key from: https://resend.com/api-keys

1. API Key (re_...):

2. Default "From" email:
   (e.g., noreply@yourapp.com)
```

#### Custom API Flow

```
CUSTOM API SETUP
================

1. API name (for reference):

2. Base URL:
   (e.g., https://api.example.com/v1)

3. API Key (if needed):

4. Additional headers? (JSON format, optional):
   (e.g., {"X-Custom-Header": "value"})

Add another custom API? (y/n)
```

### Step 5: Environment File Generation

```
ENVIRONMENT CONFIGURATION
=========================

Ralph can automatically generate your .env file from the configuration.

1. Generate .env file now?
   A) Yes - create .env with all configured values (Recommended)
   B) No - I'll manage .env manually

2. Use an existing template?
   A) Use .env.example if it exists
   B) Generate fresh (no template)
```

**Generate mapping suggestions:**

Based on the configured integrations, suggest standard env var names:

```javascript
// Example mappings for Next.js + Supabase + Stripe
{
  "NEXT_PUBLIC_SUPABASE_URL": "database.supabase.projectUrl",
  "NEXT_PUBLIC_SUPABASE_ANON_KEY": "database.supabase.anonKey",
  "SUPABASE_SERVICE_ROLE_KEY": "database.supabase.serviceRoleKey",
  "DATABASE_URL": "database.connectionString",
  "STRIPE_SECRET_KEY": "apis.stripe.secretKey",
  "NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY": "apis.stripe.publishableKey"
}
```

### Step 6: Summary & Confirmation

```
CONFIGURATION SUMMARY
=====================

Project: [name] ([type])
Description: [description]

GitHub:
  Repository: [url]
  Auto-push: [yes/no]
  Auto-PR: [yes/no]

Database:
  Provider: [supabase/planetscale/none]
  Auto-migrate: [yes/no]

APIs:
  - Stripe: [configured/not configured]
  - Resend: [configured/not configured]
  - Custom: [N configured]

Environment:
  .env will be generated: [yes/no]

Save this configuration? (y/n)
```

## Output Files

After onboarding completes:

### 1. `.ralph/config.json`

```json
{
  "version": "1.0",
  "project": {
    "name": "...",
    "type": "...",
    "description": "..."
  },
  "git": { ... },
  "database": { ... },
  "apis": { ... },
  "env": { ... },
  "onboarding": {
    "completed": true,
    "completedAt": "2025-01-10T...",
    "skippedSections": []
  }
}
```

### 2. `.env` (if opted in)

Generated from config mappings:

```bash
# Generated by Ralph onboarding
# Do not edit directly - update .ralph/config.json and regenerate

NEXT_PUBLIC_SUPABASE_URL=https://xxxxx.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
SUPABASE_SERVICE_ROLE_KEY=eyJ...
STRIPE_SECRET_KEY=sk_test_...
```

### 3. Updated `.gitignore`

Ensure sensitive files are ignored:

```gitignore
# Ralph config (contains secrets)
.ralph/config.json

# Environment files
.env
.env.local
.env.*.local
```

## Post-Onboarding Message

```
SETUP COMPLETE!
===============

Ralph is now configured for your project.

Configuration saved to: .ralph/config.json
Environment file: .env [generated/skipped]

What's next?
1. Create a PRD: "Create a PRD for [feature]"
2. Convert to Ralph format: "Convert this PRD to prd.json"
3. Run Ralph: ./ralph.sh 10

To update configuration later:
- Run "setup ralph" again
- Or edit .ralph/config.json directly

To regenerate .env from config:
- Run "setup ralph" and select "Generate .env file"
```

## Updating Existing Configuration

When user has existing config and wants to update:

```
UPDATE CONFIGURATION
====================

What would you like to update?

A) GitHub settings
B) Database connection
C) API integrations
D) Environment mappings
E) View current config
F) Regenerate .env file
```

Only show relevant questions for the selected section.

## Validation Rules

Before saving configuration:

1. **GitHub URL:** Must be valid GitHub URL format
2. **Supabase keys:** Must start with correct prefix (eyJ for JWT)
3. **Stripe keys:** Must start with sk_ or pk_
4. **Email addresses:** Must be valid email format
5. **URLs:** Must be valid URL format

**On validation error:**
```
Validation issue:
- Supabase anon key doesn't look like a valid JWT token

Would you like to:
A) Re-enter the value
B) Skip this field for now
C) Save anyway (not recommended)
```

## Security Notes

**Display to user:**
```
SECURITY NOTE
=============

Your configuration contains sensitive credentials.
- .ralph/config.json is automatically added to .gitignore
- Never commit this file to version control
- Use environment variables in production

For CI/CD, set these as secrets in your pipeline instead.
```

## Error Recovery

If onboarding is interrupted:

```
It looks like onboarding was interrupted.

Previous progress:
- Project basics: [complete]
- GitHub: [complete]
- Database: [incomplete]
- APIs: [not started]

Would you like to:
A) Resume from where you left off
B) Start over
C) Save what we have and finish later
```
