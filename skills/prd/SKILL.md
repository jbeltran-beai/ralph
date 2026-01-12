---
name: prd
description: Generate detailed Product Requirements Documents (PRDs) from feature descriptions. Use when starting a new feature to create a structured PRD that can be converted to Ralph's prd.json format.
triggers:
  - create a prd
  - write a prd
  - generate prd
  - new feature prd
  - help me spec out
  - product requirements for
---

# PRD Generator Skill

Generate detailed Product Requirements Documents (PRDs) for features that will be implemented by Ralph or human developers.

## When to Use

- Starting a new feature
- Need structured requirements before implementation
- Want to break down a complex feature into implementable stories
- Preparing work for autonomous agent execution

## Process

### Step 1: Receive Feature Description

User provides a brief description of what they want to build.

### Step 2: Ask Clarifying Questions

Before writing the PRD, ask **only essential questions** (3-5 max). Focus on gaps that would significantly impact implementation.

**Areas that may need clarification:**

| Area | When to Ask | Example Question |
|------|-------------|------------------|
| Problem/Goal | If unclear | "What problem does this solve for users?" |
| Core Functionality | If vague | "What are the key actions a user should perform?" |
| Scope/Boundaries | If broad | "What should this feature NOT do?" |
| Success Criteria | If unstated | "How will we know this is done?" |
| Tech Constraints | If relevant | "Any specific tech stack requirements?" |

**Question Format:**
```
I have a few clarifying questions before writing the PRD:

1. [Question]
   A) Option 1
   B) Option 2
   C) Option 3

2. [Question]
   A) Option 1
   B) Option 2

(Reply with selections like "1A, 2B" or provide details)
```

**Important:** Only ask questions when the answer isn't reasonably inferable. Skip obvious ones.

### Step 3: Generate PRD

Output the PRD in this exact structure:

```markdown
# [Feature Name]

## Overview
[2-3 sentence summary of what this feature does and why]

## Problem Statement
[What problem does this solve? Who has this problem?]

## Goals
- [Goal 1]
- [Goal 2]
- [Goal 3]

## Non-Goals (Out of Scope)
- [What this feature will NOT do]
- [Boundaries to prevent scope creep]

## User Stories

### US-001: [Story Title]
**As a** [user type]
**I want** [capability]
**So that** [benefit]

**Acceptance Criteria:**
- [ ] [Criterion 1 - must be verifiable]
- [ ] [Criterion 2]
- [ ] [Criterion 3]
- [ ] npm run typecheck passes

**Priority:** High/Medium/Low
**Dependencies:** None / US-XXX

---

### US-002: [Story Title]
[... repeat pattern ...]

## Technical Considerations
- [Any technical constraints or decisions]
- [Database changes needed]
- [API design notes]

## Open Questions
- [Any remaining questions to resolve]
```

## Story Sizing Rules

**Each story must be completable in ONE context window (~one iteration).**

Ralph spawns a fresh instance per iteration with no memory. If a story is too big, the LLM runs out of context and produces broken code.

### Right-Sized Stories ✅
- Add a database column and migration
- Add a UI component to existing page
- Create a single API endpoint
- Update server action with new logic
- Add filter dropdown to a list
- Write tests for one module

### Too Big - Split These ❌
- "Build the entire dashboard"
- "Add authentication"
- "Refactor the API"
- "Create user management"

**Rule of thumb:** If you can't describe the change in 2-3 sentences, it's too big.

### Splitting Example

**Original (too big):**
> "Add friends outreach track with different messaging"

**Split into:**
1. US-001: Add investorType field to database
2. US-002: Add type toggle to investor list UI
3. US-003: Create friend-specific phase progression logic
4. US-004: Create friend message templates
5. US-005: Wire up task generation for friends
6. US-006: Add filter by type

Each is one focused change that can be completed and verified independently.

## Acceptance Criteria Rules

Each criterion must be something that can be **verified/checked**, not vague.

### Good Criteria ✅
- "Button displays 'Save' text"
- "API returns 200 with user object"
- "Database column `status` accepts values: 'active', 'inactive'"
- "npm run typecheck passes"
- "Form validates email format before submission"

### Bad Criteria ❌
- "Works correctly"
- "Is fast"
- "Looks good"
- "Handles errors properly"

**Always include:** `npm run typecheck passes` (or equivalent for your stack)

**For frontend stories:** Include "Verify in browser" as criterion

## Output Location

Save the PRD to: `tasks/prd-[feature-name-kebab-case].md`

Example: `tasks/prd-user-avatar-upload.md`

## Next Steps

After generating the PRD, tell the user:

```
PRD saved to tasks/prd-[name].md

Next steps:
1. Review and adjust the PRD as needed
2. Convert to Ralph format:
   "Convert tasks/prd-[name].md to prd.json using the ralph-converter skill"
3. Run Ralph:
   ./scripts/ralph/ralph.sh 10
```
