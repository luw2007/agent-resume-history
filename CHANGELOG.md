# Changelog

All notable changes to Agent Resume History are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-10

### Added

- Support for Antigravity CLI (`agy`) across Bash, Zsh, and Fish, recording `agy --resume UUID` via `~/.gemini/config/hooks.json` (`agent-resume-history.SessionStart`) and `adapters/agy-hooks.json`.
- CamelCase `conversationId` extraction and `agentId` subagent filtering in `bin/agent-resume-history-hook`.
- Auto-detected shell installation in `install.sh`: only `bash` and `python3` are mandatory by default; `zsh` and `fish` are configured when installed, and missing `bun` emits a note instead of blocking non-OMP/Pi users.
- `--strict` and `--shells <list>` options in `install.sh` for full-matrix CI and targeted shell installs.
- GitHub Actions `lint` job running `shellcheck`, shell syntax checks (`bash -n`, `zsh -n`, `fish -n`), Python compilation, and adapter JSON validation.
- Project governance and community files: `SECURITY.md`, `CHANGELOG.md`, `CODE_OF_CONDUCT.md`, issue forms (bug report and new agent CLI request), and PR template.

### Fixed

- Guarded GNU `stat` fallback probes in `lib/agent-resume-history.sh` and `bin/agent-resume-history-record` so failing `stat -f` stdout noise never breaks `0600` marker validation on Linux.
- Fixed Linux PTY hang in `tests/e2e-test.sh` by using `pty.fork()` (proper controlling terminal session) with a per-shell timeout guard.
- Fixed missing `-f` file test (`SC2157`) in `tests/e2e-test.sh` and resolved all `shellcheck` warnings across shell scripts.

## [0.1.0] - 2026-09-20

### Added

- Initial release supporting OMP (`omp`), Pi (`pi`), Claude Code (`claude`), Codex CLI (`code`), and TraeCode CLI (`traex`) across Bash, Zsh, and Fish.
- Idempotent installer (`install.sh` with `--dry-run` and `--verify`) and exact-delta uninstaller (`uninstall.sh`).
- Isolated recorder, adapter, shell/installer, and PTY end-to-end test suites.
