# Inbox Zero — Local Cleanup Guide

This guide explains how to clean up local development artifacts created while working on **Inbox Zero**.

Use cleanup when you want to:

- free disk space
- reset the local emulated dev environment
- remove generated local state/caches
- stop local Docker resources started for development

> **Important:** Cleanup can delete local data (including local DB data under `.context/local-dev/` or Docker volumes). Read the options carefully before running destructive commands.

## What the local setup creates

### Emulated local dev (`pnpm local:start`)
Creates/uses:

- `.context/local-dev/` (generated secrets, local state, native DB data when native backend is used)
- Checkout-specific Docker Compose project/volume when Docker backend is used (project name like `inboxzero-local-<hash>`)
- Next.js build/dev output (for example `apps/web/.next/`)

### General project dev artifacts (may exist)
- `node_modules/` (root and workspace packages)
- `.turbo/` cache
- `apps/web/.next/`
- local log/temp files

## Safe cleanup (recommended first)

### 1) Stop running dev processes
If `pnpm local:start` or `pnpm dev` is running, stop it with `Ctrl+C`.

### 2) Run the cleanup script (interactive)

```bash
chmod +x guide/cleanup.sh
./guide/cleanup.sh
```

The script defaults to a **safe mode** and asks before destructive actions.

## Automation script options

```bash
./guide/cleanup.sh --help
```

Common examples:

```bash
# Interactive cleanup (prompts)
./guide/cleanup.sh

# Remove local emulated state (.context/local-dev) after confirmation
./guide/cleanup.sh --local-state

# Stop/remove Docker resources created by local:start (checkout-specific project)
./guide/cleanup.sh --docker-local

# Remove app build/cache artifacts (.next, .turbo)
./guide/cleanup.sh --build-cache

# Remove node_modules (root + workspaces) - destructive/reinstall required
./guide/cleanup.sh --node-modules

# Full local reset (prompts unless --yes is passed)
./guide/cleanup.sh --all

# Non-interactive (use with care)
./guide/cleanup.sh --all --yes
```

## Manual cleanup commands (if you prefer)

### Remove local emulated state (resets local:start data)

```bash
rm -rf .context/local-dev
```

This deletes local emulated credentials/state and native local DB data stored there.

### Remove Next.js/Turbo build caches

```bash
rm -rf apps/web/.next
rm -rf .turbo
```

### Remove dependencies (requires reinstall)

```bash
rm -rf node_modules
rm -rf apps/web/node_modules
pnpm store prune   # optional
```

Then reinstall:

```bash
pnpm install
```

### Docker cleanup for local emulated backend (`pnpm local:start --backend docker`)

`local:start` uses `docker-compose.local.yml` with a checkout-specific project name like:

`inboxzero-local-<hash>`

To find matching projects:

```bash
docker compose ls
```

To stop/remove one specific project (replace `<project-name>`):

```bash
docker compose -p <project-name> -f docker-compose.local.yml down -v
```

> Only remove projects/volumes you recognize as Inbox Zero local-dev resources.

### Docker cleanup for full local docker stack (`docker/docker-compose.local.yml`)

If you used the local docker run scripts/compose setup:

```bash
docker compose -f docker/docker-compose.local.yml down
```

Add `-v` only if you intentionally want to delete volumes.

## After cleanup

To start fresh local emulated dev:

```bash
pnpm install
pnpm local:start
```

Or use the helper script:

```bash
./guide/local-setup.sh
```
