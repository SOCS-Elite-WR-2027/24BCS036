# BreakdownBuddy — Git Workflow

## Repository Coordinates

- **Local repository root:** `c:\Users\acer\OneDrive\Desktop\mobile-application2`
- **Project directory:** `test-application2/`
- **Default branch:** `main`
- **Upstream tracking branch:** `origin/main`
- **Remote `origin`:** `https://github.com/SOCS-Elite-WR-2027/24BCS036.git` (fetch & push)
- **Baseline HEAD (before Phase 01 commit):** `b0acb5a` (`Merge remote main into local main`)
- **Configured Git hooks:** None (only default `.sample` files in `.git/hooks/`)

## Phase Commit Policy

The BreakdownBuddy 25-phase execution plan uses **one meaningful commit and one verified push per completed phase**:

1. Execute only the requested phase.
2. Never use `git reset --hard`, `git clean -fd`, history rewrites, `--force`, or `--force-with-lease`.
3. Never delete `.git` directories or overwrite `.env`, keys, certificates, or user data.
4. Stage **only** reviewed files belonging to the current phase (avoid blind `git add .`).
5. Use the exact phase commit message specified in the master prompt (for Phase 01: `feat(phase-01): audit and document project baseline`).
6. Push to `origin main` and verify that local `HEAD` matches `origin/main`.
7. If a push fails (auth, network, non-fast-forward, branch protection), stop and report safe recovery steps.

> **Note on existing template rules:** `test-application2/setup/AGENTS.md` describes the original template's 2-commit workflow (`primary commit` + `docs(changelog): record progression for <hash>`). Under the BreakdownBuddy 25-phase master prompt, **each phase uses exactly 1 commit** and records its progress in `PHASE_PROGRESS.md` and `docs/phases/PHASE_XX.md`. `setup/AGENTS.md` is intentionally preserved untouched.

## Mandatory Pre-Commit Gate

Because no pre-commit hook framework is installed, perform these checks manually before every commit:

1. Confirm current branch (`git branch -vv`) and remote (`git remote -v`).
2. Confirm no unfinished merge, rebase, or cherry-pick (`.git/MERGE_HEAD`, `REBASE_HEAD`, `CHERRY_PICK_HEAD`).
3. Inspect `git status --short` and review the diff of all changes.
4. Stage only reviewed phase files.
5. Verify no secrets, `.env`, credentials, private keys, `android/local.properties`, `*.log`, `klog_main.exe`, build output, or unrelated files are staged.
6. Run applicable formatters, linters, type checks, tests, and builds discovered in the repo (currently none exist because no app code is scaffolded).
7. Run `git diff --cached --check`.
8. Review `git diff --cached` for unintended changes, debug code, or sensitive data.
9. Commit only if all gates pass. Push and verify `git rev-parse HEAD` matches `git rev-parse origin/main`.

## Ignored Paths (`test-application2/.gitignore`)

- Build output: `**/.dart_tool/`, `**/build/`, `**/.idea/`, `**/*.iml`, `**/android/.gradle/`, `**/android/local.properties`, `**/.flutter-plugins-dependencies`, `*.cache.dill*`
- Session logs: `*.log` (except `!**/.gitkeep`)
- Keylogger build outputs: `**/keylogger/Windows/klog.exe`, `**/keylogger/Windows/klog_main.exe`, `*.obj`, `*.pdb`
- OS metadata: `.DS_Store`, `Thumbs.db`
