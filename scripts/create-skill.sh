#!/usr/bin/env bash
set -euo pipefail

# Create a new skill package in the monorepo
# Usage: ./scripts/create-skill.sh <skill-name> [description]

SKILL_NAME="${1:-}"
DESCRIPTION="${2:-A new AI agent skill}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PACKAGES_DIR="$ROOT_DIR/packages"

# Validate skill name
if [[ -z "$SKILL_NAME" ]]; then
  echo "Usage: $0 <skill-name> [description]"
  echo "  skill-name: lowercase, kebab-case, max 64 chars, [a-z0-9-]"
  exit 1
fi

# Validate name format
if [[ ! "$SKILL_NAME" =~ ^[a-z0-9][a-z0-9-]*[a-z0-9]$ ]] && [[ ! "$SKILL_NAME" =~ ^[a-z0-9]$ ]]; then
  echo "Error: Invalid skill name '$SKILL_NAME'"
  echo "  - Must be lowercase letters, numbers, hyphens only"
  echo "  - No leading or trailing hyphens"
  echo "  - No consecutive hyphens"
  exit 1
fi

if [[ ${#SKILL_NAME} -gt 64 ]]; then
  echo "Error: Skill name exceeds 64 characters"
  exit 1
fi

if [[ -d "$PACKAGES_DIR/$SKILL_NAME" ]]; then
  echo "Error: Skill '$SKILL_NAME' already exists at $PACKAGES_DIR/$SKILL_NAME"
  exit 1
fi

# Create directories
SKILL_DIR="$PACKAGES_DIR/$SKILL_NAME"
mkdir -p "$SKILL_DIR/scripts" "$SKILL_DIR/references" "$SKILL_DIR/assets"

# Create SKILL.md from template
cat > "$SKILL_DIR/SKILL.md" << EOF
---
name: $SKILL_NAME
description: >-
  $DESCRIPTION
license: MIT
---

# $SKILL_NAME

## Overview

${DESCRIPTION}

## Setup

\`\`\`bash
# Setup instructions (if any)
\`\`\`

## Usage

\`\`\`bash
# Usage instructions
\`\`\`

## Reference

See [detailed reference](references/api-reference.md) for more details.
EOF

# Create package.json from template
cat > "$SKILL_DIR/package.json" << EOF
{
  "name": "@vofus-skills/$SKILL_NAME",
  "version": "1.0.0",
  "description": "$DESCRIPTION",
  "license": "MIT",
  "files": [
    "SKILL.md",
    "scripts",
    "references",
    "assets"
  ],
  "pi": {
    "skills": ["./"]
  },
  "publishConfig": {
    "access": "public"
  }
}
EOF

echo "✓ Created skill '$SKILL_NAME' at $SKILL_DIR"
echo ""
echo "Next steps:"
echo "  1. Edit $SKILL_DIR/SKILL.md with full instructions"
echo "  2. Add helper scripts to $SKILL_DIR/scripts/"
echo "  3. Test locally: ln -sf $SKILL_DIR ~/.agents/skills/$SKILL_NAME"
echo "  4. Publish: cd $SKILL_DIR && npm publish"
