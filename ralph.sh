#!/bin/bash
# Ralph Wiggum - Autonomous AI agent loop
# Uses Claude Code CLI instead of Amp
#
# Based on: https://github.com/snarktank/ralph
# Original pattern: https://ghuntley.com/ralph/
#
# Usage: ./ralph.sh [max_iterations]
#        ./scripts/ralph/ralph.sh [max_iterations]

set -e

# ============================================================================
# CONFIGURATION
# ============================================================================

# Detect if running from project root or scripts/ralph/
if [ -f "scripts/ralph/prompt.md" ]; then
  RALPH_DIR="scripts/ralph"
elif [ -f "prompt.md" ]; then
  RALPH_DIR="."
else
  RALPH_DIR="scripts/ralph"
fi

# Fixed paths relative to project root
PRD_FILE="prd.json"
PROGRESS_FILE="progress.txt"
PROMPT_FILE="$RALPH_DIR/prompt.md"
ARCHIVE_DIR="$RALPH_DIR/archive"
LAST_BRANCH_FILE="$RALPH_DIR/.last-branch"
CONFIG_DIR=".ralph"
CONFIG_FILE="$CONFIG_DIR/config.json"
INIT_SCRIPT="$RALPH_DIR/init.sh"

# Runtime configuration (overrideable via environment)
MAX_ITERATIONS=${1:-10}
MODEL="${RALPH_MODEL:-claude-opus-4-5-20251101}"
ALLOWED_TOOLS="${RALPH_TOOLS:-Edit,Bash,Write,Read}"

# Validate MAX_ITERATIONS is numeric and reasonable
if ! [[ "$MAX_ITERATIONS" =~ ^[0-9]+$ ]] || [ "$MAX_ITERATIONS" -lt 1 ] || [ "$MAX_ITERATIONS" -gt 100 ]; then
  echo "❌ Error: MAX_ITERATIONS must be a number between 1-100"
  exit 1
fi

# ============================================================================
# VALIDATION
# ============================================================================

# Ensure we're in project root (scripts/ralph/ must exist or prompt.md in current dir)
if [ ! -f "$PROMPT_FILE" ]; then
  echo "❌ Error: Must run from project root"
  echo "   Expected: $PROMPT_FILE"
  echo ""
  echo "   Setup instructions:"
  echo "   1. mkdir -p scripts/ralph"
  echo "   2. Copy ralph.sh and prompt.md to scripts/ralph/"
  echo "   3. Run: ./ralph.sh"
  exit 1
fi

# ============================================================================
# ONBOARDING CHECK
# ============================================================================

# Check if Ralph has been configured
if [ ! -f "$CONFIG_FILE" ]; then
  echo ""
  echo "╔═══════════════════════════════════════════════════════════╗"
  echo "║  ⚙️  Ralph needs to be configured for this project         ║"
  echo "╚═══════════════════════════════════════════════════════════╝"
  echo ""
  echo "Ralph can help you set up:"
  echo "  • GitHub integration (auto-push, auto-PR)"
  echo "  • Database connections (Supabase, PlanetScale, etc.)"
  echo "  • API integrations (Stripe, Resend, etc.)"
  echo "  • Environment file generation"
  echo ""

  if [ -f "$INIT_SCRIPT" ]; then
    echo -n "Run setup wizard now? [Y/n]: "
    read -r SETUP_CHOICE
    SETUP_CHOICE="${SETUP_CHOICE:-Y}"

    if [[ "$SETUP_CHOICE" =~ ^[Yy] ]]; then
      bash "$INIT_SCRIPT"

      # Check if setup completed
      if [ ! -f "$CONFIG_FILE" ]; then
        echo "❌ Setup was not completed. Run ./scripts/ralph/init.sh to try again."
        exit 1
      fi
    else
      echo ""
      echo "⚠️  Continuing without configuration..."
      echo "   Some features (auto-push, auto-PR) will be disabled."
      echo "   Run ./scripts/ralph/init.sh later to configure."
      echo ""

      # Create minimal config to skip this check next time
      mkdir -p "$CONFIG_DIR"
      echo '{"version":"1.0","project":{"name":"unconfigured","type":"other"},"onboarding":{"completed":false}}' > "$CONFIG_FILE"
    fi
  else
    echo "ℹ️  To set up Ralph, run: claude \"setup ralph\""
    echo "   Or create .ralph/config.json manually (see .ralph/config.example.json)"
    echo ""
    echo "   Continuing without configuration..."
    echo ""

    # Create minimal config
    mkdir -p "$CONFIG_DIR"
    echo '{"version":"1.0","project":{"name":"unconfigured","type":"other"},"onboarding":{"completed":false}}' > "$CONFIG_FILE"
  fi
fi

# ============================================================================
# LOAD CONFIGURATION
# ============================================================================

# Load config values for git operations
if [ -f "$CONFIG_FILE" ] && command -v jq &> /dev/null; then
  GIT_ENABLED=$(jq -r '.git.enabled // false' "$CONFIG_FILE")
  GIT_AUTO_PUSH=$(jq -r '.git.autoPush // false' "$CONFIG_FILE")
  GIT_CREATE_PR=$(jq -r '.git.createPR // false' "$CONFIG_FILE")
  GIT_PR_BASE=$(jq -r '.git.prBaseBranch // "main"' "$CONFIG_FILE")
  GIT_REMOTE=$(jq -r '.git.remote // "origin"' "$CONFIG_FILE")
else
  GIT_ENABLED="false"
  GIT_AUTO_PUSH="false"
  GIT_CREATE_PR="false"
  GIT_PR_BASE="main"
  GIT_REMOTE="origin"
fi

# Verify claude CLI is available
if ! command -v claude &> /dev/null; then
  echo "❌ Error: claude CLI not found"
  echo "   Install: https://docs.anthropic.com/en/docs/claude-code"
  exit 1
fi

# Verify jq is available (needed for PRD parsing)
if ! command -v jq &> /dev/null; then
  echo "❌ Error: jq not found"
  echo "   Install: brew install jq (macOS) or apt install jq (Linux)"
  exit 1
fi

# ============================================================================
# GIT HELPER FUNCTIONS
# ============================================================================

# Push commits to remote if auto-push is enabled
git_push_if_enabled() {
  if [ "$GIT_AUTO_PUSH" = "true" ] && [ -d ".git" ]; then
    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "")

    if [ -n "$current_branch" ]; then
      # Check if there are commits to push
      local unpushed
      unpushed=$(git log "$GIT_REMOTE/$current_branch..HEAD" --oneline 2>/dev/null | wc -l | tr -d ' ')

      if [ "$unpushed" -gt 0 ]; then
        echo "   📤 Pushing $unpushed commit(s) to $GIT_REMOTE/$current_branch..."

        if git push "$GIT_REMOTE" "$current_branch" 2>/dev/null; then
          echo "   ✓ Push successful"
        else
          # Try setting upstream if push fails
          if git push -u "$GIT_REMOTE" "$current_branch" 2>/dev/null; then
            echo "   ✓ Push successful (upstream set)"
          else
            echo "   ⚠️ Push failed - will retry next iteration"
          fi
        fi
      fi
    fi
  fi
}

# Create PR when all tasks complete
create_pr_if_enabled() {
  if [ "$GIT_CREATE_PR" = "true" ] && [ -d ".git" ] && command -v gh &> /dev/null; then
    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "")

    if [ -n "$current_branch" ] && [ "$current_branch" != "$GIT_PR_BASE" ]; then
      echo ""
      echo "   📋 Creating Pull Request..."

      # Get project name and description from config
      local pr_title pr_body
      pr_title=$(jq -r '.project.name // "Ralph: Completed tasks"' "$CONFIG_FILE" 2>/dev/null)

      # Check if PR already exists
      local existing_pr
      existing_pr=$(gh pr list --head "$current_branch" --json number --jq '.[0].number' 2>/dev/null || echo "")

      if [ -n "$existing_pr" ]; then
        echo "   ℹ️ PR #$existing_pr already exists for this branch"
        echo "   🔗 $(gh pr view "$existing_pr" --json url --jq '.url' 2>/dev/null)"
      else
        # Build PR body from progress file
        pr_body="## Summary

This PR was automatically created by Ralph after completing all user stories.

## Changes

$(cat "$PROGRESS_FILE" 2>/dev/null | tail -50)

---
🤖 Generated by Ralph Wiggum Agent"

        if gh pr create \
          --title "$pr_title" \
          --body "$pr_body" \
          --base "$GIT_PR_BASE" \
          --head "$current_branch" 2>/dev/null; then
          echo "   ✓ Pull Request created successfully"
          echo "   🔗 $(gh pr view --json url --jq '.url' 2>/dev/null)"
        else
          echo "   ⚠️ Could not create PR - you may need to authenticate with 'gh auth login'"
        fi
      fi
    fi
  fi
}

# ============================================================================
# ARCHIVE PREVIOUS RUN IF BRANCH CHANGED
# ============================================================================

if [ -f "$PRD_FILE" ] && [ -f "$LAST_BRANCH_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$PRD_FILE" 2>/dev/null || echo "")
  LAST_BRANCH=$(cat "$LAST_BRANCH_FILE" 2>/dev/null || echo "")
  
  if [ -n "$CURRENT_BRANCH" ] && [ -n "$LAST_BRANCH" ] && [ "$CURRENT_BRANCH" != "$LAST_BRANCH" ]; then
    DATE=$(date +%Y-%m-%d)
    FOLDER_NAME=$(echo "$LAST_BRANCH" | sed 's|^ralph/||')
    ARCHIVE_FOLDER="$ARCHIVE_DIR/$DATE-$FOLDER_NAME"
    
    echo "📦 Archiving previous run: $LAST_BRANCH"
    mkdir -p "$ARCHIVE_FOLDER"
    [ -f "$PRD_FILE" ] && cp "$PRD_FILE" "$ARCHIVE_FOLDER/"
    [ -f "$PROGRESS_FILE" ] && cp "$PROGRESS_FILE" "$ARCHIVE_FOLDER/"
    echo "   → $ARCHIVE_FOLDER"
    
    # Reset progress for new run
    echo "# Ralph Progress Log" > "$PROGRESS_FILE"
    echo "Branch: $CURRENT_BRANCH" >> "$PROGRESS_FILE"
    echo "Started: $(date)" >> "$PROGRESS_FILE"
    echo "---" >> "$PROGRESS_FILE"
  fi
fi

# Track current branch
if [ -f "$PRD_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$PRD_FILE" 2>/dev/null || echo "")
  if [ -n "$CURRENT_BRANCH" ]; then
    echo "$CURRENT_BRANCH" > "$LAST_BRANCH_FILE"
  fi
fi

# Initialize progress file if missing
if [ ! -f "$PROGRESS_FILE" ]; then
  echo "# Ralph Progress Log" > "$PROGRESS_FILE"
  echo "Started: $(date)" >> "$PROGRESS_FILE"
  echo "Model: $MODEL" >> "$PROGRESS_FILE"
  echo "---" >> "$PROGRESS_FILE"
fi

# ============================================================================
# MAIN LOOP
# ============================================================================

echo ""
echo "╔═══════════════════════════════════════════════════════════╗"
echo "║               🚂 Ralph Wiggum Agent Loop                  ║"
echo "╠═══════════════════════════════════════════════════════════╣"
echo "║  Max iterations : $MAX_ITERATIONS"
echo "║  Model          : $MODEL"
echo "║  Tools          : $ALLOWED_TOOLS"
echo "║  PRD            : $PRD_FILE"
echo "║  Progress       : $PROGRESS_FILE"
if [ "$GIT_AUTO_PUSH" = "true" ]; then
echo "║  Auto-push      : ✓ enabled"
fi
if [ "$GIT_CREATE_PR" = "true" ]; then
echo "║  Auto-PR        : ✓ enabled (to $GIT_PR_BASE)"
fi
echo "╚═══════════════════════════════════════════════════════════╝"

for i in $(seq 1 $MAX_ITERATIONS); do
  echo ""
  echo "═══════════════════════════════════════════════════════════"
  echo "  🔄 Iteration $i of $MAX_ITERATIONS - $(date '+%H:%M:%S')"
  echo "═══════════════════════════════════════════════════════════"
  
  # Build full prompt with context
  FULL_PROMPT="$(cat "$PROMPT_FILE")"
  
  # Inject PRD if exists
  if [ -f "$PRD_FILE" ]; then
    FULL_PROMPT="$FULL_PROMPT

<prd>
$(cat "$PRD_FILE")
</prd>"
  fi
  
  # Inject progress history
  if [ -f "$PROGRESS_FILE" ]; then
    FULL_PROMPT="$FULL_PROMPT

<progress>
$(cat "$PROGRESS_FILE")
</progress>"
  fi
  
  # Execute Claude Code with timeout (30 min) and proper error handling
  # Use gtimeout on macOS (from coreutils), timeout on Linux, or fallback to no timeout
  if command -v gtimeout &> /dev/null; then
    TIMEOUT_CMD="gtimeout 1800"
  elif command -v timeout &> /dev/null; then
    TIMEOUT_CMD="timeout 1800"
  else
    TIMEOUT_CMD=""
  fi

  OUTPUT=$($TIMEOUT_CMD claude -p "$FULL_PROMPT" \
    --allowedTools "$ALLOWED_TOOLS" \
    --model "$MODEL" 2>&1 | tee /dev/stderr)
  CLAUDE_EXIT=${PIPESTATUS[0]}

  # Handle timeout and errors
  if [ "$CLAUDE_EXIT" -eq 124 ]; then
    echo "❌ Error: Claude command timed out after 30 minutes"
    echo "### Iteration $i - $(date)" >> "$PROGRESS_FILE"
    echo "❌ TIMEOUT" >> "$PROGRESS_FILE"
    exit 1
  elif [ "$CLAUDE_EXIT" -ne 0 ]; then
    echo "⚠️ Warning: Claude exited with code $CLAUDE_EXIT"
  fi

  # Log iteration
  echo "" >> "$PROGRESS_FILE"
  echo "### Iteration $i - $(date)" >> "$PROGRESS_FILE"
  
  # Check completion
  if echo "$OUTPUT" | grep -q "<promise>COMPLETE</promise>"; then
    echo "" >> "$PROGRESS_FILE"
    echo "✅ COMPLETED at iteration $i" >> "$PROGRESS_FILE"

    # Final push before completion
    git_push_if_enabled

    # Create PR if enabled
    create_pr_if_enabled

    echo ""
    echo "╔═══════════════════════════════════════════════════════════╗"
    echo "║  ✅ Ralph completed all tasks!                            ║"
    echo "║  Finished at iteration $i of $MAX_ITERATIONS"
    echo "╚═══════════════════════════════════════════════════════════╝"
    exit 0
  fi
  
  # Check if stuck
  if echo "$OUTPUT" | grep -q "<promise>STUCK</promise>"; then
    echo "" >> "$PROGRESS_FILE"
    echo "⚠️ STUCK at iteration $i" >> "$PROGRESS_FILE"
    echo ""
    echo "╔═══════════════════════════════════════════════════════════╗"
    echo "║  ⚠️  Ralph is stuck - needs human intervention            ║"
    echo "║  Check progress.txt for details                          ║"
    echo "╚═══════════════════════════════════════════════════════════╝"
    exit 2
  fi
  
  echo "   ✓ Iteration $i complete"

  # Push commits if auto-push is enabled
  git_push_if_enabled

  sleep 2
done

echo ""
echo "╔═══════════════════════════════════════════════════════════╗"
echo "║  ⏱️  Max iterations reached ($MAX_ITERATIONS)                        ║"
echo "║  Check progress.txt for current status                    ║"
echo "╚═══════════════════════════════════════════════════════════╝"

echo "" >> "$PROGRESS_FILE"
echo "---" >> "$PROGRESS_FILE"
echo "⏱️ Max iterations ($MAX_ITERATIONS) reached at $(date)" >> "$PROGRESS_FILE"

exit 1
