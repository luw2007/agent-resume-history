#!/usr/bin/env bash
# tests/shell-test.sh - Focused integration tests for Fish, Bash, and Zsh wrappers & installer
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

for prerequisite in bash zsh fish python3 bun; do
    if ! command -v "$prerequisite" >/dev/null 2>&1; then
        echo "ERROR: '$prerequisite' is required for shell integration tests." >&2
        exit 1
    fi
done

echo "Running Agent Resume History (AHR) shell & installer integration tests..."

TMP_TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST_DIR"' EXIT INT TERM

TEST_HOME="$TMP_TEST_DIR/home"
TEST_AHR_HOME="$TMP_TEST_DIR/ahr_install"
mkdir -p "$TEST_HOME" "$TEST_AHR_HOME"

export HOME="$TEST_HOME"
export AHR_HOME="$TEST_AHR_HOME"
export AHR_FORCE_INTERACTIVE="1"

# -------------------------------------------------------------
# 1. Test install.sh
# -------------------------------------------------------------
echo "==> 1. Testing install.sh in clean HOME"

# Pre-populate current and legacy Code hooks plus Trae and Antigravity to test non-destructive merge
mkdir -p "$HOME/.code" "$HOME/.codex" "$HOME/.trae/cli" "$HOME/.gemini/config" "$HOME/.config/fish"
cat > "$HOME/.code/hooks.json" << 'EOF'
{
  "hooks": {
    "PreToolUse": [
      { "type": "command", "command": "echo existing_code_hook" }
    ],
    "SessionStart": [
      {
        "matcher": "custom",
        "hooks": [
          {
            "type": "command",
            "command": "\"${AHR_HOME:-$HOME/.local/share/agent-resume-history}/bin/agent-resume-history-hook\" 2>/dev/null || :",
            "timeout": 5
          },
          { "type": "command", "command": "echo existing_session_sibling" }
        ]
      }
    ]
  }
}
EOF

cat > "$HOME/.codex/hooks.json" << 'EOF'
{
  "hooks": {
    "PreToolUse": [
      { "type": "command", "command": "echo existing_pre_hook" }
    ]
  }
}
EOF

cat > "$HOME/.trae/cli/hooks.json" << 'EOF'
{
  "hooks": {
    "PreToolUse": [
      { "type": "command", "command": "echo existing_trae_hook" }
    ]
  }
}
EOF

cat > "$HOME/.gemini/config/hooks.json" << 'EOF'
{
  "existing-agy-hook": {
    "PreToolUse": [
      {
        "matcher": "run_command",
        "hooks": [
          { "type": "command", "command": "echo existing_agy_hook" }
        ]
      }
    ]
  },
  "agent-resume-history": {
    "SessionStart": [
      {
        "type": "command",
        "command": "\"${AHR_HOME:-$HOME/.local/share/agent-resume-history}/bin/agent-resume-history-hook\" 2>/dev/null || :; printf '{}\\n'",
        "timeout": 5
      },
      { "type": "command", "command": "echo existing_agy_sibling" }
    ]
  }
}
EOF


# Dry-run must validate and report exact targets without creating anything.
DRY_HOME="$TMP_TEST_DIR/dry_home"
DRY_AHR_HOME="$TMP_TEST_DIR/dry_install"
mkdir -p "$DRY_HOME"
DRY_BEFORE="$TMP_TEST_DIR/dry_before.txt"
DRY_AFTER="$TMP_TEST_DIR/dry_after.txt"
python3 - "$DRY_HOME" "$DRY_AHR_HOME" "$DRY_BEFORE" <<'PYEOF'
import hashlib, pathlib, sys
roots = [pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])]
out = pathlib.Path(sys.argv[3])
rows = []
for root in roots:
    rows.append(f"ROOT {root} {root.exists()}")
    if root.exists():
        for path in sorted(root.rglob("*")):
            digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "-"
            rows.append(f"{path.relative_to(root)} {path.stat().st_mode:o} {digest}")
out.write_text("\n".join(rows) + "\n")
PYEOF
DRY_OUTPUT=$(HOME="$DRY_HOME" AHR_HOME="$DRY_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --dry-run)
python3 - "$DRY_HOME" "$DRY_AHR_HOME" "$DRY_AFTER" <<'PYEOF'
import hashlib, pathlib, sys
roots = [pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])]
out = pathlib.Path(sys.argv[3])
rows = []
for root in roots:
    rows.append(f"ROOT {root} {root.exists()}")
    if root.exists():
        for path in sorted(root.rglob("*")):
            digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "-"
            rows.append(f"{path.relative_to(root)} {path.stat().st_mode:o} {digest}")
out.write_text("\n".join(rows) + "\n")
PYEOF
cmp -s "$DRY_BEFORE" "$DRY_AFTER" || { echo "FAIL: --dry-run mutated filesystem state"; exit 1; }
printf '%s\n' "$DRY_OUTPUT" | grep -qF "PLAN copy: $WORKSPACE_ROOT/bin/agent-resume-history-hook -> $DRY_AHR_HOME/bin/agent-resume-history-hook" || { echo "FAIL: --dry-run omitted exact hook target"; exit 1; }
printf '%s\n' "$DRY_OUTPUT" | grep -qF "PLAN configure shell: $DRY_HOME/.bashrc -> source $DRY_AHR_HOME/shell/agent-resume-history.sh" || { echo "FAIL: --dry-run omitted exact shell target"; exit 1; }
printf '%s\n' "$DRY_OUTPUT" | grep -qF "PLAN merge hook: $DRY_HOME/.code/hooks.json -> hooks.SessionStart" || { echo "FAIL: --dry-run omitted exact hook JSON target"; exit 1; }
printf '%s\n' "$DRY_OUTPUT" | grep -qF "PLAN merge hook: $DRY_HOME/.gemini/config/hooks.json -> agent-resume-history.SessionStart" || { echo "FAIL: --dry-run omitted exact agy hook JSON target"; exit 1; }
# Installation copies only the declared runtime allowlist, never extra source
# artifacts that happen to sit beside a managed binary.
UNLISTED_SOURCE="$WORKSPACE_ROOT/bin/.ahr-unlisted-test"
trap 'rm -f "$UNLISTED_SOURCE"; rm -rf "$TMP_TEST_DIR"' EXIT INT TERM
printf 'must not install\n' > "$UNLISTED_SOURCE"

# The install root itself must never be followed when it is a symbolic link.
SYMLINK_HOME="$TMP_TEST_DIR/symlink_home"
SYMLINK_REAL_TARGET="$TMP_TEST_DIR/symlink_real_target"
SYMLINK_AHR_HOME="$TMP_TEST_DIR/symlink_install"
mkdir -p "$SYMLINK_HOME" "$SYMLINK_REAL_TARGET"
ln -s "$SYMLINK_REAL_TARGET" "$SYMLINK_AHR_HOME"
set +e
HOME="$SYMLINK_HOME" AHR_HOME="$SYMLINK_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --dry-run >/dev/null 2>&1
SYMLINK_DRY_STATUS=$?
set -e
[ "$SYMLINK_DRY_STATUS" -ne 0 ] || { echo "FAIL: --dry-run accepted a symbolic-link install root"; exit 1; }
set +e
HOME="$SYMLINK_HOME" AHR_HOME="$SYMLINK_AHR_HOME" "$WORKSPACE_ROOT/install.sh" >/dev/null 2>&1
SYMLINK_INSTALL_STATUS=$?
set -e
[ "$SYMLINK_INSTALL_STATUS" -ne 0 ] || { echo "FAIL: install accepted a symbolic-link install root"; exit 1; }
[ -z "$(find "$SYMLINK_REAL_TARGET" -mindepth 1 -print -quit)" ] || { echo "FAIL: symlink target was mutated"; exit 1; }

set +e
"$WORKSPACE_ROOT/install.sh" --unknown >/dev/null 2>&1
UNKNOWN_STATUS=$?
set -e
[ "$UNKNOWN_STATUS" -eq 2 ] || { echo "FAIL: unknown option did not exit 2"; exit 1; }

set +e
"$WORKSPACE_ROOT/install.sh" --verify >/dev/null 2>&1
PREINSTALL_VERIFY_STATUS=$?
set -e
[ ! -e "$TEST_AHR_HOME/bin/.ahr-unlisted-test" ] || { echo "FAIL: installer copied an unlisted source artifact"; exit 1; }
rm -f "$UNLISTED_SOURCE"
[ "$PREINSTALL_VERIFY_STATUS" -ne 0 ] || { echo "FAIL: --verify passed before installation"; exit 1; }

# Flexible prerequisites: default install succeeds without fish/bun; --strict rejects; --shells selects subset.
MIN_BIN="$TMP_TEST_DIR/min_bin"
MIN_HOME="$TMP_TEST_DIR/min_home"
MIN_AHR_HOME="$TMP_TEST_DIR/min_ahr_home"
mkdir -p "$MIN_BIN" "$MIN_HOME"
for tool in bash python3 env mkdir cp chmod rm cmp cat grep dirname mktemp sh touch; do
    tool_path="$(command -v "$tool")"
    ln -sf "$tool_path" "$MIN_BIN/$tool"
done
set +e
PATH="$MIN_BIN" HOME="$MIN_HOME" AHR_HOME="$MIN_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --strict --dry-run >/dev/null 2>&1
STRICT_MISSING_STATUS=$?
set -e
[ "$STRICT_MISSING_STATUS" -ne 0 ] || { echo "FAIL: --strict accepted missing fish/zsh/bun"; exit 1; }
[ ! -e "$MIN_AHR_HOME" ] || { echo "FAIL: --strict --dry-run mutated filesystem"; exit 1; }

MIN_INSTALL_OUT=$(PATH="$MIN_BIN" HOME="$MIN_HOME" AHR_HOME="$MIN_AHR_HOME" "$WORKSPACE_ROOT/install.sh")
printf '%s\n' "$MIN_INSTALL_OUT" | grep -qF "SKIP shell block (not installed): $MIN_HOME/.config/fish/config.fish" || { echo "FAIL: minimal install did not report skipped fish"; exit 1; }
printf '%s\n' "$MIN_INSTALL_OUT" | grep -qF "NOTE: bun not found;" || { echo "FAIL: minimal install did not note missing bun"; exit 1; }
[ -f "$MIN_HOME/.bashrc" ] && [ ! -e "$MIN_HOME/.config/fish/config.fish" ] || { echo "FAIL: minimal install touched unrequested fish config"; exit 1; }
PATH="$MIN_BIN" HOME="$MIN_HOME" AHR_HOME="$MIN_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --verify >/dev/null

SUBSET_HOME="$TMP_TEST_DIR/subset_home"
SUBSET_AHR_HOME="$TMP_TEST_DIR/subset_ahr_home"
mkdir -p "$SUBSET_HOME"
HOME="$SUBSET_HOME" AHR_HOME="$SUBSET_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --shells bash,zsh >/dev/null
[ -f "$SUBSET_HOME/.bashrc" ] && [ -f "$SUBSET_HOME/.zshrc" ] && [ ! -e "$SUBSET_HOME/.config/fish/config.fish" ] || { echo "FAIL: --shells bash,zsh did not limit configured rc files"; exit 1; }
HOME="$SUBSET_HOME" AHR_HOME="$SUBSET_AHR_HOME" "$WORKSPACE_ROOT/install.sh" --verify --shells bash,zsh >/dev/null
set +e
"$WORKSPACE_ROOT/install.sh" --shells bogus >/dev/null 2>&1
BAD_SHELL_STATUS=$?
set -e
[ "$BAD_SHELL_STATUS" -eq 2 ] || { echo "FAIL: invalid --shells did not exit 2"; exit 1; }
echo "  [OK] Strict options, auto-detected shells, --shells subset, dry-run no-mutation, and failing pre-install verify"
"$WORKSPACE_ROOT/install.sh" --strict

VERIFY_OUTPUT=$("$WORKSPACE_ROOT/install.sh" --verify)
printf '%s\n' "$VERIFY_OUTPUT" | grep -qF "Verification passed: installed artifacts and registrations are complete." || { echo "FAIL: --verify omitted success summary"; exit 1; }
printf '%s\n' "$VERIFY_OUTPUT" | grep -qF "MANUAL hook trust:" || { echo "FAIL: --verify claimed or omitted manual hook trust state"; exit 1; }

# Verify is read-only: hash the complete isolated HOME and install tree before/after.
VERIFY_BEFORE="$TMP_TEST_DIR/verify_before.txt"
VERIFY_AFTER="$TMP_TEST_DIR/verify_after.txt"
python3 - "$HOME" "$AHR_HOME" "$VERIFY_BEFORE" <<'PYEOF'
import hashlib, pathlib, sys
rows = []
for root in map(pathlib.Path, sys.argv[1:3]):
    for path in sorted(root.rglob("*")):
        digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "-"
        rows.append(f"{root}|{path.relative_to(root)}|{path.stat().st_mode:o}|{digest}")
pathlib.Path(sys.argv[3]).write_text("\n".join(rows) + "\n")
PYEOF
"$WORKSPACE_ROOT/install.sh" --verify >/dev/null
python3 - "$HOME" "$AHR_HOME" "$VERIFY_AFTER" <<'PYEOF'
import hashlib, pathlib, sys
rows = []
for root in map(pathlib.Path, sys.argv[1:3]):
    for path in sorted(root.rglob("*")):
        digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "-"
        rows.append(f"{root}|{path.relative_to(root)}|{path.stat().st_mode:o}|{digest}")
pathlib.Path(sys.argv[3]).write_text("\n".join(rows) + "\n")
PYEOF
cmp -s "$VERIFY_BEFORE" "$VERIFY_AFTER" || { echo "FAIL: --verify mutated filesystem state"; exit 1; }
echo "  [OK] Verify is read-only and separates machine checks from manual trust"

# Verify files copied into AHR_HOME
for f in bin/agent-resume-history-hook bin/agent-resume-history-record lib/agent-resume-history.sh adapters/pi-session.ts adapters/claude-settings.json adapters/codex-hooks.json adapters/traex-hooks.json adapters/agy-hooks.json shell/agent-resume-history.sh shell/agent-resume-history.fish; do
    if [ ! -f "$TEST_AHR_HOME/$f" ]; then
        echo "FAIL: $TEST_AHR_HOME/$f not found after install"
        exit 1
    fi
done
echo "  [OK] Installed artifact tree verified"

# Verify idempotency before exercising an AHR_HOME path migration.
"$WORKSPACE_ROOT/install.sh" >/dev/null
# Reinstalling with a new absolute AHR_HOME must update managed rc source
# paths rather than silently preserving the previous install location.
ORIGINAL_AHR_HOME="$AHR_HOME"
MOVED_AHR_HOME="$TMP_TEST_DIR/ahr_install_moved"
AHR_HOME="$MOVED_AHR_HOME" "$WORKSPACE_ROOT/install.sh" >/dev/null
grep -qF "$MOVED_AHR_HOME/shell/agent-resume-history.sh" "$HOME/.bashrc" || { echo "FAIL: reinstall did not update Bash source path"; exit 1; }
grep -qF "$MOVED_AHR_HOME/shell/agent-resume-history.fish" "$HOME/.config/fish/config.fish" || { echo "FAIL: reinstall did not update Fish source path"; exit 1; }
grep -qF "$ORIGINAL_AHR_HOME/shell/agent-resume-history.sh" "$HOME/.bashrc" && { echo "FAIL: old Bash source path remained after reinstall"; exit 1; }
python3 - "$HOME/.code/hooks.json" <<'PYEOF'
import json, pathlib, sys
data = json.loads(pathlib.Path(sys.argv[1]).read_text())
managed = [group for group in data["hooks"]["SessionStart"] if "agent-resume-history-hook" in json.dumps(group)]
assert len(managed) == 1, f"Expected one AHR hook after reinstall, got {len(managed)}"
PYEOF
rm -rf "$MOVED_AHR_HOME"
AHR_HOME="$ORIGINAL_AHR_HOME" "$WORKSPACE_ROOT/install.sh" >/dev/null
echo "  [OK] Reinstall updates managed shell paths for a changed AHR_HOME"

# A machine-checkable drift must make verification fail without repairing it.
chmod -x "$TEST_AHR_HOME/bin/agent-resume-history-record"
set +e
DRIFT_OUTPUT=$("$WORKSPACE_ROOT/install.sh" --verify 2>&1)
DRIFT_STATUS=$?
set -e
[ "$DRIFT_STATUS" -ne 0 ] || { echo "FAIL: --verify passed with a non-executable recorder"; exit 1; }
printf '%s\n' "$DRIFT_OUTPUT" | grep -qF "FAIL not executable: $TEST_AHR_HOME/bin/agent-resume-history-record" || { echo "FAIL: --verify did not identify recorder drift"; exit 1; }
[ ! -x "$TEST_AHR_HOME/bin/agent-resume-history-record" ] || { echo "FAIL: --verify repaired state instead of remaining read-only"; exit 1; }
chmod +x "$TEST_AHR_HOME/bin/agent-resume-history-record"

# Installed content drift is a machine-checkable failure and remains untouched.
printf '\n# drift\n' >> "$TEST_AHR_HOME/shell/agent-resume-history.sh"
set +e
CONTENT_DRIFT_OUTPUT=$("$WORKSPACE_ROOT/install.sh" --verify 2>&1)
CONTENT_DRIFT_STATUS=$?
set -e
[ "$CONTENT_DRIFT_STATUS" -ne 0 ] || { echo "FAIL: --verify passed with changed installed content"; exit 1; }
printf '%s\n' "$CONTENT_DRIFT_OUTPUT" | grep -qF "FAIL artifact differs from release: $TEST_AHR_HOME/shell/agent-resume-history.sh" || { echo "FAIL: --verify did not identify artifact content drift"; exit 1; }
grep -qF '# drift' "$TEST_AHR_HOME/shell/agent-resume-history.sh" || { echo "FAIL: --verify repaired artifact content"; exit 1; }
cp "$WORKSPACE_ROOT/shell/agent-resume-history.sh" "$TEST_AHR_HOME/shell/agent-resume-history.sh"
echo "  [OK] Verify detects installed artifact content drift without mutation"
echo "  [OK] Verify returns nonzero on machine-checkable drift without mutation"
# Check that rc files have only 1 AHR block
for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.config/fish/config.fish"; do
    count=$(grep -c "# >>> agent-resume-history initialize >>>" "$rc" || :)
    if [ "$count" -ne 1 ]; then
        echo "FAIL: $rc contains $count AHR blocks (expected 1)"
        exit 1
    fi
done
echo "  [OK] RC files idempotently configured with single block"

# Verify both Code paths and Trae preserved existing hooks and added one SessionStart entry
python3 - <<PYEOF
import json

for path in ("$HOME/.code/hooks.json", "$HOME/.codex/hooks.json"):
    with open(path) as f:
        code_hooks = json.load(f)
    assert "PreToolUse" in code_hooks["hooks"], f"Code PreToolUse lost from {path}!"
    assert len(code_hooks["hooks"].get("SessionStart", [])) == 1, f"Code AHR hook not idempotent in {path}!"
with open("$HOME/.code/hooks.json") as f:
    mixed = json.load(f)["hooks"]["SessionStart"]
assert len(mixed) == 1, f"Mixed SessionStart group was split: {mixed}"
assert mixed[0].get("matcher") == "custom", f"Mixed group matcher was lost: {mixed}"
commands = [hook.get("command") for hook in mixed[0]["hooks"]]
assert "echo existing_session_sibling" in commands, f"Mixed group sibling was lost: {mixed}"
assert sum("agent-resume-history-hook" in command for command in commands) == 1, f"Managed hook was not deduplicated: {mixed}"

with open("$HOME/.trae/cli/hooks.json") as f:
    trae_hooks = json.load(f)
assert "PreToolUse" in trae_hooks["hooks"], "Trae PreToolUse lost!"
assert len(trae_hooks["hooks"].get("SessionStart", [])) == 1, "Trae AHR hook not idempotent!"

with open("$HOME/.gemini/config/hooks.json") as f:
    agy_hooks = json.load(f)
assert "existing-agy-hook" in agy_hooks, "Antigravity existing named hook lost!"
agy_ss = agy_hooks["agent-resume-history"]["SessionStart"]
agy_cmds = [hook.get("command") for hook in agy_ss]
assert "echo existing_agy_sibling" in agy_cmds, f"Antigravity SessionStart sibling lost: {agy_ss}"
assert sum("agent-resume-history-hook" in cmd for cmd in agy_cmds) == 1, f"Antigravity AHR hook not idempotent: {agy_ss}"
print("  [OK] Hooks JSON merged cleanly and preserved existing hooks")
PYEOF

# Verify malformed existing hooks.json causes failure and preflight ensures zero mutations
echo "==> 1b. Testing malformed and non-object hooks.json handling in install.sh"

SNAPSHOT_DIR="$TMP_TEST_DIR/snapshot_1b"

snapshot_state() {
    local invalid_target="$1"
    rm -rf "$SNAPSHOT_DIR"
    mkdir -p "$SNAPSHOT_DIR"
    cp -R "$AHR_HOME" "$SNAPSHOT_DIR/ahr_target"
    cp "$HOME/.bashrc" "$SNAPSHOT_DIR/bashrc"
    cp "$HOME/.zshrc" "$SNAPSHOT_DIR/zshrc"
    cp "$HOME/.config/fish/config.fish" "$SNAPSHOT_DIR/fish_config"
    cp "$invalid_target" "$SNAPSHOT_DIR/invalid_hooks"
}

assert_non_mutating() {
    local invalid_target="$1"
    local desc="$2"
    if ! cmp -s "$SNAPSHOT_DIR/invalid_hooks" "$invalid_target"; then
        echo "FAIL: invalid hook file $invalid_target was modified after failed install ($desc)"
        exit 1
    fi
    if ! cmp -s "$SNAPSHOT_DIR/bashrc" "$HOME/.bashrc"; then
        echo "FAIL: ~/.bashrc was modified after failed install ($desc)"
        exit 1
    fi
    if ! cmp -s "$SNAPSHOT_DIR/zshrc" "$HOME/.zshrc"; then
        echo "FAIL: ~/.zshrc was modified after failed install ($desc)"
        exit 1
    fi
    if ! cmp -s "$SNAPSHOT_DIR/fish_config" "$HOME/.config/fish/config.fish"; then
        echo "FAIL: fish config was modified after failed install ($desc)"
        exit 1
    fi
    if ! diff -r "$SNAPSHOT_DIR/ahr_target" "$AHR_HOME" >/dev/null 2>&1; then
        echo "FAIL: AHR target directory was modified after failed install ($desc)"
        exit 1
    fi
}

# Test 1: Malformed JSON syntax in ~/.code/hooks.json
BAD_HOOKS_CONTENT="{\ninvalid_json: true,\n"
printf "%b" "$BAD_HOOKS_CONTENT" > "$HOME/.code/hooks.json"
snapshot_state "$HOME/.code/hooks.json"

set +e
"$WORKSPACE_ROOT/install.sh" >/dev/null 2>&1
INSTALL_STATUS=$?
set -e

if [ "$INSTALL_STATUS" -eq 0 ]; then
    echo "FAIL: install.sh succeeded on malformed hooks.json (expected non-zero)"
    exit 1
fi
assert_non_mutating "$HOME/.code/hooks.json" "malformed JSON syntax"

# Test 2: Non-object JSON root in ~/.code/hooks.json
printf "[\"not\", \"a\", \"json\", \"object\"]\n" > "$HOME/.code/hooks.json"
snapshot_state "$HOME/.code/hooks.json"

set +e
"$WORKSPACE_ROOT/install.sh" >/dev/null 2>&1
NON_OBJ_STATUS=$?
set -e

if [ "$NON_OBJ_STATUS" -eq 0 ]; then
    echo "FAIL: install.sh succeeded on non-object root hooks.json (expected non-zero)"
    exit 1
fi
assert_non_mutating "$HOME/.code/hooks.json" "non-object JSON root"

# Test 3: Later hook target ~/.trae/hooks.json malformed does not mutate earlier configs or target
cat > "$HOME/.code/hooks.json" << 'EOF'
{
  "hooks": {
    "PreToolUse": [
      { "type": "command", "command": "echo existing_code_hook" }
    ]
  }
}
EOF
printf "%b" "$BAD_HOOKS_CONTENT" > "$HOME/.trae/hooks.json"
snapshot_state "$HOME/.trae/hooks.json"

set +e
"$WORKSPACE_ROOT/install.sh" >/dev/null 2>&1
LATER_STATUS=$?
set -e

if [ "$LATER_STATUS" -eq 0 ]; then
    echo "FAIL: install.sh succeeded when later ~/.trae/hooks.json was malformed"
    exit 1
fi
assert_non_mutating "$HOME/.trae/hooks.json" "malformed later hook target"
rm -f "$HOME/.trae/hooks.json"

# Test 4: Missing/empty configs remain allowed (empty hooks file)
touch "$HOME/.trae/hooks.json"
"$WORKSPACE_ROOT/install.sh" >/dev/null
python3 - <<PYEOF
import json
with open("$HOME/.trae/hooks.json") as f:
    trae_root = json.load(f)
assert isinstance(trae_root, dict), "~/.trae/hooks.json root must be object"
assert len(trae_root["hooks"].get("SessionStart", [])) == 1, "SessionStart not added to empty hooks.json"
PYEOF
rm -f "$HOME/.trae/hooks.json"

# Test 5: Malformed ~/.gemini/config/hooks.json fails preflight without mutating anything
cp "$HOME/.gemini/config/hooks.json" "$TMP_TEST_DIR/agy_hooks.backup"
printf '{"agent-resume-history": ["not-an-object"]}\n' > "$HOME/.gemini/config/hooks.json"
snapshot_state "$HOME/.gemini/config/hooks.json"
set +e
"$WORKSPACE_ROOT/install.sh" >/dev/null 2>&1
AGY_BAD_STATUS=$?
set -e
if [ "$AGY_BAD_STATUS" -eq 0 ]; then
    echo "FAIL: install.sh succeeded when ~/.gemini/config/hooks.json had non-object agent-resume-history"
    exit 1
fi
assert_non_mutating "$HOME/.gemini/config/hooks.json" "malformed agy hooks.json"

# Empty ~/.gemini/config/hooks.json is allowed and populated cleanly
: > "$HOME/.gemini/config/hooks.json"
"$WORKSPACE_ROOT/install.sh" >/dev/null
python3 - <<PYEOF
import json
with open("$HOME/.gemini/config/hooks.json") as f:
    agy_root = json.load(f)
assert isinstance(agy_root, dict), "~/.gemini/config/hooks.json root must be object"
assert len(agy_root["agent-resume-history"]["SessionStart"]) == 1, "SessionStart not added to empty agy hooks.json"
PYEOF
cp "$TMP_TEST_DIR/agy_hooks.backup" "$HOME/.gemini/config/hooks.json"

echo "  [OK] Preflight correctly prevented mutations on malformed/non-object hooks JSON"

# Restore valid hooks.json for subsequent tests
cat > "$HOME/.code/hooks.json" << 'EOF'
{
  "hooks": {
    "PreToolUse": [
      { "type": "command", "command": "echo existing_code_hook" }
    ],
    "SessionStart": [
      {
        "matcher": "custom",
        "hooks": [
          {
            "type": "command",
            "command": "\"${AHR_HOME:-$HOME/.local/share/agent-resume-history}/bin/agent-resume-history-hook\" 2>/dev/null || :",
            "timeout": 5
          },
          { "type": "command", "command": "echo existing_session_sibling" }
        ]
      }
    ]
  }
}
EOF
"$WORKSPACE_ROOT/install.sh" >/dev/null


# 2-5. Mock agent binaries and Bash, Zsh, Fish wrapper tests
# shellcheck source=./shell-wrappers-test.sh disable=SC1091
. "$SCRIPT_DIR/shell-wrappers-test.sh"

# -------------------------------------------------------------
# 6. Test uninstall.sh safety and managed-delta cleanup
# -------------------------------------------------------------
echo "==> 6. Testing uninstall.sh"
# Uninstall must reject a later malformed managed block before changing any
# earlier rc file, hook file, or the install tree.
cp "$HOME/.bashrc" "$TMP_TEST_DIR/uninstall_bashrc.before"
cp "$HOME/.code/hooks.json" "$TMP_TEST_DIR/uninstall_code.before"
printf '\n%s\n' '# >>> agent-resume-history initialize >>>' >> "$HOME/.config/fish/config.fish"
set +e
"$WORKSPACE_ROOT/uninstall.sh" >/dev/null 2>&1
UNINSTALL_PREFLIGHT_STATUS=$?
set -e
[ "$UNINSTALL_PREFLIGHT_STATUS" -ne 0 ] || { echo "FAIL: uninstall accepted malformed managed block"; exit 1; }
cmp -s "$TMP_TEST_DIR/uninstall_bashrc.before" "$HOME/.bashrc" || { echo "FAIL: uninstall changed bashrc before later preflight failure"; exit 1; }
cmp -s "$TMP_TEST_DIR/uninstall_code.before" "$HOME/.code/hooks.json" || { echo "FAIL: uninstall changed hooks before later preflight failure"; exit 1; }
[ -d "$TEST_AHR_HOME" ] || { echo "FAIL: uninstall removed install tree before later preflight failure"; exit 1; }
python3 - "$HOME/.config/fish/config.fish" <<'PYEOF'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
marker = "\n# >>> agent-resume-history initialize >>>\n"
assert text.endswith(marker)
path.write_text(text[:-len(marker)])
PYEOF
echo "  [OK] Uninstall validates every managed surface before mutation"

# Exact managed hook cleanup must preserve similarly named unrelated hooks.
# Add an unrelated hook containing AHR text; uninstall must not remove it.
python3 - "$HOME/.code/hooks.json" <<'PYEOF'
import json, pathlib, sys
path = pathlib.Path(sys.argv[1])
data = json.loads(path.read_text())
data["hooks"]["SessionStart"].append({
    "hooks": [{"type": "command", "command": "echo agent-resume-history unrelated"}]
})
path.write_text(json.dumps(data, indent=2) + "\n")
PYEOF

# Perform the successful uninstall after preflight safety checks.
# Uninstall removes only allowlisted runtime artifacts and preserves unrelated
# content in a custom install directory.
printf 'keep\n' > "$TEST_AHR_HOME/unrelated.txt"
"$WORKSPACE_ROOT/uninstall.sh"

# Check target dir deleted
# The custom target remains because it contains unrelated user content.
[ -d "$TEST_AHR_HOME" ] || { echo "FAIL: custom install root with unrelated content was removed"; exit 1; }
[ "$(cat "$TEST_AHR_HOME/unrelated.txt")" = "keep" ] || { echo "FAIL: unrelated install-tree content was removed"; exit 1; }
for rel in bin/agent-resume-history-hook bin/agent-resume-history-record lib/agent-resume-history.sh adapters/pi-session.ts adapters/claude-settings.json adapters/codex-hooks.json adapters/traex-hooks.json adapters/agy-hooks.json shell/agent-resume-history.sh shell/agent-resume-history.fish; do
    [ ! -e "$TEST_AHR_HOME/$rel" ] || { echo "FAIL: managed artifact remained after uninstall: $rel"; exit 1; }
done
# Check rc files cleaned
for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.config/fish/config.fish"; do
    if grep -qF "# >>> agent-resume-history initialize >>>" "$rc" 2>/dev/null; then
        echo "FAIL: $rc still contains AHR block after uninstall"
        exit 1
    fi
done

# Check hooks.json cleaned of AHR hooks but retained original PreToolUse hook
python3 - <<PYEOF
import json

for path in ("$HOME/.code/hooks.json", "$HOME/.codex/hooks.json"):
    with open(path) as f:
        code_hooks = json.load(f)
    assert "PreToolUse" in code_hooks["hooks"], f"Code PreToolUse hook missing after uninstall from {path}!"
    session_start = code_hooks["hooks"].get("SessionStart", [])
    assert not any("agent-resume-history-hook" in json.dumps(item) for item in session_start), f"AHR hook remained in {path}!"
    if path.endswith("/.code/hooks.json"):
        assert any("echo agent-resume-history unrelated" in json.dumps(item) for item in session_start), "Unrelated similarly named hook was removed!"

        assert any(group.get("matcher") == "custom" and any(hook.get("command") == "echo existing_session_sibling" for hook in group.get("hooks", [])) for group in session_start if isinstance(group, dict)), "Mixed SessionStart matcher or sibling was removed!"
with open("$HOME/.trae/cli/hooks.json") as f:
    trae_hooks = json.load(f)
assert "PreToolUse" in trae_hooks["hooks"], "Trae PreToolUse hook missing after uninstall!"
assert not any("agent-resume-history-hook" in json.dumps(item) for item in trae_hooks["hooks"].get("SessionStart", [])), "AHR hook remained in Trae hooks!"

with open("$HOME/.gemini/config/hooks.json") as f:
    agy_hooks = json.load(f)
assert "existing-agy-hook" in agy_hooks, "Antigravity existing named hook missing after uninstall!"
agy_ss = agy_hooks["agent-resume-history"]["SessionStart"]
assert not any("agent-resume-history-hook" in json.dumps(item) for item in agy_ss), f"AHR hook remained in Antigravity hooks: {agy_ss}"
assert any(item.get("command") == "echo existing_agy_sibling" for item in agy_ss), f"Antigravity sibling handler was removed: {agy_ss}"

print("  [OK] Uninstall verified: target removed, rc cleaned, hooks reverted cleanly")
PYEOF

echo "All shell and installer tests passed successfully!"
