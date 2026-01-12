---
name: ralph-converter
description: Convert PRD markdown files to Ralph's prd.json format for autonomous execution. Use when you have an existing PRD and need to convert it to Ralph's JSON format.
triggers:
  - convert this prd
  - convert prd to json
  - turn this into ralph format
  - create prd.json from this
  - ralph json
  - make this ralph compatible
---

# Ralph PRD Converter Skill

Convert PRD markdown files to the `prd.json` format that Ralph uses for autonomous execution.

## When to Use

- You have a PRD (from the `prd` skill or written manually)
- You want to run Ralph to implement the feature autonomously
- You need to structure work for iterative agent execution

## Input

A PRD markdown file (typically at `tasks/prd-[feature-name].md`) or PRD text directly.

## Output

`prd.json` in the project root with this exact structure:

```json
{
  "project": "[Project Name]",
  "branchName": "ralph/[feature-name-kebab-case]",
  "description": "[Feature description from PRD title/intro]",
  "userStories": [
    {
      "id": "US-001",
      "title": "[Story title]",
      "description": "As a [user], I want [feature] so that [benefit]",
      "acceptanceCriteria": [
        "Criterion 1",
        "Criterion 2",
        "npm run typecheck passes"
      ],
      "priority": 1,
      "depends": [],
      "passes": false,
      "notes": ""
    }
  ],
  "qualityChecks": {
    "typecheck": "npm run typecheck",
    "test": "npm test",
    "lint": "npm run lint"
  }
}
```

## Conversion Rules

### 1. Story Mapping

Each user story in the PRD → one JSON entry in `userStories`

| PRD Field | JSON Field |
|-----------|------------|
| Story title | `title` |
| As a/I want/So that | `description` |
| Acceptance Criteria | `acceptanceCriteria` (array) |
| Priority (High/Med/Low) | `priority` (1/2/3) |
| Dependencies | `depends` (array of IDs) |

### 2. IDs

- Sequential: `US-001`, `US-002`, `US-003`, etc.
- Maintain order from PRD

### 3. Priority Mapping

| PRD Priority | JSON Priority |
|--------------|---------------|
| High | 1 |
| Medium | 2 |
| Low | 3 |

If no priority specified, derive from dependency order (earlier = higher priority).

### 4. Initial State

All stories start with:
- `passes: false`
- `notes: ""`

### 5. Branch Name

Derive from feature name:
- Lowercase
- Kebab-case
- Prefix with `ralph/`

Example: "User Avatar Upload" → `ralph/user-avatar-upload`

### 6. Quality Checks

Include project-appropriate commands. Detect from project:

```json
// Node.js/TypeScript project
"qualityChecks": {
  "typecheck": "npm run typecheck",
  "test": "npm test",
  "lint": "npm run lint"
}

// Python project
"qualityChecks": {
  "typecheck": "mypy .",
  "test": "pytest",
  "lint": "ruff check ."
}

// Go project
"qualityChecks": {
  "typecheck": "go build ./...",
  "test": "go test ./...",
  "lint": "golangci-lint run"
}
```

## Story Size Validation

Before converting, validate that each story is appropriately sized for one iteration.

### Red Flags - Story Too Big 🚩

- More than 5 acceptance criteria
- Mentions multiple files/components
- Contains "and" connecting unrelated work
- Would require multiple commits
- Can't describe in 2-3 sentences

### If Story Is Too Big

**Don't just convert it.** Split it first.

```
⚠️ Story "US-003: Build user dashboard" appears too large for one iteration.

Suggested split:
- US-003a: Create dashboard layout component
- US-003b: Add user stats API endpoint
- US-003c: Wire stats to dashboard
- US-003d: Add dashboard navigation link

Should I split this story before converting?
```

## Acceptance Criteria Validation

Each criterion must be **checkable**, not vague.

### Auto-Fix Vague Criteria

| Vague | Replace With |
|-------|--------------|
| "Works correctly" | [Ask user for specific behavior] |
| "Is fast" | "Response time < 200ms" |
| "Looks good" | "Matches design in Figma link X" |
| "Handles errors" | "Shows error toast on API failure" |

### Always Add

If not present, always add:
- `"npm run typecheck passes"` (or equivalent)

For frontend stories, add:
- `"Verify in browser: [specific check]"`

## Dependency Validation

Ensure stories execute in valid order:
- Earlier stories must NOT depend on later ones
- Circular dependencies are invalid
- Missing dependency targets are invalid

```
⚠️ Dependency issue detected:
US-002 depends on US-004, but US-004 comes later.

Options:
A) Reorder stories (move US-004 before US-002)
B) Remove dependency (US-002 doesn't actually need US-004)

Which should I do?
```

## Example Conversion

### Input PRD

```markdown
# User Avatar Upload

## User Stories

### US-001: Add avatar field to user model
**As a** developer
**I want** an avatar URL field on users
**So that** we can store avatar references

**Acceptance Criteria:**
- [ ] Add avatarUrl column to users table
- [ ] Create migration
- [ ] Update User TypeScript type

**Priority:** High
**Dependencies:** None
```

### Output prd.json

```json
{
  "project": "User Avatar Upload",
  "branchName": "ralph/user-avatar-upload",
  "description": "Add avatar upload functionality for user profiles",
  "userStories": [
    {
      "id": "US-001",
      "title": "Add avatar field to user model",
      "description": "As a developer, I want an avatar URL field on users so that we can store avatar references",
      "acceptanceCriteria": [
        "Add avatarUrl column to users table",
        "Create migration",
        "Update User TypeScript type",
        "npm run typecheck passes"
      ],
      "priority": 1,
      "depends": [],
      "passes": false,
      "notes": ""
    }
  ],
  "qualityChecks": {
    "typecheck": "npm run typecheck",
    "test": "npm test",
    "lint": "npm run lint"
  }
}
```

## Post-Conversion Output

After converting, output:

```
✅ Created prd.json with [N] user stories

Summary:
- US-001: [title] (priority 1)
- US-002: [title] (priority 1, depends: US-001)
- US-003: [title] (priority 2)

Quality checks configured:
- typecheck: npm run typecheck
- test: npm test
- lint: npm run lint

Ready to run Ralph:
  ./scripts/ralph/ralph.sh 10

Or check story status:
  cat prd.json | jq '.userStories[] | {id, title, passes}'
```

## File Location

Always save to: `prd.json` (project root)

This is where `ralph.sh` expects to find it.
