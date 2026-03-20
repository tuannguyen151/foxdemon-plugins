#!/usr/bin/env bash
# SessionStart hook: loads NestJS Clean Architecture project context
# Writes env vars to $CLAUDE_ENV_FILE and prints a friendly summary.
# Always exits 0 — must never crash a session start.

set -euo pipefail

# ---------------------------------------------------------------------------
# 1. Navigate to project dir
# ---------------------------------------------------------------------------
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$PROJECT_DIR" || true

# ---------------------------------------------------------------------------
# 2. Docker status for container app-api
# ---------------------------------------------------------------------------
DOCKER_STATUS="$(docker ps --filter name=app-api --format "{{.Status}}" 2>/dev/null || echo "")"
if [[ -n "$DOCKER_STATUS" ]]; then
  DOCKER_API_RUNNING="true"
  DOCKER_ICON="✅ running"
else
  DOCKER_API_RUNNING="false"
  DOCKER_ICON="❌ not running"
fi

# ---------------------------------------------------------------------------
# 3. Git info
# ---------------------------------------------------------------------------
GIT_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")"
UNCOMMITTED="$(git diff --name-only 2>/dev/null | wc -l | tr -d ' ' || echo "0")"
STAGED="$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ' || echo "0")"

# ---------------------------------------------------------------------------
# 4. Migration file count
# ---------------------------------------------------------------------------
MIGRATION_COUNT="$(find database/migrations -name "*.ts" 2>/dev/null | wc -l | tr -d ' ' || echo "0")"

# ---------------------------------------------------------------------------
# 5. Write env vars to CLAUDE_ENV_FILE (if available)
# ---------------------------------------------------------------------------
if [[ -n "${CLAUDE_ENV_FILE:-}" ]]; then
  {
    echo "DOCKER_API_RUNNING=${DOCKER_API_RUNNING}"
    echo "GIT_BRANCH=${GIT_BRANCH}"
  } >> "$CLAUDE_ENV_FILE" || true
fi

# ---------------------------------------------------------------------------
# 6. Print friendly context summary
# ---------------------------------------------------------------------------
cat <<EOF

🏗️  NestJS Clean Architecture — Session Ready

  Docker (app-api): ${DOCKER_ICON}
  Branch: ${GIT_BRANCH}  |  uncommitted: ${UNCOMMITTED} files  |  staged: ${STAGED} files
  Migrations: ${MIGRATION_COUNT} files

⚡ Quick commands (run in Docker):
  npm run test          — run all tests
  npm run migration:run — run pending migrations
  npm run start:dev     — start dev server

EOF

exit 0
