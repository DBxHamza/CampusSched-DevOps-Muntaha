#!/usr/bin/env bash
# dev -> main through a pull request. Usage: bash ci/release.sh "title"
set -euo pipefail
git push -q origin dev
gh pr create --base main --head dev --title "$1" --body "$1

🤖 Generated with [Claude Code](https://claude.com/claude-code)"
sleep 5
gh pr merge dev --merge
