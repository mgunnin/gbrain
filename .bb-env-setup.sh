#!/usr/bin/env bash
# bb runs this once in each new worktree it creates (`env bash .bb-env-setup.sh`,
# cwd = the new worktree). Untracked files such as .env.local arrive first via
# .worktreeinclude. Keep it fast and idempotent; a non-zero exit makes bb
# discard the worktree, so only a failed dependency install is fatal.
set -euo pipefail

say() { printf '[bb-env-setup] %s\n' "$*"; }
start=$SECONDS

# Node version from .node-version / .nvmrc, when fnm is available.
if command -v fnm >/dev/null 2>&1 && { [ -f .node-version ] || [ -f .nvmrc ]; }; then
  eval "$(fnm env --shell bash)" >/dev/null 2>&1 || true
  fnm use --install-if-missing --silent-if-unchanged >/dev/null 2>&1 \
    || say "fnm could not switch Node; using $(node -v 2>/dev/null || echo none)"
fi

# Dependencies, chosen by lockfile. Each uses the machine-wide cache or store
# and installs exactly what the lockfile says.
if [ -f pnpm-lock.yaml ]; then
  say "pnpm install (frozen lockfile)"
  pnpm install --frozen-lockfile --prefer-offline
elif [ -f bun.lock ] || [ -f bun.lockb ]; then
  say "bun install (frozen lockfile)"
  bun install --frozen-lockfile
elif [ -f package-lock.json ]; then
  say "npm ci"
  npm ci --prefer-offline --no-audit --no-fund
elif [ -f yarn.lock ]; then
  say "yarn install (immutable)"
  yarn install --immutable
fi

if [ -f uv.lock ]; then
  say "uv sync (frozen)"
  uv sync --frozen
fi

# Repo-specific extras, optional and non-fatal: commit .bb-env-setup.local.sh
# beside this file for steps only this repo needs (codegen, Prisma, etc.).
if [ -f .bb-env-setup.local.sh ]; then
  say "running .bb-env-setup.local.sh"
  bash .bb-env-setup.local.sh || say ".bb-env-setup.local.sh failed; continuing"
fi

say "done in $((SECONDS - start))s"
