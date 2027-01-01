> **Canonical agent-instruction file.** This file (AGENTS.md) is the single real instruction file for every agent/tool in this repo. CLAUDE.md is a symlink to it. Always edit AGENTS.md; never create a standalone CLAUDE.md or let the two diverge. Any reference elsewhere in this repo to "CLAUDE.md" means this file.

# JellyRock docs: agent instructions

## Before committing or pushing

**Always run `npm run check` before creating a commit.** If it fails, run `npm run fix` and re-run `npm run check` until it passes. CI runs the same `check` script and will fail the build on any formatting, lint, type-check or house-voice issue.

- `npm run check` = astro check (user-docs + dev-docs workspaces) + tsc on the tests + eslint + prettier --check + the voice check
- `npm run fix` = eslint --fix + prettier --write (fixes most formatting/lint issues automatically; a voice hit needs rewording by hand)

Do not bypass this. A failing `check` means a failing CI: don't push and hope.

## Landing

How far an agent may land a change here without asking. Landing is a push to `main`, a PR merge, a deploy command, or a change on a live host; a throwaway test in a scratch copy is not.

- **Level: `ask`.** Every change goes through a pull request, and the operator approves each merge: a merge to `main` starts `deploy.yml`, which publishes both docs sites once its checks pass. Opening a pull request is fine.
- **Always ask:** before merging a pull request, before starting `deploy.yml` or `shared-ui-bump.yml` by hand, and before anything a revert can't undo.
- **After landing without asking:** nothing lands that way here. After an approved merge, the session's report leads with what landed, the check that passed, and how to undo it (`git revert` of the merge commit, through a pull request).

## Repo facts

The facts the shared skills read, one slot each (they link `AGENTS.md#<slot>`).

### Capture types

decision, followup, lesson (a trap that cost time and still needs a fix)

### Public posture

`public`: committed text names no private repository or host, no person, email or home path, and no secret.

### Agent paths

none

### Docs check

none

### Verification commands

- `npm ci`: once in a fresh clone or worktree, before any command below, with the Node in `.nvmrc` and the npm in `package.json`'s `packageManager`.
- `npm run check`: the floor before every commit. CI runs the same script. It fetches the upstream docs and shared-ui, so it needs the network.
- `npm run build:strict`: builds both sites and fails on a warning not in `scripts/build-warnings-allowed.txt`. Run it after a change to the build, the config or a dependency.
- `npm run build && npm test`: the browser tests and screenshots (needs Docker). Run them after a change that can affect what a page renders.
- `npm run build && npm run test:visual:update`: only after a deliberate visual change whose diff you confirmed. Never generate baselines with a local browser.
- `bash scripts/voice-check/voice-check.sh [<file.md>…]`: the house voice of `.claude/rules/writing-style.md`, per tracked Markdown file against `.voice-baseline.tsv` (a file may only go down); `npm run check` runs it on every tracked `.md`. Reword a new hit, never raise the baseline; `--lower` locks in a file's gain.
- Never run `prettier --write` on the shared skills, rules or `.markdownlint-cli2.jsonc`: `.prettierignore` keeps them byte-identical to their upstream copies.

### Plan path

`~/.claude/plans/`

### Forge

backend: github
prs: always
