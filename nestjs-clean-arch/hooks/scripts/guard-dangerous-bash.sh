#!/bin/bash
# PreToolUse hook — guard against dangerous bash commands.
# Fires before every Bash tool invocation.
# Exit 0  → allow
# Exit 2  → deny/ask (JSON written to stderr)
set -euo pipefail

input=$(cat)

command=$(echo "$input" | jq -r '.tool_input.command // empty')

# Nothing to check — let it through
if [[ -z "$command" ]]; then
  echo '{"continue": true}'
  exit 0
fi

# ─── DENY: rm -rf targeting source directories ────────────────────────────────
# Blocks: rm -rf src  rm -rf test  rm -rf dist  (and ./src etc.)
# Allows: rm -rf node_modules  (normal dependency clean)
if echo "$command" | grep -qE 'rm\s+-rf\s+\.?/?(src|test|dist)(/|\s|$)'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "🚫 Blocked: rm -rf targeting a source directory (src / test / dist) is not allowed. Use targeted file removal instead."}' >&2
  exit 2
fi

# ─── DENY: Raw SQL destructive commands (case-insensitive via grep -i) ────────
# Equivalent to: ${command,,} bash-4 lowercase — uses grep -i for portability
if echo "$command" | grep -qiE '(drop[[:space:]]+table|drop[[:space:]]+database|truncate[[:space:]]+table)'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "🚫 Blocked: Destructive SQL command detected (DROP TABLE / DROP DATABASE / TRUNCATE TABLE). Use TypeORM migrations to manage schema changes safely."}' >&2
  exit 2
fi

# ─── DENY: Direct database reset (case-insensitive via grep -i) ───────────────
if echo "$command" | grep -qiE '(drop[[:space:]]+schema[[:space:]]+public|pg_dump[[:space:]]+--clean)'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "🚫 Blocked: Direct database reset command detected (DROP SCHEMA public / pg_dump --clean). Use the migration tooling instead."}' >&2
  exit 2
fi

# ─── ASK: migration:revert ────────────────────────────────────────────────────
if echo "$command" | grep -q 'migration:revert'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "ask"}, "systemMessage": "⚠️ migration:revert will roll back the last applied database migration. This is destructive and cannot be automatically undone — ensure you have a backup or fully understand the schema state you are reverting to before proceeding."}' >&2
  exit 2
fi

# ─── ASK: git push --force / git push -f ──────────────────────────────────────
if echo "$command" | grep -q 'git push' && \
   echo "$command" | grep -qE '(--force(\s|$)| -f(\s|$))'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "ask"}, "systemMessage": "⚠️ git push --force will overwrite the remote branch history. This permanently removes commits for all collaborators and cannot be undone on the remote. Confirm this is intentional and coordinated with your team."}' >&2
  exit 2
fi

# ─── ASK: git reset --hard ────────────────────────────────────────────────────
if echo "$command" | grep -qE 'git\s+reset\s+--hard'; then
  echo '{"hookSpecificOutput": {"permissionDecision": "ask"}, "systemMessage": "⚠️ git reset --hard will discard ALL uncommitted changes (staged and unstaged) and move HEAD to the target commit. Any unsaved local work will be permanently lost — confirm before proceeding."}' >&2
  exit 2
fi

# ─── All other commands: allow ────────────────────────────────────────────────
exit 0
