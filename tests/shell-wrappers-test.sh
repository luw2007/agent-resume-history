# tests/shell-wrappers-test.sh - Bash, Zsh, and Fish wrapper integration tests
# Sourced by tests/shell-test.sh with TEST_HOME, TEST_AHR_HOME, and TMP_TEST_DIR set.

# -------------------------------------------------------------
# 2. Setup mock agent binaries
# -------------------------------------------------------------
BIN_DIR="$TMP_TEST_DIR/bin"
mkdir -p "$BIN_DIR"
export PATH="$BIN_DIR:$PATH"

TEST_UUID="12345678-1234-4234-8234-123456789abc"

# Mock omp and pi: check -e flag, write UUID to AHR_RUN_FILE
cat > "$BIN_DIR/omp" << 'EOF'
#!/bin/sh
# Check if -e was passed
echo "MOCK_OMP_ARGS: $@" >> "$TMPDIR_MOCK/omp.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 42
EOF
chmod +x "$BIN_DIR/omp"

cat > "$BIN_DIR/pi" << 'EOF'
#!/bin/sh
echo "MOCK_PI_ARGS: $@" >> "$TMPDIR_MOCK/pi.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 43
EOF
chmod +x "$BIN_DIR/pi"

# Mock claude: check --settings flag
cat > "$BIN_DIR/claude" << 'EOF'
#!/bin/sh
echo "MOCK_CLAUDE_ARGS: $@" >> "$TMPDIR_MOCK/claude.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 44
EOF
chmod +x "$BIN_DIR/claude"

# Mock code (Codex binary)
cat > "$BIN_DIR/code" << 'EOF'
#!/bin/sh
echo "MOCK_CODE_ARGS: $@" >> "$TMPDIR_MOCK/code.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 45
EOF
chmod +x "$BIN_DIR/code"

# Mock traex (TraeCode binary)
cat > "$BIN_DIR/traex" << 'EOF'
#!/bin/sh
echo "MOCK_TRAEX_ARGS: $@" >> "$TMPDIR_MOCK/traex.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 46
EOF
chmod +x "$BIN_DIR/traex"

# Mock agy (Antigravity CLI binary)
cat > "$BIN_DIR/agy" << 'EOF'
#!/bin/sh
echo "MOCK_AGY_ARGS: $@" >> "$TMPDIR_MOCK/agy.log"
if [ -n "${AHR_RUN_FILE:-}" ] && [ -f "$AHR_RUN_FILE" ]; then
    echo "12345678-1234-4234-8234-123456789abc" > "$AHR_RUN_FILE"
fi
exit 47
EOF
chmod +x "$BIN_DIR/agy"

export TMPDIR_MOCK="$TMP_TEST_DIR/mock_logs"
mkdir -p "$TMPDIR_MOCK"

# -------------------------------------------------------------
# 3. Test Bash Wrapper
# -------------------------------------------------------------
echo "==> 3. Testing Bash integration"
cat > "$TMP_TEST_DIR/test_bash.sh" << 'EOF'
#!/usr/bin/env bash
set -e
set -o history
HISTFILE="$TMP_TEST_DIR/.bash_history"

# Pre-define caller variables to test that sourcing & running does not overwrite them
agent="orig_agent"
arg="orig_arg"
real_bin="orig_real_bin"
ahr_root="orig_ahr_root"
marker="orig_marker"
exit_code="orig_exit_code"
uuid="orig_uuid"
resume_cmd="orig_resume_cmd"
extra_flags="orig_extra_flags"
_ahr_cmd="orig_ahr_cmd"

verify_caller_vars() {
    local phase="$1"
    [ "$agent" = "orig_agent" ] || { echo "Caller var agent corrupted at $phase: $agent"; exit 1; }
    [ "$arg" = "orig_arg" ] || { echo "Caller var arg corrupted at $phase: $arg"; exit 1; }
    [ "$real_bin" = "orig_real_bin" ] || { echo "Caller var real_bin corrupted at $phase: $real_bin"; exit 1; }
    [ "$ahr_root" = "orig_ahr_root" ] || { echo "Caller var ahr_root corrupted at $phase: $ahr_root"; exit 1; }
    [ "$marker" = "orig_marker" ] || { echo "Caller var marker corrupted at $phase: $marker"; exit 1; }
    [ "$exit_code" = "orig_exit_code" ] || { echo "Caller var exit_code corrupted at $phase: $exit_code"; exit 1; }
    [ "$uuid" = "orig_uuid" ] || { echo "Caller var uuid corrupted at $phase: $uuid"; exit 1; }
    [ "$resume_cmd" = "orig_resume_cmd" ] || { echo "Caller var resume_cmd corrupted at $phase: $resume_cmd"; exit 1; }
    [ "$extra_flags" = "orig_extra_flags" ] || { echo "Caller var extra_flags corrupted at $phase: $extra_flags"; exit 1; }
    [ "$_ahr_cmd" = "orig_ahr_cmd" ] || { echo "Caller var _ahr_cmd corrupted at $phase: $_ahr_cmd"; exit 1; }
}

. "$TEST_AHR_HOME/shell/agent-resume-history.sh"
verify_caller_vars "after source"

# Test omp
res=0; omp my_param || res=$?
[ $res -eq 42 ] || { echo "Bash: omp exit code $res != 42"; exit 1; }

# Test pi
res=0; pi my_param || res=$?
[ $res -eq 43 ] || { echo "Bash: pi exit code $res != 43"; exit 1; }

# Test claude
res=0; claude my_param || res=$?
[ $res -eq 44 ] || { echo "Bash: claude exit code $res != 44"; exit 1; }

# Test code
res=0; code my_param || res=$?
[ $res -eq 45 ] || { echo "Bash: code exit code $res != 45"; exit 1; }

# Test traex
res=0; traex my_param || res=$?
[ $res -eq 46 ] || { echo "Bash: traex exit code $res != 46"; exit 1; }

# Test agy
res=0; agy my_param || res=$?
[ $res -eq 47 ] || { echo "Bash: agy exit code $res != 47"; exit 1; }

# Verify caller variables preserved after normal executions
verify_caller_vars "after tool runs"

# Test bypass cases (should not set AHR_RUN_FILE or record history)
res=0; AHR_RUN_FILE='' omp --help || res=$?
[ $res -eq 42 ] || exit 1

res=0; AHR_RUN_FILE='' pi --session "$TEST_UUID" || res=$?
[ $res -eq 43 ] || exit 1

res=0; AHR_RUN_FILE='' claude --resume "$TEST_UUID" || res=$?
[ $res -eq 44 ] || exit 1

res=0; AHR_RUN_FILE='' code resume "$TEST_UUID" || res=$?
[ $res -eq 45 ] || exit 1

res=0; AHR_RUN_FILE='' traex resume "$TEST_UUID" || res=$?
[ $res -eq 46 ] || exit 1

res=0; AHR_RUN_FILE='' agy --resume "$TEST_UUID" || res=$?
[ $res -eq 47 ] || exit 1

res=0; AHR_RUN_FILE='' agy --conversation="$TEST_UUID" || res=$?
[ $res -eq 47 ] || exit 1

res=0; AHR_RUN_FILE='' agy -c || res=$?
[ $res -eq 47 ] || exit 1

res=0; AHR_RUN_FILE='' agy -p "test prompt" || res=$?
[ $res -eq 47 ] || exit 1

res=0; AHR_RUN_FILE='' agy conversations list || res=$?
[ $res -eq 47 ] || exit 1

# Accurate bypass of -p and --print
res=0; AHR_RUN_FILE='' omp -p "test prompt" || res=$?
[ $res -eq 42 ] || exit 1

res=0; AHR_RUN_FILE='' omp --print "test prompt" || res=$?
[ $res -eq 42 ] || exit 1

res=0; AHR_RUN_FILE='' pi -p "test prompt" || res=$?
[ $res -eq 43 ] || exit 1

res=0; AHR_RUN_FILE='' pi --print "test prompt" || res=$?
[ $res -eq 43 ] || exit 1

# Regression test: pi --fork bypass calls underlying fake exactly once, returns original status, and appends no resume entry
pi_resume_before=$(history | grep -c "pi --session $TEST_UUID$" || true)
pi_fork_calls_before=$(grep -c "^MOCK_PI_ARGS: --fork$" "$TMPDIR_MOCK/pi.log" 2>/dev/null || true)
res=0; pi --fork || res=$?
[ $res -eq 43 ] || { echo "Bash: pi --fork exit code $res != 43"; exit 1; }
pi_fork_calls_after=$(grep -c "^MOCK_PI_ARGS: --fork$" "$TMPDIR_MOCK/pi.log" 2>/dev/null || true)
[ $((pi_fork_calls_after - pi_fork_calls_before)) -eq 1 ] || { echo "Bash: pi --fork fake called $((pi_fork_calls_after - pi_fork_calls_before)) != 1 times"; exit 1; }
pi_resume_after=$(history | grep -c "pi --session $TEST_UUID$" || true)
[ "$pi_resume_before" -eq "$pi_resume_after" ] || { echo "Bash: pi --fork appended resume entry to history"; exit 1; }
# Direct bypass logic checks
_ahr_should_bypass omp --print "test" || exit 1
_ahr_should_bypass omp -p "test" || exit 1
_ahr_should_bypass pi --print "test" || exit 1
_ahr_should_bypass pi -p "test" || exit 1
_ahr_should_bypass pi --fork || exit 1

if _ahr_should_bypass omp --prompt "test"; then
    echo "omp --prompt must not bypass"
    exit 1
fi
if _ahr_should_bypass pi --prompt "test"; then
    echo "pi --prompt must not bypass"
    exit 1
fi
_ahr_should_bypass agy --resume "$TEST_UUID" || exit 1
_ahr_should_bypass agy --resume="$TEST_UUID" || exit 1
_ahr_should_bypass agy --conversation "$TEST_UUID" || exit 1
_ahr_should_bypass agy --conversation="$TEST_UUID" || exit 1
_ahr_should_bypass agy -r "$TEST_UUID" || exit 1
_ahr_should_bypass agy -c || exit 1
_ahr_should_bypass agy --continue || exit 1
_ahr_should_bypass agy -p "test" || exit 1
_ahr_should_bypass agy --print "test" || exit 1
_ahr_should_bypass agy --prompt "test" || exit 1
_ahr_should_bypass agy conversations list || exit 1
_ahr_should_bypass agy models || exit 1
if _ahr_should_bypass agy -i "test"; then
    echo "agy -i must not bypass"
    exit 1
fi
if _ahr_should_bypass agy --prompt-interactive "test"; then
    echo "agy --prompt-interactive must not bypass"
    exit 1
fi

verify_caller_vars "after bypass runs"
# Write history to file to verify
history -w "$TMP_TEST_DIR/bash_hist.txt"
EOF
chmod +x "$TMP_TEST_DIR/test_bash.sh"
export TEST_AHR_HOME TEST_UUID TMP_TEST_DIR
bash "$TMP_TEST_DIR/test_bash.sh"
echo "  Checking Bash history..."
python3 - <<PYEOF
with open("$TMP_TEST_DIR/bash_hist.txt") as f:
    lines = [l.strip() for l in f.readlines() if l.strip()]

expected = [
    "omp --resume $TEST_UUID",
    "pi --session $TEST_UUID",
    "claude --resume $TEST_UUID",
    "code resume $TEST_UUID",
    "traex resume $TEST_UUID",
    "agy --resume $TEST_UUID"
]

for cmd in expected:
    assert cmd in lines, f"Expected '{cmd}' in bash history, got: {lines}"
    assert lines.count(cmd) == 1, f"Expected exactly 1 '{cmd}', got {lines.count(cmd)}"

# Ensure bypass calls did not add duplicate or bypass resume commands
assert lines.count(f"omp --resume {expected[0].split()[-1]}") == 1
assert lines.count(f"pi --session {expected[1].split()[-1]}") == 1
assert not any(l == "pi --fork $TEST_UUID" or l == "pi --resume $TEST_UUID" for l in lines)

print("  [OK] Bash integration passed for all 6 tools + status preservation + bypass suppression")
PYEOF

# -------------------------------------------------------------
# 4. Test Zsh Wrapper
# -------------------------------------------------------------
echo "==> 4. Testing Zsh integration"
cat > "$TMP_TEST_DIR/test_zsh.zsh" << 'EOF'
#!/usr/bin/env zsh
set -e
HISTSIZE=100
SAVEHIST=100
setopt SHARE_HISTORY

agent="orig_agent"
arg="orig_arg"
real_bin="orig_real_bin"
ahr_root="orig_ahr_root"
marker="orig_marker"
exit_code="orig_exit_code"
uuid="orig_uuid"
resume_cmd="orig_resume_cmd"
extra_flags="orig_extra_flags"
_ahr_cmd="orig_ahr_cmd"

verify_caller_vars() {
    phase="$1"
    [ "$agent" = "orig_agent" ] || { echo "Zsh: Caller var agent corrupted at $phase: $agent"; exit 1; }
    [ "$arg" = "orig_arg" ] || { echo "Zsh: Caller var arg corrupted at $phase: $arg"; exit 1; }
    [ "$real_bin" = "orig_real_bin" ] || { echo "Zsh: Caller var real_bin corrupted at $phase: $real_bin"; exit 1; }
    [ "$ahr_root" = "orig_ahr_root" ] || { echo "Zsh: Caller var ahr_root corrupted at $phase: $ahr_root"; exit 1; }
    [ "$marker" = "orig_marker" ] || { echo "Zsh: Caller var marker corrupted at $phase: $marker"; exit 1; }
    [ "$exit_code" = "orig_exit_code" ] || { echo "Zsh: Caller var exit_code corrupted at $phase: $exit_code"; exit 1; }
    [ "$uuid" = "orig_uuid" ] || { echo "Zsh: Caller var uuid corrupted at $phase: $uuid"; exit 1; }
    [ "$resume_cmd" = "orig_resume_cmd" ] || { echo "Zsh: Caller var resume_cmd corrupted at $phase: $resume_cmd"; exit 1; }
    [ "$extra_flags" = "orig_extra_flags" ] || { echo "Zsh: Caller var extra_flags corrupted at $phase: $extra_flags"; exit 1; }
    [ "$_ahr_cmd" = "orig_ahr_cmd" ] || { echo "Zsh: Caller var _ahr_cmd corrupted at $phase: $_ahr_cmd"; exit 1; }
}

. "$TEST_AHR_HOME/shell/agent-resume-history.sh"
verify_caller_vars "after source"

res=0; omp param || res=$?
[ $res -eq 42 ] || exit 1

res=0; pi param || res=$?
[ $res -eq 43 ] || exit 1

res=0; claude param || res=$?
[ $res -eq 44 ] || exit 1

res=0; code param || res=$?
[ $res -eq 45 ] || exit 1

res=0; traex param || res=$?
[ $res -eq 46 ] || exit 1

res=0; agy param || res=$?
[ $res -eq 47 ] || exit 1

# Bypass tests
res=0; omp --resume 123 || res=$?
[ $res -eq 42 ] || exit 1

res=0; agy --resume 123 || res=$?
[ $res -eq 47 ] || exit 1

res=0; agy --conversation=123 || res=$?
[ $res -eq 47 ] || exit 1

res=0; agy conversations list || res=$?
[ $res -eq 47 ] || exit 1

res=0; omp --print "test" || res=$?
[ $res -eq 42 ] || exit 1

res=0; pi -p "test" || res=$?
[ $res -eq 43 ] || exit 1

res=0; pi --print "test" || res=$?
[ $res -eq 43 ] || exit 1

# Regression test: pi --fork bypass calls underlying fake exactly once, returns original status, and appends no resume entry
zsh_hist_before=$(fc -l | wc -l)
pi_fork_calls_before=$(grep -c "^MOCK_PI_ARGS: --fork$" "$TMPDIR_MOCK/pi.log" 2>/dev/null || true)
res=0; pi --fork || res=$?
[ $res -eq 43 ] || { echo "Zsh: pi --fork exit code $res != 43"; exit 1; }
pi_fork_calls_after=$(grep -c "^MOCK_PI_ARGS: --fork$" "$TMPDIR_MOCK/pi.log" 2>/dev/null || true)
[ $((pi_fork_calls_after - pi_fork_calls_before)) -eq 1 ] || { echo "Zsh: pi --fork fake called $((pi_fork_calls_after - pi_fork_calls_before)) != 1 times"; exit 1; }
zsh_hist_after=$(fc -l | wc -l)
[ "$zsh_hist_before" -eq "$zsh_hist_after" ] || { echo "Zsh: pi --fork appended to history"; exit 1; }
_ahr_should_bypass pi --fork || exit 1

verify_caller_vars "after runs"
fc -ln 1 > "$TMP_TEST_DIR/zsh_hist.txt"
EOF
chmod +x "$TMP_TEST_DIR/test_zsh.zsh"
zsh "$TMP_TEST_DIR/test_zsh.zsh"

python3 - <<PYEOF
with open("$TMP_TEST_DIR/zsh_hist.txt") as f:
    content = f.read()

expected = [
    "omp --resume $TEST_UUID",
    "pi --session $TEST_UUID",
    "claude --resume $TEST_UUID",
    "code resume $TEST_UUID",
    "traex resume $TEST_UUID",
    "agy --resume $TEST_UUID"
]

for cmd in expected:
    assert cmd in content, f"Expected '{cmd}' in zsh history, got: {content}"
    assert content.count(cmd) == 1, f"Expected exactly 1 '{cmd}' in zsh history, got: {content.count(cmd)}"
assert content.count("pi --session $TEST_UUID") == 1
assert "--fork" not in content

print("  [OK] Zsh integration passed for all 6 tools + status preservation")
PYEOF

# -------------------------------------------------------------
# 5. Test Fish Wrapper
# -------------------------------------------------------------
echo "==> 5. Testing Fish integration"
cat > "$TMP_TEST_DIR/test_fish.fish" << 'EOF'
set -x XDG_DATA_HOME "$TEST_HOME/.local/share"

set -g cmd "orig_cmd"
set -g agent "orig_agent"
set -g arg "orig_arg"

# Existing named functions must be composed, not silently skipped.
function omp
    test -n "$AHR_RUN_FILE"; or return 97
    test -f "$AHR_RUN_FILE"; or return 98
    echo "omp:$argv" >> "$TMP_TEST_DIR/fish_functions.txt"
    command omp $argv
end
function pi
    echo "pi:$argv" >> "$TMP_TEST_DIR/fish_functions.txt"
    command pi $argv
end
function claude
    echo "claude:$argv" >> "$TMP_TEST_DIR/fish_functions.txt"
    command claude $argv
end

source "$TEST_AHR_HOME/shell/agent-resume-history.fish"

test "$cmd" = "orig_cmd"; or exit 1

# Re-sourcing must not clone AHR's wrapper or introduce recursion.
source "$TEST_AHR_HOME/shell/agent-resume-history.fish"

functions -q _ahr_original_omp; or exit 1
functions -q _ahr_original_pi; or exit 1
functions -q _ahr_original_claude; or exit 1
test "$agent" = "orig_agent"; or exit 1
test "$arg" = "orig_arg"; or exit 1

omp param
test $status -eq 42; or exit 1

pi param
test $status -eq 43; or exit 1

claude param
test $status -eq 44; or exit 1

code param
test $status -eq 45; or exit 1

traex param
test $status -eq 46; or exit 1

agy param
test $status -eq 47; or exit 1

# Bypass test
omp --version
test $status -eq 42; or exit 1

agy --resume "$TEST_UUID"
test $status -eq 47; or exit 1

agy --conversation="$TEST_UUID"
test $status -eq 47; or exit 1

agy -c
test $status -eq 47; or exit 1

agy -p "prompt"
test $status -eq 47; or exit 1

agy conversations list
test $status -eq 47; or exit 1

pi -s "$TEST_UUID"
test $status -eq 43; or exit 1

code resume "$TEST_UUID"
test $status -eq 45; or exit 1

# Bypass tests for -p/--print
omp -p "prompt"
test $status -eq 42; or exit 1

omp --print "prompt"
test $status -eq 42; or exit 1

pi -p "prompt"
test $status -eq 43; or exit 1

pi --print "prompt"
test $status -eq 43; or exit 1

_ahr_should_bypass omp --print "prompt"
test $status -eq 0; or exit 1

_ahr_should_bypass pi --print "prompt"
test $status -eq 0; or exit 1

not _ahr_should_bypass omp --prompt "prompt"
test $status -eq 0; or exit 1

not _ahr_should_bypass pi --prompt "prompt"
test $status -eq 0; or exit 1

_ahr_should_bypass agy --resume="$TEST_UUID"
test $status -eq 0; or exit 1

_ahr_should_bypass agy --conversation "$TEST_UUID"
test $status -eq 0; or exit 1

_ahr_should_bypass agy --prompt "prompt"
test $status -eq 0; or exit 1

_ahr_should_bypass agy conversations list
test $status -eq 0; or exit 1

not _ahr_should_bypass agy -i "prompt"
test $status -eq 0; or exit 1

not _ahr_should_bypass agy --prompt-interactive "prompt"
test $status -eq 0; or exit 1

test "$cmd" = "orig_cmd"; or exit 1
test "$agent" = "orig_agent"; or exit 1
test "$arg" = "orig_arg"; or exit 1

# Verify fish history search contains the appended commands
history search --prefix 'omp --resume' | head -n 1 > "$TMP_TEST_DIR/fish_omp.txt"
history search --prefix 'pi --session' | head -n 1 > "$TMP_TEST_DIR/fish_pi.txt"
history search --prefix 'claude --resume' | head -n 1 > "$TMP_TEST_DIR/fish_claude.txt"
history search --prefix 'code resume' | head -n 1 > "$TMP_TEST_DIR/fish_code.txt"
history search --prefix 'traex resume' | head -n 1 > "$TMP_TEST_DIR/fish_traex.txt"
history search --prefix 'agy --resume' | head -n 1 > "$TMP_TEST_DIR/fish_agy.txt"
EOF
chmod +x "$TMP_TEST_DIR/test_fish.fish"
fish --no-config "$TMP_TEST_DIR/test_fish.fish"

python3 - <<PYEOF
import os

checks = [
    ("fish_omp.txt", "omp --resume $TEST_UUID"),
    ("fish_pi.txt", "pi --session $TEST_UUID"),
    ("fish_claude.txt", "claude --resume $TEST_UUID"),
    ("fish_code.txt", "code resume $TEST_UUID"),
    ("fish_traex.txt", "traex resume $TEST_UUID"),
    ("fish_agy.txt", "agy --resume $TEST_UUID")
]

for filename, expected in checks:
    path = os.path.join("$TMP_TEST_DIR", filename)
    with open(path) as f:
        val = f.read().strip()
    assert val == expected, f"Fish history mismatch in {filename}: expected '{expected}', got '{val}'"

with open("$TMP_TEST_DIR/fish_functions.txt") as f:
    calls = f.read().splitlines()
for expected in ("omp:-e $TEST_AHR_HOME/adapters/pi-session.ts param", "pi:-e $TEST_AHR_HOME/adapters/pi-session.ts param", "claude:--settings $TEST_AHR_HOME/adapters/claude-settings.json param"):
    assert calls.count(expected) == 1, f"Expected composed function once: {expected}; got {calls}"
print("  [OK] Fish integration passed for all 6 tools + status preservation")
PYEOF

