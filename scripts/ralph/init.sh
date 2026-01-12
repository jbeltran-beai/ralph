#!/bin/bash
# Ralph Initialization Script
# Interactive setup wizard for configuring Ralph
#
# Usage: ./scripts/ralph/init.sh [--force]
#
# This script can be run standalone or will be triggered automatically
# by ralph.sh if no configuration exists.

set -e

# ============================================================================
# COLORS & FORMATTING
# ============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

print_header() {
  echo ""
  echo -e "${CYAN}╔═══════════════════════════════════════════════════════════╗${NC}"
  echo -e "${CYAN}║${NC} ${BOLD}$1${NC}"
  echo -e "${CYAN}╚═══════════════════════════════════════════════════════════╝${NC}"
  echo ""
}

print_section() {
  echo ""
  echo -e "${BLUE}━━━ $1 ━━━${NC}"
  echo ""
}

print_success() {
  echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
  echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
  echo -e "${RED}✗${NC} $1"
}

print_info() {
  echo -e "${CYAN}ℹ${NC} $1"
}

prompt() {
  local prompt_text="$1"
  local default="$2"
  local result

  if [ -n "$default" ]; then
    echo -ne "${BOLD}$prompt_text${NC} [${default}]: "
  else
    echo -ne "${BOLD}$prompt_text${NC}: "
  fi

  read -r result

  if [ -z "$result" ] && [ -n "$default" ]; then
    result="$default"
  fi

  echo "$result"
}

prompt_yes_no() {
  local prompt_text="$1"
  local default="${2:-y}"
  local result

  if [ "$default" = "y" ]; then
    echo -ne "${BOLD}$prompt_text${NC} [Y/n]: "
  else
    echo -ne "${BOLD}$prompt_text${NC} [y/N]: "
  fi

  read -r result
  result="${result:-$default}"

  case "$result" in
    [Yy]* ) return 0 ;;
    * ) return 1 ;;
  esac
}

prompt_choice() {
  local prompt_text="$1"
  shift
  local options=("$@")
  local choice

  echo -e "${BOLD}$prompt_text${NC}"
  echo ""

  for i in "${!options[@]}"; do
    local letter=$(printf "\\x$(printf '%02x' $((65 + i)))")
    echo "  $letter) ${options[$i]}"
  done

  echo ""
  echo -ne "Choice: "
  read -r choice

  # Convert to uppercase and get index
  choice=$(echo "$choice" | tr '[:lower:]' '[:upper:]')
  local index=$(($(printf '%d' "'$choice") - 65))

  echo "$index"
}

# ============================================================================
# DETECTION FUNCTIONS
# ============================================================================

detect_project_type() {
  if [ -f "package.json" ]; then
    echo "nodejs"
  elif [ -f "pyproject.toml" ] || [ -f "requirements.txt" ]; then
    echo "python"
  elif [ -f "go.mod" ]; then
    echo "go"
  elif [ -f "Cargo.toml" ]; then
    echo "rust"
  else
    echo "other"
  fi
}

detect_project_name() {
  if [ -f "package.json" ] && command -v jq &> /dev/null; then
    jq -r '.name // empty' package.json 2>/dev/null || echo ""
  elif [ -f "pyproject.toml" ]; then
    grep -m1 'name' pyproject.toml 2>/dev/null | cut -d'"' -f2 || echo ""
  elif [ -f "Cargo.toml" ]; then
    grep -m1 'name' Cargo.toml 2>/dev/null | cut -d'"' -f2 || echo ""
  else
    basename "$(pwd)"
  fi
}

detect_git_remote() {
  if [ -d ".git" ]; then
    git remote get-url origin 2>/dev/null || echo ""
  else
    echo ""
  fi
}

# ============================================================================
# CONFIGURATION VARIABLES
# ============================================================================

CONFIG_DIR=".ralph"
CONFIG_FILE="$CONFIG_DIR/config.json"
FORCE_RESET=false

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --force|-f)
      FORCE_RESET=true
      shift
      ;;
    *)
      shift
      ;;
  esac
done

# ============================================================================
# MAIN SCRIPT
# ============================================================================

print_header "Ralph Project Setup Wizard"

# Check for existing configuration
if [ -f "$CONFIG_FILE" ] && [ "$FORCE_RESET" != "true" ]; then
  print_warning "Existing configuration found at $CONFIG_FILE"
  echo ""

  options=("View current configuration" "Update settings" "Reset and start fresh" "Generate .env from config" "Exit")
  choice=$(prompt_choice "What would you like to do?" "${options[@]}")

  case $choice in
    0)
      echo ""
      print_section "Current Configuration"
      cat "$CONFIG_FILE" | jq '.' 2>/dev/null || cat "$CONFIG_FILE"
      exit 0
      ;;
    2)
      FORCE_RESET=true
      print_info "Starting fresh configuration..."
      ;;
    3)
      # Generate .env - will be handled later
      GENERATE_ENV_ONLY=true
      ;;
    4)
      print_info "Exiting."
      exit 0
      ;;
    *)
      # Continue with update flow
      ;;
  esac
fi

# Create config directory
mkdir -p "$CONFIG_DIR"

# Initialize config object
CONFIG='{}'

# ============================================================================
# STEP 1: PROJECT BASICS
# ============================================================================

print_section "Project Basics"

PROJECT_TYPE=$(detect_project_type)
PROJECT_NAME=$(detect_project_name)

print_info "Detected project type: $PROJECT_TYPE"

PROJECT_NAME=$(prompt "Project name" "$PROJECT_NAME")
PROJECT_TYPE_INPUT=$(prompt "Project type (nodejs/python/go/rust/other)" "$PROJECT_TYPE")
PROJECT_DESC=$(prompt "Brief description" "")

CONFIG=$(echo "$CONFIG" | jq --arg name "$PROJECT_NAME" --arg type "$PROJECT_TYPE_INPUT" --arg desc "$PROJECT_DESC" '
  .version = "1.0" |
  .project = {
    name: $name,
    type: $type,
    description: $desc
  }
')

print_success "Project basics configured"

# ============================================================================
# STEP 2: GITHUB INTEGRATION
# ============================================================================

print_section "GitHub Integration"

REMOTE_URL=$(detect_git_remote)

if [ -n "$REMOTE_URL" ]; then
  print_info "Found existing remote: $REMOTE_URL"
else
  print_info "No git remote configured"
fi

if prompt_yes_no "Enable GitHub integration?" "y"; then
  if [ -z "$REMOTE_URL" ]; then
    REMOTE_URL=$(prompt "GitHub repository URL (e.g., https://github.com/user/repo)" "")
  fi

  AUTO_PUSH="false"
  if prompt_yes_no "Auto-push commits after each iteration?" "y"; then
    AUTO_PUSH="true"
  fi

  CREATE_PR="false"
  PR_BASE="main"
  if prompt_yes_no "Auto-create PR when all stories complete?" "y"; then
    CREATE_PR="true"
    PR_BASE=$(prompt "Base branch for PRs" "main")
  fi

  CONFIG=$(echo "$CONFIG" | jq --arg url "$REMOTE_URL" --argjson push "$AUTO_PUSH" --argjson pr "$CREATE_PR" --arg base "$PR_BASE" '
    .git = {
      enabled: true,
      autoCommit: true,
      autoPush: $push,
      remote: "origin",
      repoUrl: $url,
      createPR: $pr,
      prBaseBranch: $base
    }
  ')

  print_success "GitHub integration configured"
else
  CONFIG=$(echo "$CONFIG" | jq '.git = { enabled: false, autoCommit: false, autoPush: false }')
  print_info "GitHub integration skipped"
fi

# ============================================================================
# STEP 3: DATABASE CONFIGURATION
# ============================================================================

print_section "Database Configuration"

echo "Does your project need a database?"
echo ""
echo "  A) Supabase (Postgres + Auth + Storage)"
echo "  B) PlanetScale (MySQL)"
echo "  C) Turso (SQLite edge)"
echo "  D) Neon (Postgres)"
echo "  E) Direct PostgreSQL"
echo "  F) Direct MySQL"
echo "  G) SQLite (local)"
echo "  H) Skip - no database"
echo ""
echo -ne "Choice [H]: "
read -r DB_CHOICE
DB_CHOICE="${DB_CHOICE:-H}"
DB_CHOICE=$(echo "$DB_CHOICE" | tr '[:lower:]' '[:upper:]')

case $DB_CHOICE in
  A)
    print_section "Supabase Setup"
    print_info "Get your keys from: https://supabase.com/dashboard/project/YOUR_PROJECT/settings/api"
    echo ""

    SUPA_URL=$(prompt "Project URL (e.g., https://xxxxx.supabase.co)" "")
    SUPA_REF=$(prompt "Project Reference ID" "")
    SUPA_ANON=$(prompt "Anon/Public Key" "")
    SUPA_SERVICE=$(prompt "Service Role Key" "")

    AUTO_MIGRATE="false"
    if prompt_yes_no "Auto-run migrations on schema changes?" "n"; then
      AUTO_MIGRATE="true"
    fi

    CONFIG=$(echo "$CONFIG" | jq --arg url "$SUPA_URL" --arg ref "$SUPA_REF" --arg anon "$SUPA_ANON" --arg service "$SUPA_SERVICE" --argjson migrate "$AUTO_MIGRATE" '
      .database = {
        provider: "supabase",
        autoMigrate: $migrate,
        supabase: {
          projectUrl: $url,
          projectRef: $ref,
          anonKey: $anon,
          serviceRoleKey: $service
        }
      }
    ')
    print_success "Supabase configured"
    ;;

  B)
    print_section "PlanetScale Setup"

    PS_ORG=$(prompt "Organization name" "")
    PS_DB=$(prompt "Database name" "")
    PS_BRANCH=$(prompt "Branch" "main")
    PS_HOST=$(prompt "Host" "")
    PS_USER=$(prompt "Username" "")
    PS_PASS=$(prompt "Password" "")

    CONFIG=$(echo "$CONFIG" | jq --arg org "$PS_ORG" --arg db "$PS_DB" --arg branch "$PS_BRANCH" --arg host "$PS_HOST" --arg user "$PS_USER" --arg pass "$PS_PASS" '
      .database = {
        provider: "planetscale",
        autoMigrate: false,
        planetscale: {
          org: $org,
          database: $db,
          branch: $branch,
          host: $host,
          username: $user,
          password: $pass
        }
      }
    ')
    print_success "PlanetScale configured"
    ;;

  C)
    print_section "Turso Setup"

    TURSO_URL=$(prompt "Database URL (e.g., libsql://db-org.turso.io)" "")
    TURSO_TOKEN=$(prompt "Auth Token" "")

    CONFIG=$(echo "$CONFIG" | jq --arg url "$TURSO_URL" --arg token "$TURSO_TOKEN" '
      .database = {
        provider: "turso",
        autoMigrate: false,
        turso: {
          databaseUrl: $url,
          authToken: $token
        }
      }
    ')
    print_success "Turso configured"
    ;;

  D|E)
    print_section "PostgreSQL Setup"

    PG_CONN=$(prompt "Connection string (postgres://user:pass@host:5432/db)" "")

    CONFIG=$(echo "$CONFIG" | jq --arg conn "$PG_CONN" '
      .database = {
        provider: "postgres",
        autoMigrate: false,
        connectionString: $conn
      }
    ')
    print_success "PostgreSQL configured"
    ;;

  F)
    print_section "MySQL Setup"

    MYSQL_CONN=$(prompt "Connection string (mysql://user:pass@host:3306/db)" "")

    CONFIG=$(echo "$CONFIG" | jq --arg conn "$MYSQL_CONN" '
      .database = {
        provider: "mysql",
        autoMigrate: false,
        connectionString: $conn
      }
    ')
    print_success "MySQL configured"
    ;;

  G)
    print_section "SQLite Setup"

    SQLITE_PATH=$(prompt "Database file path" "./data/local.db")

    CONFIG=$(echo "$CONFIG" | jq --arg path "$SQLITE_PATH" '
      .database = {
        provider: "sqlite",
        autoMigrate: false,
        connectionString: $path
      }
    ')
    print_success "SQLite configured"
    ;;

  *)
    CONFIG=$(echo "$CONFIG" | jq '.database = { provider: "none" }')
    print_info "Database configuration skipped"
    ;;
esac

# ============================================================================
# STEP 4: API INTEGRATIONS
# ============================================================================

print_section "API Integrations"

CONFIG=$(echo "$CONFIG" | jq '.apis = {}')

if prompt_yes_no "Configure Stripe (payments)?" "n"; then
  print_info "Get your keys from: https://dashboard.stripe.com/apikeys"

  STRIPE_SK=$(prompt "Secret Key (sk_...)" "")
  STRIPE_PK=$(prompt "Publishable Key (pk_...)" "")
  STRIPE_WH=$(prompt "Webhook Secret (whsec_..., optional)" "")

  CONFIG=$(echo "$CONFIG" | jq --arg sk "$STRIPE_SK" --arg pk "$STRIPE_PK" --arg wh "$STRIPE_WH" '
    .apis.stripe = {
      enabled: true,
      secretKey: $sk,
      publishableKey: $pk,
      webhookSecret: $wh
    }
  ')
  print_success "Stripe configured"
fi

if prompt_yes_no "Configure Resend (email)?" "n"; then
  print_info "Get your API key from: https://resend.com/api-keys"

  RESEND_KEY=$(prompt "API Key (re_...)" "")
  RESEND_FROM=$(prompt "Default from email" "")

  CONFIG=$(echo "$CONFIG" | jq --arg key "$RESEND_KEY" --arg from "$RESEND_FROM" '
    .apis.resend = {
      enabled: true,
      apiKey: $key,
      fromEmail: $from
    }
  ')
  print_success "Resend configured"
fi

if prompt_yes_no "Configure OpenAI?" "n"; then
  OPENAI_KEY=$(prompt "API Key" "")
  OPENAI_ORG=$(prompt "Organization ID (optional)" "")

  CONFIG=$(echo "$CONFIG" | jq --arg key "$OPENAI_KEY" --arg org "$OPENAI_ORG" '
    .apis.openai = {
      enabled: true,
      apiKey: $key,
      organization: $org
    }
  ')
  print_success "OpenAI configured"
fi

# ============================================================================
# STEP 5: ENVIRONMENT GENERATION
# ============================================================================

print_section "Environment Configuration"

GENERATE_ENV="false"
ENV_MAPPINGS='{}'

if prompt_yes_no "Generate .env file from this configuration?" "y"; then
  GENERATE_ENV="true"

  # Build suggested mappings based on what was configured
  if echo "$CONFIG" | jq -e '.database.provider == "supabase"' > /dev/null 2>&1; then
    ENV_MAPPINGS=$(echo "$ENV_MAPPINGS" | jq '
      . + {
        "NEXT_PUBLIC_SUPABASE_URL": "database.supabase.projectUrl",
        "NEXT_PUBLIC_SUPABASE_ANON_KEY": "database.supabase.anonKey",
        "SUPABASE_SERVICE_ROLE_KEY": "database.supabase.serviceRoleKey"
      }
    ')
  fi

  if echo "$CONFIG" | jq -e '.database.connectionString' > /dev/null 2>&1; then
    ENV_MAPPINGS=$(echo "$ENV_MAPPINGS" | jq '. + { "DATABASE_URL": "database.connectionString" }')
  fi

  if echo "$CONFIG" | jq -e '.apis.stripe.enabled == true' > /dev/null 2>&1; then
    ENV_MAPPINGS=$(echo "$ENV_MAPPINGS" | jq '
      . + {
        "STRIPE_SECRET_KEY": "apis.stripe.secretKey",
        "NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY": "apis.stripe.publishableKey",
        "STRIPE_WEBHOOK_SECRET": "apis.stripe.webhookSecret"
      }
    ')
  fi

  if echo "$CONFIG" | jq -e '.apis.resend.enabled == true' > /dev/null 2>&1; then
    ENV_MAPPINGS=$(echo "$ENV_MAPPINGS" | jq '. + { "RESEND_API_KEY": "apis.resend.apiKey" }')
  fi

  if echo "$CONFIG" | jq -e '.apis.openai.enabled == true' > /dev/null 2>&1; then
    ENV_MAPPINGS=$(echo "$ENV_MAPPINGS" | jq '
      . + {
        "OPENAI_API_KEY": "apis.openai.apiKey",
        "OPENAI_ORG_ID": "apis.openai.organization"
      }
    ')
  fi
fi

CONFIG=$(echo "$CONFIG" | jq --argjson gen "$GENERATE_ENV" --argjson mappings "$ENV_MAPPINGS" '
  .env = {
    autoGenerate: $gen,
    template: ".env.example",
    mappings: $mappings
  }
')

# ============================================================================
# STEP 6: FINALIZE
# ============================================================================

# Add onboarding metadata
CONFIG=$(echo "$CONFIG" | jq --arg ts "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" '
  .onboarding = {
    completed: true,
    completedAt: $ts,
    skippedSections: []
  }
')

# Save configuration
echo "$CONFIG" | jq '.' > "$CONFIG_FILE"

print_section "Configuration Summary"

echo -e "${BOLD}Project:${NC} $(echo "$CONFIG" | jq -r '.project.name') ($(echo "$CONFIG" | jq -r '.project.type'))"
echo -e "${BOLD}GitHub:${NC} $(echo "$CONFIG" | jq -r 'if .git.enabled then "Enabled (auto-push: \(.git.autoPush))" else "Disabled" end')"
echo -e "${BOLD}Database:${NC} $(echo "$CONFIG" | jq -r '.database.provider')"
echo -e "${BOLD}APIs:${NC} $(echo "$CONFIG" | jq -r '[.apis | to_entries[] | select(.value.enabled == true) | .key] | if length > 0 then join(", ") else "None" end')"

print_success "Configuration saved to $CONFIG_FILE"

# ============================================================================
# GENERATE .env FILE
# ============================================================================

if [ "$GENERATE_ENV" = "true" ]; then
  print_section "Generating .env"

  ENV_CONTENT="# Generated by Ralph onboarding - $(date)\n# Do not edit directly - update .ralph/config.json and regenerate\n\n"

  # Extract values based on mappings
  while IFS= read -r mapping; do
    ENV_VAR=$(echo "$mapping" | jq -r '.key')
    CONFIG_PATH=$(echo "$mapping" | jq -r '.value')

    # Extract value from config using the path
    VALUE=$(echo "$CONFIG" | jq -r ".$CONFIG_PATH // empty" 2>/dev/null)

    if [ -n "$VALUE" ]; then
      ENV_CONTENT+="$ENV_VAR=$VALUE\n"
    fi
  done < <(echo "$ENV_MAPPINGS" | jq -c 'to_entries[]')

  echo -e "$ENV_CONTENT" > .env
  print_success "Generated .env file"
fi

# ============================================================================
# UPDATE .gitignore
# ============================================================================

print_section "Updating .gitignore"

GITIGNORE_ENTRIES=(
  "# Ralph config (contains secrets)"
  ".ralph/config.json"
  ""
  "# Environment files"
  ".env"
  ".env.local"
  ".env.*.local"
)

if [ -f ".gitignore" ]; then
  for entry in "${GITIGNORE_ENTRIES[@]}"; do
    if [ -n "$entry" ] && ! grep -qF "$entry" .gitignore 2>/dev/null; then
      echo "$entry" >> .gitignore
    fi
  done
  print_success "Updated .gitignore"
else
  printf '%s\n' "${GITIGNORE_ENTRIES[@]}" > .gitignore
  print_success "Created .gitignore"
fi

# ============================================================================
# COMPLETION
# ============================================================================

print_header "Setup Complete!"

echo -e "${GREEN}Ralph is now configured for your project.${NC}"
echo ""
echo "Configuration: $CONFIG_FILE"
echo "Environment:   .env"
echo ""
echo -e "${BOLD}What's next?${NC}"
echo "  1. Create a PRD: claude \"Create a PRD for [feature]\""
echo "  2. Convert to Ralph: claude \"Convert this PRD to prd.json\""
echo "  3. Run Ralph: ./ralph.sh 10"
echo ""
echo -e "${BOLD}To update configuration later:${NC}"
echo "  ./scripts/ralph/init.sh"
echo ""
