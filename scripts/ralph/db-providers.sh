#!/bin/bash
# Ralph Database Provider Abstraction
# Provides unified interface for database operations across providers
#
# Supported providers:
#   - supabase
#   - planetscale
#   - turso
#   - neon
#   - postgres
#   - mysql
#   - sqlite
#
# Usage: source scripts/ralph/db-providers.sh

# ============================================================================
# CONFIGURATION
# ============================================================================

CONFIG_FILE="${CONFIG_FILE:-.ralph/config.json}"
DB_PROVIDER=""
DB_CONNECTION_STRING=""

# ============================================================================
# INITIALIZATION
# ============================================================================

# Load database configuration from config file
db_init() {
  if [ ! -f "$CONFIG_FILE" ]; then
    echo "⚠️ No Ralph config found at $CONFIG_FILE"
    return 1
  fi

  if ! command -v jq &> /dev/null; then
    echo "⚠️ jq is required for database operations"
    return 1
  fi

  DB_PROVIDER=$(jq -r '.database.provider // "none"' "$CONFIG_FILE")

  case "$DB_PROVIDER" in
    supabase)
      local project_url project_ref db_password
      project_url=$(jq -r '.database.supabase.projectUrl // empty' "$CONFIG_FILE")
      project_ref=$(jq -r '.database.supabase.projectRef // empty' "$CONFIG_FILE")
      db_password=$(jq -r '.database.supabase.dbPassword // empty' "$CONFIG_FILE")

      if [ -n "$project_ref" ] && [ -n "$db_password" ]; then
        DB_CONNECTION_STRING="postgresql://postgres:${db_password}@db.${project_ref}.supabase.co:5432/postgres"
      fi
      ;;

    planetscale)
      local host username password database
      host=$(jq -r '.database.planetscale.host // empty' "$CONFIG_FILE")
      username=$(jq -r '.database.planetscale.username // empty' "$CONFIG_FILE")
      password=$(jq -r '.database.planetscale.password // empty' "$CONFIG_FILE")
      database=$(jq -r '.database.planetscale.database // empty' "$CONFIG_FILE")

      if [ -n "$host" ] && [ -n "$username" ]; then
        DB_CONNECTION_STRING="mysql://${username}:${password}@${host}/${database}?ssl={\"rejectUnauthorized\":true}"
      fi
      ;;

    turso)
      DB_CONNECTION_STRING=$(jq -r '.database.turso.databaseUrl // empty' "$CONFIG_FILE")
      ;;

    postgres|neon|mysql|sqlite)
      DB_CONNECTION_STRING=$(jq -r '.database.connectionString // empty' "$CONFIG_FILE")
      ;;

    none|"")
      return 0
      ;;

    *)
      echo "⚠️ Unknown database provider: $DB_PROVIDER"
      return 1
      ;;
  esac

  return 0
}

# ============================================================================
# PROVIDER DETECTION
# ============================================================================

# Get the configured database provider
db_get_provider() {
  echo "$DB_PROVIDER"
}

# Check if database is configured
db_is_configured() {
  [ -n "$DB_PROVIDER" ] && [ "$DB_PROVIDER" != "none" ]
}

# Get connection string
db_get_connection_string() {
  echo "$DB_CONNECTION_STRING"
}

# ============================================================================
# SUPABASE-SPECIFIC FUNCTIONS
# ============================================================================

# Get Supabase project URL
supabase_get_url() {
  jq -r '.database.supabase.projectUrl // empty' "$CONFIG_FILE"
}

# Get Supabase anon key
supabase_get_anon_key() {
  jq -r '.database.supabase.anonKey // empty' "$CONFIG_FILE"
}

# Get Supabase service role key
supabase_get_service_key() {
  jq -r '.database.supabase.serviceRoleKey // empty' "$CONFIG_FILE"
}

# Get Supabase project ref
supabase_get_ref() {
  jq -r '.database.supabase.projectRef // empty' "$CONFIG_FILE"
}

# Check if Supabase CLI is available
supabase_cli_available() {
  command -v supabase &> /dev/null
}

# Run Supabase migration
supabase_migrate() {
  local migration_name="${1:-}"

  if ! supabase_cli_available; then
    echo "⚠️ Supabase CLI not installed. Install with: npm install -g supabase"
    return 1
  fi

  if [ -n "$migration_name" ]; then
    supabase migration new "$migration_name"
  fi

  supabase db push
}

# Generate types from Supabase schema
supabase_gen_types() {
  local output_file="${1:-src/types/database.types.ts}"

  if ! supabase_cli_available; then
    echo "⚠️ Supabase CLI not installed"
    return 1
  fi

  local project_ref
  project_ref=$(supabase_get_ref)

  if [ -n "$project_ref" ]; then
    supabase gen types typescript --project-id "$project_ref" > "$output_file"
    echo "✓ Generated types to $output_file"
  else
    echo "⚠️ Project ref not configured"
    return 1
  fi
}

# ============================================================================
# PLANETSCALE-SPECIFIC FUNCTIONS
# ============================================================================

# Check if PlanetScale CLI is available
pscale_cli_available() {
  command -v pscale &> /dev/null
}

# Create a PlanetScale branch
pscale_create_branch() {
  local branch_name="$1"
  local org database

  if ! pscale_cli_available; then
    echo "⚠️ PlanetScale CLI not installed"
    return 1
  fi

  org=$(jq -r '.database.planetscale.org // empty' "$CONFIG_FILE")
  database=$(jq -r '.database.planetscale.database // empty' "$CONFIG_FILE")

  pscale branch create "$database" "$branch_name" --org "$org"
}

# Deploy PlanetScale branch to production
pscale_deploy() {
  local branch_name="$1"
  local org database

  if ! pscale_cli_available; then
    echo "⚠️ PlanetScale CLI not installed"
    return 1
  fi

  org=$(jq -r '.database.planetscale.org // empty' "$CONFIG_FILE")
  database=$(jq -r '.database.planetscale.database // empty' "$CONFIG_FILE")

  pscale deploy-request create "$database" "$branch_name" --org "$org"
}

# ============================================================================
# TURSO-SPECIFIC FUNCTIONS
# ============================================================================

# Check if Turso CLI is available
turso_cli_available() {
  command -v turso &> /dev/null
}

# Get Turso auth token
turso_get_token() {
  jq -r '.database.turso.authToken // empty' "$CONFIG_FILE"
}

# ============================================================================
# GENERIC SQL FUNCTIONS
# ============================================================================

# Execute SQL query (provider-agnostic when possible)
db_execute() {
  local sql="$1"

  case "$DB_PROVIDER" in
    supabase|postgres|neon)
      if command -v psql &> /dev/null && [ -n "$DB_CONNECTION_STRING" ]; then
        echo "$sql" | psql "$DB_CONNECTION_STRING"
      else
        echo "⚠️ psql not available or no connection string"
        return 1
      fi
      ;;

    mysql|planetscale)
      if command -v mysql &> /dev/null && [ -n "$DB_CONNECTION_STRING" ]; then
        echo "$sql" | mysql "$DB_CONNECTION_STRING"
      else
        echo "⚠️ mysql client not available or no connection string"
        return 1
      fi
      ;;

    turso)
      if turso_cli_available; then
        local db_url auth_token
        db_url=$(jq -r '.database.turso.databaseUrl // empty' "$CONFIG_FILE")
        auth_token=$(turso_get_token)
        turso db shell "$db_url" --auth-token "$auth_token" "$sql"
      else
        echo "⚠️ Turso CLI not available"
        return 1
      fi
      ;;

    sqlite)
      if command -v sqlite3 &> /dev/null && [ -n "$DB_CONNECTION_STRING" ]; then
        sqlite3 "$DB_CONNECTION_STRING" "$sql"
      else
        echo "⚠️ sqlite3 not available or no database path"
        return 1
      fi
      ;;

    *)
      echo "⚠️ Cannot execute SQL for provider: $DB_PROVIDER"
      return 1
      ;;
  esac
}

# ============================================================================
# MIGRATION HELPERS
# ============================================================================

# Check if auto-migrate is enabled
db_auto_migrate_enabled() {
  local auto_migrate
  auto_migrate=$(jq -r '.database.autoMigrate // false' "$CONFIG_FILE")
  [ "$auto_migrate" = "true" ]
}

# Run migrations based on project type
db_run_migrations() {
  local project_type
  project_type=$(jq -r '.project.type // "other"' "$CONFIG_FILE")

  case "$project_type" in
    nodejs)
      # Check for common migration tools
      if [ -f "drizzle.config.ts" ] || [ -f "drizzle.config.js" ]; then
        echo "Running Drizzle migrations..."
        npx drizzle-kit push
      elif [ -f "prisma/schema.prisma" ]; then
        echo "Running Prisma migrations..."
        npx prisma db push
      elif [ -d "migrations" ]; then
        echo "Running raw migrations..."
        # Custom logic needed
      fi
      ;;

    python)
      if [ -f "alembic.ini" ]; then
        echo "Running Alembic migrations..."
        alembic upgrade head
      elif [ -d "migrations" ] && [ -f "manage.py" ]; then
        echo "Running Django migrations..."
        python manage.py migrate
      fi
      ;;

    go)
      if command -v goose &> /dev/null; then
        echo "Running Goose migrations..."
        goose up
      fi
      ;;

    *)
      echo "⚠️ No migration runner configured for project type: $project_type"
      return 1
      ;;
  esac
}

# ============================================================================
# ENV FILE GENERATION
# ============================================================================

# Generate database environment variables
db_generate_env() {
  local env_content=""

  case "$DB_PROVIDER" in
    supabase)
      local url anon_key service_key
      url=$(supabase_get_url)
      anon_key=$(supabase_get_anon_key)
      service_key=$(supabase_get_service_key)

      [ -n "$url" ] && env_content+="NEXT_PUBLIC_SUPABASE_URL=$url\n"
      [ -n "$anon_key" ] && env_content+="NEXT_PUBLIC_SUPABASE_ANON_KEY=$anon_key\n"
      [ -n "$service_key" ] && env_content+="SUPABASE_SERVICE_ROLE_KEY=$service_key\n"
      [ -n "$DB_CONNECTION_STRING" ] && env_content+="DATABASE_URL=$DB_CONNECTION_STRING\n"
      ;;

    planetscale|turso|postgres|neon|mysql)
      [ -n "$DB_CONNECTION_STRING" ] && env_content+="DATABASE_URL=$DB_CONNECTION_STRING\n"
      ;;

    sqlite)
      [ -n "$DB_CONNECTION_STRING" ] && env_content+="DATABASE_PATH=$DB_CONNECTION_STRING\n"
      ;;
  esac

  echo -e "$env_content"
}

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

# Print database status
db_status() {
  echo "Database Configuration"
  echo "======================"
  echo "Provider: $DB_PROVIDER"

  if [ -n "$DB_CONNECTION_STRING" ]; then
    # Mask password in connection string for display
    local masked
    masked=$(echo "$DB_CONNECTION_STRING" | sed 's/:[^:@]*@/:***@/g')
    echo "Connection: $masked"
  else
    echo "Connection: (not configured)"
  fi

  if db_auto_migrate_enabled; then
    echo "Auto-migrate: enabled"
  else
    echo "Auto-migrate: disabled"
  fi
}

# ============================================================================
# AUTO-INITIALIZE
# ============================================================================

# Initialize on source if config exists
if [ -f "$CONFIG_FILE" ]; then
  db_init
fi
