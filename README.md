# Agent Resume History

[![Test](https://github.com/luw2007/agent-resume-history/actions/workflows/test.yml/badge.svg)](https://github.com/luw2007/agent-resume-history/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/luw2007/agent-resume-history)](https://github.com/luw2007/agent-resume-history/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Shells](https://img.shields.io/badge/shells-Bash%20%7C%20Zsh%20%7C%20Fish-informational)](#support-matrix)
[![Platforms](https://img.shields.io/badge/platforms-macOS%20%7C%20Linux-informational)](#requirements)

Resume the exact AI agent session you just left with a single Up-arrow keystroke:

```text
$ agy
...work in the session...
$ exit
$ <press Up>
agy --resume 019d1234-5678-7000-8000-123456789abc
```

Agent Resume History (AHR) wraps supported interactive AI coding CLIs in Bash, Zsh, and Fish. When a fresh session starts, a lightweight lifecycle adapter writes its canonical session UUID to a private `0600` marker file. When the agent exits, AHR removes the marker, appends the exact resume command to your shell history, and preserves the agent's original exit status.

## Support matrix

| Agent CLI | Command | Recorded resume command | Adapter mechanism | Bash | Zsh | Fish |
| --- | --- | --- | --- | :---: | :---: | :---: |
| Antigravity CLI | `agy` | `agy --resume UUID` | `~/.gemini/config/hooks.json` (`SessionStart`) | Yes | Yes | Yes |
| Claude Code | `claude` | `claude --resume UUID` | Per-run `--settings` (`SessionStart`) | Yes | Yes | Yes |
| Codex CLI | `code` | `code resume UUID` | `~/.code/hooks.json` & `~/.codex/hooks.json` | Yes | Yes | Yes |
| TraeCode CLI | `traex` | `traex resume UUID` | `~/.trae/cli/hooks.json` & `~/.trae/hooks.json` | Yes | Yes | Yes |
| OMP | `omp` | `omp --resume UUID` | Per-run `-e adapters/pi-session.ts` | Yes | Yes | Yes |
| Pi | `pi` | `pi --session UUID` | Per-run `-e adapters/pi-session.ts` | Yes | Yes | Yes |

AHR only tracks fresh interactive sessions on macOS and Linux. Help, version, print/non-interactive invocations, utility subcommands, explicit resume, continue, and fork invocations bypass tracking completely with zero overhead.

## How it works

```mermaid
sequenceDiagram
    participant Shell as Interactive Shell (Bash/Zsh/Fish)
    participant AHR as AHR Wrapper & Marker (0600)
    participant CLI as Agent CLI (agy/claude/code/traex/omp/pi)
    participant Adapter as SessionStart Adapter & Recorder

    Shell->>AHR: Run agent (fresh interactive invocation)
    AHR->>AHR: Create private 0600 marker in $AHR_HOME/run/
    AHR->>CLI: Launch with AHR_RUN_FILE=<marker>
    CLI->>Adapter: Fire SessionStart with session/conversation UUID
    Adapter->>AHR: Validate UUID & marker, atomically write UUID
    CLI-->>AHR: Exit with status N
    AHR->>AHR: Validate, read, and unlink marker
    AHR->>Shell: Append exact resume command to shell history
    AHR-->>Shell: Return original exit status N
```

## Requirements

- **Required**: Bash 3.2+ (to run the installer) and Python 3 (for safe JSON hook merging and the native hook helper)
- **Shells**: Auto-detected among installed `bash`, `zsh`, and `fish` (or choose explicitly with `--shells bash,zsh`, or require all with `--strict`)
- **Optional**: Bun (only required if you use OMP or Pi's TypeScript lifecycle adapter; Antigravity, Claude Code, Codex, and Traex do not need Bun)

Agent CLIs themselves do not need to be installed beforehand; AHR wraps them dynamically when present on `PATH`.

## Install

Never pipe an unverified script straight into a shell. Clone or download a pinned release tag, preview with `--dry-run`, then install.

### Clone a pinned release tag

```bash
VERSION=v0.2.0
git clone https://github.com/luw2007/agent-resume-history.git
cd agent-resume-history
git checkout --detach "$VERSION"
./install.sh --dry-run
./install.sh
```

### Download a pinned release archive

```bash
VERSION=v0.2.0
workdir="$(mktemp -d)"
curl --fail --location \
  "https://github.com/luw2007/agent-resume-history/archive/refs/tags/$VERSION.tar.gz" \
  --output "$workdir/agent-resume-history-$VERSION.tar.gz"
tar -xzf "$workdir/agent-resume-history-$VERSION.tar.gz" -C "$workdir"
cd "$workdir/agent-resume-history-${VERSION#v}"
./install.sh --dry-run
./install.sh
```

### Custom install location and options

The default install directory is `~/.local/share/agent-resume-history`. Set an absolute `AHR_HOME` to install elsewhere (use the same `AHR_HOME` for `--verify`, uninstall, and future shells):

```bash
AHR_HOME="$HOME/tools/agent-resume-history" ./install.sh --dry-run
AHR_HOME="$HOME/tools/agent-resume-history" ./install.sh
```

Installer flags:

| Flag | Purpose |
| --- | --- |
| `--dry-run` | Run full preflight validation and print exact planned file changes without writing anything |
| `--verify` | Read-only verification of installed artifacts, executable bits, shell blocks, and hook registrations |
| `--shells bash,zsh` | Configure or verify only the specified subset of shells (`bash`, `zsh`, `fish`) |
| `--strict` | Require all three shells (`bash`, `zsh`, `fish`) and `bun` (used in CI and full-matrix setups) |

## Safety and security

AHR is designed to touch your shell and agent configuration conservatively:

- **Preflight before mutation**: Invalid JSON, malformed AHR blocks, unwritable destinations, missing requested prerequisites, and user-writable symlink components fail before any file is written.
- **Private markers**: Per-run markers live in mode-`0700` `$AHR_HOME/run/` with mode `0600`, validated for ownership, permissions, regular-file type, and non-symlink status on both write and read.
- **Canonical UUID allowlist**: Only canonical 36-character hex UUIDs are accepted; arbitrary text, paths, or multiline strings are rejected.
- **Atomic, non-destructive edits**: Shell rc blocks and JSON hook files are updated via atomic temp-file replacement while preserving unrelated keys, hooks, functions, and file permissions.
- **Zero telemetry**: AHR makes no network calls at runtime.

See [SECURITY.md](SECURITY.md) for the full security model and vulnerability reporting instructions.

## Files changed by installation

A normal install copies runtime artifacts under `AHR_HOME`:

- `bin/` (`agent-resume-history-hook`, `agent-resume-history-record`)
- `lib/` (`agent-resume-history.sh`)
- `adapters/` (`agy-hooks.json`, `claude-settings.json`, `codex-hooks.json`, `pi-session.ts`, `traex-hooks.json`)
- `shell/` (`agent-resume-history.sh`, `agent-resume-history.fish`)

It adds one delimited AHR block to each configured shell file (creating a missing file only after preflight passes):

- `~/.bashrc` (and `~/.bash_profile` only when it already exists)
- `~/.zshrc`
- `~/.config/fish/config.fish`

It additively merges one `SessionStart` hook while preserving all unrelated keys and hooks:

- `~/.gemini/config/hooks.json` (`agent-resume-history.SessionStart` for Antigravity CLI)
- `~/.code/hooks.json` and `~/.codex/hooks.json` (`hooks.SessionStart` for Codex CLI)
- `~/.trae/cli/hooks.json` and `~/.trae/hooks.json` (`hooks.SessionStart` for TraeCode CLI)

## Existing shell functions

Fish can faithfully copy functions. If `omp`, `pi`, `claude`, `code`, `traex`, or `agy` is already a Fish function when AHR is sourced, AHR copies it once to a private `_ahr_original_<name>` function and composes around it. Re-sourcing does not wrap it again.

Bash and Zsh do not offer a portable, faithful function-copy mechanism across supported versions. AHR leaves an existing function of the same name untouched. To opt a custom function into AHR, delegate explicitly to `ahr_run`:

```bash
agy() { ahr_run agy "$@"; }
```

Aliases and executable commands on `PATH` are resolved automatically.

## Approve native hooks

Antigravity CLI automatically loads `~/.gemini/config/hooks.json` with no extra prompt.

Codex and Traex may require approval for non-managed hooks. Open each installed CLI, run `/hooks`, review the command pointing to `~/.local/share/agent-resume-history/bin/agent-resume-history-hook`, and approve it if prompted. Because Codex and Traex hook trust is private application state, `./install.sh --verify` reports it as a manual follow-up rather than claiming a pass.

## First smoke test

1. Restart your shell, or source the rc file that the installer configured.
2. Start a fresh interactive session (for example, `agy`, `claude`, or `omp`).
3. Exit the agent.
4. Press Up once and confirm the recalled command is the exact resume command (such as `agy --resume <uuid>`).
5. Press Enter to resume.

## Troubleshooting

### `--dry-run` rejects a hooks file

Repair the reported JSON file. AHR refuses to overwrite or reinterpret invalid JSON; nothing is mutated when preflight fails.

### `--verify` reports a missing shell block

Run `./install.sh` again with the same `HOME` and `AHR_HOME`, then restart your shell. Installation is idempotent.

### A command is not wrapped in Bash or Zsh

Check `type <command>`. If it is already a shell function, compose it explicitly with `ahr_run` as shown above.

### OMP or Pi does not record a session

Confirm `bun --version` succeeds and run `./install.sh --verify`. The lifecycle adapter intentionally ignores child/non-UI sessions and non-resumable sessions.

### Codex or Traex does not record a session

Run `/hooks` inside the CLI, approve the AHR hook, and start a fresh session.

### History contains no resume entry

AHR requires an interactive shell and a fresh interactive agent run. Explicit resume, continue, fork, help, version, utility subcommands, and print/non-interactive invocations are intentionally excluded.

## Uninstall

From the checked-out repository, with the same `AHR_HOME` used to install:

```bash
./uninstall.sh
```

Uninstall removes only the exact AHR-managed shell blocks, exact AHR hook registrations, allowlisted runtime artifacts, and managed directories that are empty afterward. Unrelated shell content, functions, JSON keys, hooks, and extra files under a custom `AHR_HOME` are preserved.

## Development

Run the test suites from the repository root (all suites use isolated temporary `HOME`/`AHR_HOME` directories, mock binaries, real shell processes, and zero LLM API calls):

```bash
sh tests/recorder-test.sh
bash tests/recorder-test.sh
zsh tests/recorder-test.sh
./tests/adapters-test.sh
./tests/shell-test.sh
./tests/e2e-test.sh
```

Run static checks with ShellCheck:

```bash
shellcheck -s sh bin/agent-resume-history-record lib/agent-resume-history.sh tests/recorder-test.sh tests/adapters-test.sh
shellcheck -s bash install.sh uninstall.sh shell/agent-resume-history.sh tests/shell-test.sh tests/e2e-test.sh
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines and [CHANGELOG.md](CHANGELOG.md) for release history.

## License

MIT. See [LICENSE](LICENSE).
