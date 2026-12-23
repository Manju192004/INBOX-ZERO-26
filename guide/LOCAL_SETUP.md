# Inbox Zero — Local Setup Guide

This guide explains how to run **Inbox Zero** locally for development. It is based on the repository `README.md` and the current project scripts.

## What you get (recommended local dev mode)

The default local dev flow uses an **isolated emulated environment** started by `pnpm local:start`.

It starts:

- Next.js web app
- Isolated PostgreSQL (native or Docker, depending on backend)
- Redis + Redis HTTP endpoint
- Mail-provider emulators (Google/Microsoft)
- Billing and email-delivery emulators
- LLM emulator

It also applies migrations and waits for services to be ready.

**No OAuth credentials or AI API keys are required** for this mode. AI responses are canned (useful for testing app flows, not model quality).

## Prerequisites

### Required

- **OS:** macOS or Linux (Windows via WSL)
- **Node.js:** `24.x` (matches `package.json` engines)
- **pnpm:** version pinned in `package.json` (`pnpm@12.18.0`)
- **Git**

### Database/Redis backend (one of these)

- **Docker Desktop** with Docker Compose (recommended/easiest), OR
- **Native PostgreSQL + Redis** (macOS example: `brew install postgresql@16 redis`)

> `pnpm local:start` auto-selects native services when available; you can force a backend with `--backend docker` or `--backend native`.

## Quick Start (recommended)

From the repository root:

```bash
# 1) Install dependencies
pnpm install

# 2) Start local emulated dev environment
pnpm local:start
```

Then open:

- http://localhost:3000/mail

Sign in with the local demo accounts:

- Google: `developer@example.com`
- Microsoft: `developer@outlook.test`

Notes:
- The Google mailbox contains demo messages.
- Demo users have onboarding completed.
- Premium checks are bypassed for local development.

## Using the automation script

A helper script is provided at `guide/local-setup.sh`.

From the repository root:

```bash
chmod +x guide/local-setup.sh
./guide/local-setup.sh
```

### Script options

```bash
./guide/local-setup.sh --help
```

Common examples:

```bash
# Install deps + start local dev (default)
./guide/local-setup.sh

# Only check prerequisites and install dependencies (do not start app)
./guide/local-setup.sh --no-start

# Start on a different app port
./guide/local-setup.sh --port 3001

# Force Docker backend
./guide/local-setup.sh --backend docker

# Force native backend
./guide/local-setup.sh --backend native
```

## How local dev data is stored

`pnpm local:start` stores generated credentials/seed data and service addresses under:

- `.context/local-dev/`

Behavior (per README):

- Existing `.env` files are left unchanged and ignored by this launcher.
- Native database data stays under `.context/local-dev/`.
- Docker database data stays in a checkout-specific Docker volume.
- Restarts preserve database data and credentials.
- Redis caches and provider/emulator state start fresh on each run.

## Stopping local dev

Press **Ctrl+C** in the terminal running `pnpm local:start`.

To start again:

```bash
pnpm local:start
```

## Useful local dev options

```bash
# Show local:start options
pnpm local:start --help

# Use a different port if 3000 is occupied
pnpm local:start --port 3001

# Select backend explicitly
pnpm local:start --backend docker
pnpm local:start --backend native
```

## Real-provider development (advanced / optional)

For development against real Google/Microsoft/AI providers, use your own environment files and the normal dev flow (not the emulated launcher):

```bash
pnpm setup        # CLI setup wizard (project setup flow)
# configure env files/credentials as needed
pnpm dev
```

See the project docs for full configuration:

- Contributing guide: https://docs.getinboxzero.com/contributing
- Self-hosting docs: https://docs.getinboxzero.com/hosting/quick-start

## Troubleshooting

### Node version mismatch
`local:start` requires Node 24. Check:

```bash
node -v
```

If needed, switch with your Node version manager (nvm/fnm/asdf) to Node 24.

### pnpm not found / wrong version
This repo pins pnpm in `package.json` (`pnpm@12.18.0`). Recommended:

```bash
corepack enable
corepack prepare pnpm@12.18.0 --activate
pnpm -v
```

### Docker backend errors
- Make sure Docker Desktop is running.
- Verify:

```bash
docker info
docker compose version
```

### Native backend errors
If using `--backend native`, ensure these are installed and on PATH:

- `initdb`
- `postgres`
- `redis-server`

macOS:

```bash
brew install postgresql@16 redis
```

### Port 3000 already in use
Run on another port:

```bash
pnpm local:start --port 3001
```

### Stale/broken local state
If local emulated setup gets into a bad state, use the cleanup script (see `guide/CLEANUP.md`) and start again.
