#!/usr/bin/env bash
set -euo pipefail

# Build the skills/ directory for meta-package publication
# Copies all skill packages into skills/ for @vofus-skills meta-package
# Usage: ./scripts/build.sh

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PACKAGES_DIR="$ROOT_DIR/packages"
SKILLS_DIR="$ROOT_DIR/skills"

echo "Building skills/ from packages/..."

# Clean and recreate skills directory
rm -rf "$SKILLS_DIR"
mkdir -p "$SKILLS_DIR"

# Copy each skill package
for pkg in "$PACKAGES_DIR"/*/; do
  [[ -d "$pkg" ]] || continue
  skill_name="$(basename "$pkg")"

  # Skip if not a valid skill (no SKILL.md)
  if [[ ! -f "$pkg/SKILL.md" ]]; then
    echo "  ⊘ Skipping '$skill_name' (no SKILL.md)"
    continue
  fi

  # Copy only the files listed in package.json "files" field, or all if not specified
  dest="$SKILLS_DIR/$skill_name"
  mkdir -p "$dest"

  # Always copy SKILL.md
  cp "$pkg/SKILL.md" "$dest/"

  # Copy directories listed in files
  for dir in scripts references assets; do
    if [[ -d "$pkg/$dir" ]]; then
      cp -r "$pkg/$dir" "$dest/"
    fi
  done

  echo "  ✓ $skill_name"
done

echo ""
echo "Built $(find "$SKILLS_DIR" -name "SKILL.md" | wc -l) skills in $SKILLS_DIR"
echo "Ready for: npm publish (meta-package)"
