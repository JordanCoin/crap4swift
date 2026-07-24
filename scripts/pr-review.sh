#!/usr/bin/env bash
#
# crap4swift PR review — the "if Claude creates the PR, we know" flow.
#
# Owns the PR-creation moment: runs the tests, builds a diff-scoped risk map
# (CRAP = untested complexity + SwiftLint) for only the functions this branch
# changed, hands that map + the diff to a review agent, gates on the CRAP
# threshold, and (optionally) opens the PR with the review in its body.
#
# Usage:
#   scripts/pr-review.sh [base] [packageDir]
#
# Env:
#   CRAP4SWIFT   path to the crap4swift binary        (default: crap4swift on PATH)
#   REVIEW_CMD   agent command fed the prompt on stdin (default: "claude -p")
#   CREATE_PR    "1" to run `gh pr create` at the end  (default: 0)
#   STRICT_GATE  "1" to block PR creation when a changed fn is over threshold (default: 0)
#
set -uo pipefail

BASE="${1:-main}"
PKG="${2:-.}"
CRAP="${CRAP4SWIFT:-crap4swift}"
REVIEW_CMD="${REVIEW_CMD:-claude -p}"

echo "crap4swift: reviewing $(git -C "$PKG" rev-parse --abbrev-ref HEAD) vs ${BASE}…" >&2

# 1. Diff-scoped risk map. crap4swift runs `swift test` itself; JSON lands on stdout,
#    build noise on stderr. Exit 2 means a changed function is over threshold.
CONTEXT="$("$CRAP" --spm "$PKG" --changed "$BASE" --format review 2>/dev/null)"
GATE=$?

CHANGED=$(printf '%s' "$CONTEXT" | grep -o '"count" : [0-9]*' | grep -o '[0-9]*' || echo 0)
if [ "${CHANGED:-0}" = "0" ]; then
  echo "crap4swift: no changed functions with coverage data — nothing to review." >&2
fi

# 2. Hand the risk map + diff to the review agent.
DIFF="$(git -C "$PKG" diff "${BASE}...HEAD")"
PROMPT="$(cat "$(dirname "$0")/../docs/review-prompt.md" 2>/dev/null || echo 'Review this PR.')

## RISK MAP (crap4swift: CRAP = complexity² · (1−coverage)³ + complexity)
${CONTEXT}

## DIFF
${DIFF}"

REVIEW="$(printf '%s' "$PROMPT" | ${REVIEW_CMD} 2>/dev/null || echo '(review agent unavailable — showing risk map only)')"

# 3. Emit the review + gate status.
printf '%s\n' "$REVIEW"
if [ "$GATE" -eq 2 ]; then
  echo "" ; echo "⚠️  crap4swift gate: a changed function is over the CRAP threshold." >&2
fi

# 4. Optionally open the PR with the review in its body.
if [ "${CREATE_PR:-0}" = "1" ]; then
  if [ "$GATE" -eq 2 ] && [ "${STRICT_GATE:-0}" = "1" ]; then
    echo "crap4swift: STRICT_GATE set and threshold exceeded — not creating PR." >&2
    exit 2
  fi
  gh pr create --fill --body "$(printf '## crap4swift review\n\n%s\n' "$REVIEW")"
fi

exit "$GATE"
