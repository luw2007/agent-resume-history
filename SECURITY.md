# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| 0.2.x | Yes |
| < 0.2.0 | No |

## Security Model

Agent Resume History (AHR) integrates with interactive shells and agent lifecycle hooks. Its design enforces the following safety boundaries:

- **No runtime network calls**: AHR never contacts remote endpoints, sends telemetry, or downloads code at runtime.
- **Private per-run markers**: Marker files are created inside mode-`0700` `$AHR_HOME/run/` with mode `0600`. Both `agent-resume-history-record` and `ahr_read_and_remove_marker` verify that the marker path is absolute, a regular file (never a symlink, FIFO, or directory), owned by the current user, and strictly mode `0600`.
- **Canonical UUID validation**: Only 36-character hex UUIDs (`8-4-4-4-12`) are accepted and lowercased before writing or appending to shell history. Arbitrary strings, paths, shell metacharacters, and multiline inputs are rejected.
- **Preflight before mutation**: `install.sh` and `uninstall.sh` validate every managed destination, shell rc block, hook JSON file, and parent directory before making the first filesystem change. User-writable symlink components are rejected.
- **Atomic, exact-delta updates**: Managed rc blocks and JSON hook files are written via temporary files in the target directory and atomically replaced with preserved file modes. Uninstall removes only exact AHR-managed entries.

## Reporting a Vulnerability

Please do not report security vulnerabilities in public GitHub issues.

Use GitHub's private vulnerability reporting for this repository:

- https://github.com/luw2007/agent-resume-history/security/advisories/new

Include:

- A description of the vulnerability and affected component(s)
- Reproduction steps or a minimal proof of concept
- Your OS, shell version, and AHR version

We aim to acknowledge reports within 72 hours and coordinate a fix and disclosure timeline once confirmed.
