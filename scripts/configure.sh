#!/usr/bin/env bash
# Usage: scripts/configure.sh <github-username>
# Replaces the YOUR_GITHUB_USER placeholder everywhere (lowercase, as GHCR requires for image names).
set -euo pipefail
cd "$(dirname "$0")/.."
USER_NAME="${1:?usage: scripts/configure.sh <github-username>}"
LOWER=$(echo "$USER_NAME" | tr '[:upper:]' '[:lower:]')
grep -rl "YOUR_GITHUB_USER" --exclude-dir=.git --exclude-dir=.terraform . | while read -r f; do
  if [[ "$f" == *"/argocd/"* ]]; then
    sed -i.bak "s/YOUR_GITHUB_USER/${USER_NAME}/g" "$f"   # repo URL keeps your original casing
  else
    sed -i.bak "s/YOUR_GITHUB_USER/${LOWER}/g" "$f"
  fi
  rm -f "$f.bak"
done
echo "Configured for GitHub user: $USER_NAME"
