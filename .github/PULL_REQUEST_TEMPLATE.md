## Summary

Describe the user-visible behavior change and motivation.

## Verification

List the exact commands run and platforms exercised:

- [ ] `sh tests/recorder-test.sh`, `bash tests/recorder-test.sh`, `zsh tests/recorder-test.sh`
- [ ] `./tests/adapters-test.sh`
- [ ] `./tests/shell-test.sh`
- [ ] `./tests/e2e-test.sh`
- [ ] `shellcheck` across modified scripts

## Safety Checklist (for installer/uninstaller or hook changes)

- [ ] Invalid prerequisites/configuration fail in preflight before any filesystem mutation
- [ ] `--dry-run` performs zero filesystem mutations
- [ ] `--verify` is read-only and exits nonzero on machine-checkable failures
- [ ] Unrelated rc content, shell functions, JSON keys, and hooks are preserved
- [ ] `./uninstall.sh` removes only AHR-managed deltas
