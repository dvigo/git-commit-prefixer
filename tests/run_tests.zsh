#!/usr/bin/env zsh
# Automated test suite for git-commit-prefixer (zero external dependencies)

emulate -L zsh
setopt PIPE_FAIL

REPO_ROOT="${0:A:h:h}"
PLUGIN_FILE="${REPO_ROOT}/git-commit-prefixer.plugin.zsh"
CONFIG_FILE="${REPO_ROOT}/icons.conf"
COMPLETION_FILE="${REPO_ROOT}/_git-commit-prefixer"
BIN_FILE="${REPO_ROOT}/bin/git-commit-prefix"

typeset -i TESTS_RUN=0
typeset -i TESTS_PASSED=0
typeset -i TESTS_FAILED=0

TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/gcp-tests.XXXXXX")
trap 'rm -rf "$TMP_ROOT"' EXIT

pass() {
  (( TESTS_RUN++ ))
  (( TESTS_PASSED++ ))
  print -r -- "  PASS: $1"
}

fail() {
  (( TESTS_RUN++ ))
  (( TESTS_FAILED++ ))
  print -u2 -r -- "  FAIL: $1"
  [[ -n "${2:-}" ]] && print -u2 -r -- "        $2"
}

assert_eq() {
  local name="$1"
  local expected="$2"
  local actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    pass "$name"
  else
    fail "$name" "expected: '${expected}' | actual: '${actual}'"
  fi
}

assert_contains() {
  local name="$1"
  local needle="$2"
  local haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    pass "$name"
  else
    fail "$name" "expected output to contain '${needle}', got: '${haystack}'"
  fi
}

assert_exit() {
  local name="$1"
  local expected="$2"
  local actual="$3"
  if (( actual == expected )); then
    pass "$name"
  else
    fail "$name" "expected exit code ${expected}, got ${actual}"
  fi
}

run_isolated() {
  local xdg_dir="$1"
  local work_dir="$2"
  local code="$3"
  (
    cd "$work_dir" || exit 99
    env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$xdg_dir" LANG="${LANG:-en_US.UTF-8}" \
      zsh -f -c "source ${(q)PLUGIN_FILE}; ${code}"
  )
}

mkdir -p "$TMP_ROOT/home" "$TMP_ROOT/empty_dir" "$TMP_ROOT/xdg_default"

print "=== 1. Syntax checks & version ==="
for f in "$PLUGIN_FILE" "$CONFIG_FILE" "$COMPLETION_FILE" "${REPO_ROOT}/_git-prefix" "${REPO_ROOT}/_git-commit-prefix" "${REPO_ROOT}/bin/git-prefix" "$BIN_FILE" "${REPO_ROOT}"/lib/*.zsh; do
  if zsh -n "$f"; then
    pass "zsh -n ${f:t}"
  else
    fail "zsh -n ${f:t}" "syntax check failed"
  fi
done

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --version')
assert_contains "--version prints version" "git-commit-prefixer 2.1.0" "$out"

print "=== 2. Default formatting, styles, themes, and custom templates ==="
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "add dark mode"')
assert_eq "default brackets + classic icon" "✨ [feat]: add dark mode" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run fix add unquoted words')
assert_eq "unquoted multi-word message" "🐛 [fix]: add unquoted words" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style labels feat "add dark mode"')
assert_eq "labels style + classic icon" "✨ Feature: add dark mode" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style conventional feat "add dark mode"')
assert_eq "conventional style + classic icon" "✨ feat: add dark mode" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --theme minimal refactor "simplify parser"')
assert_eq "minimal icon theme" "↻ [refactor]: simplify parser" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --theme none feat "no leading space"')
assert_eq "theme=none has no leading space" "[feat]: no leading space" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --no-icons --style conventional docs "update guide"')
assert_eq "--no-icons with conventional style" "docs: update guide" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run revert "undo bad release"')
assert_eq "built-in revert type" "⏪ [revert]: undo bad release" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --format "{prefix} {icon} {message}" feat "prefix first"')
assert_eq "custom format template with icon" "[feat]: ✨ prefix first" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --no-icons --format "{prefix} {icon} {message}" feat "no double space"')
assert_eq "custom format template collapses empty icon space" "[feat]: no double space" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --preset conventional feat "pure conventional"')
assert_eq "--preset conventional" "feat: pure conventional" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --preset gitmoji feat "emoji conventional"')
assert_eq "--preset gitmoji" "✨ feat: emoji conventional" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --preset minimal fix "minimal symbol"')
assert_eq "--preset minimal" "✖ fix: minimal symbol" "$out"

print "=== 3. Scope, breaking changes, footers, and max-length warning ==="
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style conventional --no-icons "feat(auth)" "add OAuth2"')
assert_eq "inline scope conventional" "feat(auth): add OAuth2" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style conventional --no-icons "feat(auth)!" "drop legacy tokens"')
assert_eq "inline scope + breaking conventional" "feat(auth)!: drop legacy tokens" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style brackets --no-icons "fix!" "change exit codes"')
assert_eq "inline breaking brackets" "[fix]!: change exit codes" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style labels --no-icons -s api -b feat "v2 endpoints"')
assert_eq "flag scope + breaking labels" "Feature(api)!: v2 endpoints" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run --style conventional --no-icons feat -s cli "add list flag"')
assert_eq "scope flag placed after type" "feat(cli): add list flag" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" \
  'git-commit-prefixer --dry-run --style conventional --no-icons feat "upgrade runtime" --breaking-desc "drop Node 16" --closes 42 --footer "Co-authored-by: Jane <jane@example.com>"')
assert_contains "--breaking-desc implies ! in subject" "feat!: upgrade runtime" "$out"
assert_contains "--breaking-desc adds BREAKING CHANGE footer" "BREAKING CHANGE: drop Node 16" "$out"
assert_contains "--closes numeric adds # prefix" "Closes #42" "$out"
assert_contains "--footer adds custom trailer" "Co-authored-by: Jane <jane@example.com>" "$out"

warn=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" \
  'git-commit-prefixer --dry-run feat "this is a very long commit subject line that definitely exceeds the seventy two character guideline"' 2>&1 >/dev/null)
assert_contains "subject > 72 chars emits non-blocking warning" "recommended max: 72" "$warn"

print "=== 4. Validation and error handling ==="
err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer' 2>&1)
rc=$?
assert_exit "no args non-TTY returns 1" 1 "$rc"
assert_contains "usage mentions git-commit-prefixer" "Usage: git-commit-prefixer" "$err"

err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer unknown_type "msg"' 2>&1)
rc=$?
assert_exit "unknown type returns 1" 1 "$rc"
assert_contains "unknown type error message" "unknown commit type 'unknown_type'" "$err"

err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer feat' 2>&1)
rc=$?
assert_exit "missing message without -e returns 1" 1 "$rc"
assert_contains "missing message hint" "commit message is required" "$err"

err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --style bogus feat "msg"' 2>&1)
assert_exit "invalid style returns 1" 1 "$?"

err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --theme bogus feat "msg"' 2>&1)
assert_exit "invalid theme returns 1" 1 "$?"

err=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --unknown-flag feat "msg"' 2>&1)
assert_exit "unknown flag returns 1" 1 "$?"

print "=== 5. --edit, --body, --list, --help, and git flag forwarding ==="
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run -e feat')
assert_contains "-e without message prefills prefix and passes -e" "Command: git commit -e -m" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run -a --no-verify --body "Closes #12" feat "ship feature" -- --signoff')
assert_contains "dry-run includes body" "Closes #12" "$out"
assert_contains "dry-run forwards -a, --no-verify, and post--- flags" "git commit -a --no-verify --signoff -m" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --style conventional --no-icons --list')
assert_contains "--list previews selected style" "feat:" "$out"
assert_contains "--list includes revert" "revert:" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --help')
assert_contains "--help shows usage" "git-commit-prefixer [options]" "$out"

print "=== 6. Persistent config subcommand (XDG) ==="
XDG_CFG_TEST="$TMP_ROOT/xdg_config_test"
run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" \
  'git-commit-prefixer config style conventional >/dev/null && git-commit-prefixer config theme minimal >/dev/null && git-commit-prefixer config icons false >/dev/null && git-commit-prefixer config format "{prefix} {icon} {message}" >/dev/null && git-commit-prefixer config ticket-pattern "[A-Z]+-[0-9]+" >/dev/null && git-commit-prefixer config ticket-position scope >/dev/null && git-commit-prefixer config max-length 80 >/dev/null'
assert_exit "config subcommand exits 0 for all keys" 0 "$?"

out=$(run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "persisted config"')
assert_eq "persisted config loaded in new shell" "feat: persisted config" "$out"

out=$(run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config show')
assert_contains "config show displays ticket-pattern" "[A-Z]+-[0-9]+" "$out"
assert_contains "config show displays max-length" "80" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$XDG_CFG_TEST" GIT_COMMIT_PREFIXER_USE_ICONS=true \
  zsh -f -c "source ${(q)PLUGIN_FILE}; git-commit-prefixer --dry-run feat 'env wins'")
assert_eq "env var set before load overrides config.zsh" "feat: ✦ env wins" "$out"

run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config reset >/dev/null'
out=$(run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "after reset"')
assert_eq "config reset restores defaults" "✨ [feat]: after reset" "$out"

run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config preset gitmoji >/dev/null'
out=$(run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "from saved preset"')
assert_eq "config preset persists across shells" "✨ feat: from saved preset" "$out"
run_isolated "$XDG_CFG_TEST" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config reset >/dev/null'

print "=== 7. Custom commit types ==="
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" \
  'git-commit-prefixer-add-type wip "🚧" "…" "[wip]:" "WIP:" "wip:" "Work in progress" && git-commit-prefixer --dry-run wip "draft changes"')
assert_eq "custom type added via helper" "🚧 [wip]: draft changes" "$out"

print "=== 8. Safe per-project .git-commit-prefixer, branch tickets, & real git commits ==="
TEST_REPO="$TMP_ROOT/test_repo"
mkdir -p "$TEST_REPO"
git -C "$TEST_REPO" init -q
git -C "$TEST_REPO" config user.name "Test User"
git -C "$TEST_REPO" config user.email "test@example.com"
git -C "$TEST_REPO" checkout -q -b "feature/PROJ-123-oauth-login"

# Include a malicious-looking line to ensure it is NEVER executed
cat > "$TEST_REPO/.git-commit-prefixer" <<'EOF'
# Project config
PREFIX_STYLE="conventional"
ICON_STYLE=none
USE_ICONS=false
TICKET_PATTERN="[A-Z]+-[0-9]+"
TICKET_POSITION=footer
SCOPES="auth,api,ui"
TYPE:wip=🚧|…|[wip]:|WIP:|wip:|Work in progress
$(touch /tmp/gcp_should_never_exist)
EOF

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --dry-run wip "checkpoint"')
assert_contains "project config overrides style/icons and defines custom type" "wip: checkpoint" "$out"
assert_contains "branch ticket auto-detected into footer" "Refs: PROJ-123" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --dry-run --no-ticket wip "checkpoint"')
assert_eq "--no-ticket suppresses branch ticket" "wip: checkpoint" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --dry-run --ticket LINEAR-99 wip "checkpoint"')
assert_contains "--ticket overrides branch ticket" "Refs: LINEAR-99" "$out"

# Test ticket_position=scope and ticket_position=subject via env/project override
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'GIT_COMMIT_PREFIXER_TICKET_POSITION=scope; sed -i.bak "s/TICKET_POSITION=footer/TICKET_POSITION=scope/" .git-commit-prefixer && git-commit-prefixer --dry-run feat "add oauth" && mv .git-commit-prefixer.bak .git-commit-prefixer')
assert_eq "ticket_position=scope places branch ticket into scope" "feat(PROJ-123): add oauth" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'sed -i.bak "s/TICKET_POSITION=footer/TICKET_POSITION=subject/" .git-commit-prefixer && git-commit-prefixer --dry-run feat "add oauth" && mv .git-commit-prefixer.bak .git-commit-prefixer')
assert_eq "ticket_position=subject appends ticket to subject" "feat: add oauth (PROJ-123)" "$out"

if [[ -e /tmp/gcp_should_never_exist ]]; then
  fail "project config safety" "command substitution was executed!"
  rm -f /tmp/gcp_should_never_exist
else
  pass "project config safely ignores shell code"
fi

# Real end-to-end commit using git-commit-prefixer
print "hello" > "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --icons --theme classic "feat(core)" "initial commit" --body "Detailed body text" --closes 7 >/dev/null'
assert_exit "real git commit succeeds" 0 "$?"

commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
commit_body=$(git -C "$TEST_REPO" log -1 --pretty=%b)
assert_eq "git log subject matches" "✨ feat(core): initial commit" "$commit_subject"
assert_contains "git log body matches" "Detailed body text" "$commit_body"
assert_contains "git log includes Closes #7 footer" "Closes #7" "$commit_body"
assert_contains "git log includes auto-detected branch ticket footer" "Refs: PROJ-123" "$commit_body"

# Real end-to-end commit via `git prefix` (default short Git subcommand) and `git commit-prefix`
print "world" >> "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
(
  cd "$TEST_REPO" || exit 1
  env -i PATH="${REPO_ROOT}/bin:${PATH}" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" LANG="${LANG:-en_US.UTF-8}" \
    git prefix fix "via git prefix subcommand" >/dev/null
)
assert_exit "git prefix subcommand succeeds" 0 "$?"
commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
assert_eq "git prefix commit subject matches" "fix: via git prefix subcommand" "$commit_subject"

print "world2" >> "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
(
  cd "$TEST_REPO" || exit 1
  env -i PATH="${REPO_ROOT}/bin:${PATH}" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" LANG="${LANG:-en_US.UTF-8}" \
    git commit-prefix fix "via git subcommand" >/dev/null
)
assert_exit "git commit-prefix subcommand succeeds" 0 "$?"
commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
assert_eq "git commit-prefix commit subject matches" "fix: via git subcommand" "$commit_subject"

print '=== 9. Commit linter (lint) ==='
run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint "✨ [feat]: add login"'
assert_exit "lint accepts valid default brackets + icon" 0 "$?"

run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint --style conventional --no-icons "feat(api)!: break v1"'
assert_exit "lint accepts valid conventional with scope and !" 0 "$?"

run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint --format "{prefix} {icon} {message}" "[feat]: ✨ custom order"'
assert_exit "lint accepts valid custom format template" 0 "$?"

run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint "Merge pull request #10 from dvigo/main"'
assert_exit "lint allows Merge commits" 0 "$?"

run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint "just a random message" 2>/dev/null'
assert_exit "lint rejects invalid message" 1 "$?"

run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint --style conventional --no-icons "feat:   " 2>/dev/null'
assert_exit "lint rejects whitespace-only message after prefix" 1 "$?"

# Lint respects project .git-commit-prefixer (including custom type `wip` and conventional no-icons)
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer lint "wip: project custom type"'
assert_exit "lint respects project custom type and style" 0 "$?"

# Lint from --file skipping comment lines
MSG_FILE="$TMP_ROOT/commit_msg.txt"
cat > "$MSG_FILE" <<'EOF'
# comment line
feat(auth): valid from file
# another comment
EOF
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" "git-commit-prefixer lint --file ${(q)MSG_FILE}"
assert_exit "lint --file skips comments and validates subject" 0 "$?"

# Lint with optional {ticket} placeholder in template (passes both with and without ticket)
run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'git-commit-prefixer lint --preset conventional --format "{icon} {prefix} {message} {ticket}" "feat: no ticket needed"'
assert_exit "lint allows missing ticket when template has {ticket}" 0 "$?"

# Lint --last N and --range
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer lint --last 1')
assert_exit "lint --last 1 passes on valid commit" 0 "$?"
assert_contains "lint --last 1 prints summary" "Lint passed: 1/1" "$out"

# Add a temporarily invalid commit in a scratch repo to test --range failure
LINT_REPO="$TMP_ROOT/lint_range_repo"
mkdir -p "$LINT_REPO"
git -C "$LINT_REPO" init -q
git -C "$LINT_REPO" config user.name "Test"
git -C "$LINT_REPO" config user.email "test@example.com"
print "PREFIX_STYLE=conventional\nUSE_ICONS=false\nICON_STYLE=none" > "$LINT_REPO/.git-commit-prefixer"
print "1" > "$LINT_REPO/a.txt" && git -C "$LINT_REPO" add a.txt && git -C "$LINT_REPO" commit -q -m "feat: base commit"
BASE_SHA=$(git -C "$LINT_REPO" rev-parse HEAD)
print "2" >> "$LINT_REPO/a.txt" && git -C "$LINT_REPO" add a.txt && git -C "$LINT_REPO" commit -q -m "fix(api): valid fix"
run_isolated "$TMP_ROOT/xdg_default" "$LINT_REPO" "git-commit-prefixer lint --range ${BASE_SHA}..HEAD >/dev/null"
assert_exit "lint --range passes when all commits in range are valid" 0 "$?"
print "3" >> "$LINT_REPO/a.txt" && git -C "$LINT_REPO" add a.txt && git -C "$LINT_REPO" commit -q -m "bad commit without prefix"
run_isolated "$TMP_ROOT/xdg_default" "$LINT_REPO" "git-commit-prefixer lint --range ${BASE_SHA}..HEAD >/dev/null 2>&1"
assert_exit "lint --range fails when any commit in range is invalid" 1 "$?"

print '=== 10. Git hooks (hook install|status|uninstall) ==='
out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook status')
assert_contains "hook status shows not installed initially" "commit-msg: not installed" "$out"

run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook install >/dev/null'
assert_exit "hook install succeeds" 0 "$?"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook status')
assert_contains "hook status shows managed commit-msg" "commit-msg: installed (managed by git-commit-prefixer)" "$out"
assert_contains "hook status shows managed prepare-commit-msg" "prepare-commit-msg: installed (managed by git-commit-prefixer)" "$out"

# Real `git commit` with bad message should be rejected by commit-msg hook
print "hook test" >> "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
git -C "$TEST_REPO" commit -m "invalid commit message" >/dev/null 2>&1
assert_exit "installed commit-msg hook rejects invalid git commit" 1 "$?"

# Real `git commit` with valid message matching .git-commit-prefixer should pass
git -C "$TEST_REPO" commit -m "feat(hooks): validated by hook" >/dev/null 2>&1
assert_exit "installed commit-msg hook accepts valid git commit" 0 "$?"

# Uninstall removes managed hooks cleanly
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook uninstall >/dev/null'
assert_exit "hook uninstall succeeds" 0 "$?"
if [[ ! -e "$TEST_REPO/.git/hooks/commit-msg" && ! -e "$TEST_REPO/.git/hooks/prepare-commit-msg" ]]; then
  pass "hook uninstall removed both managed hooks"
else
  fail "hook uninstall" "hook files still exist"
fi

# Unmanaged custom hook must not be overwritten without --force or deleted on uninstall
print "#!/bin/sh\nexit 0" > "$TEST_REPO/.git/hooks/commit-msg"
chmod +x "$TEST_REPO/.git/hooks/commit-msg"
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook install --type commit-msg 2>/dev/null'
assert_exit "hook install refuses to overwrite unmanaged hook without --force" 1 "$?"
run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer hook uninstall --type commit-msg 2>/dev/null'
if [[ -f "$TEST_REPO/.git/hooks/commit-msg" ]]; then
  pass "hook uninstall preserves unmanaged custom hook"
else
  fail "hook uninstall safety" "deleted unmanaged hook!"
fi
rm -f "$TEST_REPO/.git/hooks/commit-msg"

# Test ticket-aware --prepare-commit-msg helper directly
PREP_FILE="$TMP_ROOT/prepare_msg.txt"
print "# Please enter the commit message" > "$PREP_FILE"
printf '1\nauth\nn\n' | run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" "git-commit-prefixer --prepare-commit-msg ${(q)PREP_FILE} 2>/dev/null"
prep_content=$(cat "$PREP_FILE")
assert_contains "prepare-commit-msg prepends chosen prefix" "feat(auth): " "$prep_content"
assert_contains "prepare-commit-msg injects branch ticket footer" "Refs: PROJ-123" "$prep_content"

print "=== 11. Interactive mode (piped menu + staged check + breaking/body/closes + confirmation) ==="
# Nothing staged -> 'a' (stage all), type 1 (feat), scope 'ui', breaking 'n', message, empty body, empty closes, confirm 'y'
print "interactive line" >> "$TEST_REPO/file.txt"
printf 'a\n1\nui\nn\ninteractive commit\n\n\ny\n' | run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --interactive >/dev/null 2>&1'
assert_exit "interactive mode stages all, prompts, confirms, and commits" 0 "$?"
commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
assert_eq "interactive commit subject matches" "feat(ui): interactive commit" "$commit_subject"

# Full breaking interactive commit with breaking description, body, and Closes #99
print "breaking interactive line" >> "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
printf '1\napi\ny\ndrop v1 endpoints\nupgrade api\nMigration details here\n99\ny\n' | run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --interactive >/dev/null 2>&1'
assert_exit "interactive breaking commit with body and closes succeeds" 0 "$?"
commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
commit_body=$(git -C "$TEST_REPO" log -1 --pretty=%b)
assert_eq "interactive breaking subject matches" "feat(api)!: upgrade api" "$commit_subject"
assert_contains "interactive breaking body includes paragraph" "Migration details here" "$commit_body"
assert_contains "interactive breaking body includes BREAKING CHANGE" "BREAKING CHANGE: drop v1 endpoints" "$commit_body"
assert_contains "interactive breaking body includes Closes #99" "Closes #99" "$commit_body"

# Interactive abort on confirmation ('n')
print "abort line" >> "$TEST_REPO/file.txt"
git -C "$TEST_REPO" add file.txt
printf '2\n\nn\nshould abort\n\n\nn\n' | run_isolated "$TMP_ROOT/xdg_default" "$TEST_REPO" 'git-commit-prefixer --interactive >/dev/null 2>&1'
assert_exit "interactive mode aborts when user answers n" 1 "$?"
commit_subject=$(git -C "$TEST_REPO" log -1 --pretty=%s)
assert_eq "aborted interactive commit did not commit" "feat(api)!: upgrade api" "$commit_subject"

print "=== 12. Namespace hygiene, strict Zsh options, completion, & ZLE widget ==="
leaked=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" \
  'print "${+USE_ICONS}:${+PREFIX_STYLE}:${+ICON_STYLE}:${+feat_brackets}:${+functions[get_icon_prefix]}"')
assert_eq "no generic globals leaked" "0:0:0:0:0" "$leaked"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" LANG="${LANG:-en_US.UTF-8}" \
  zsh -f -c "setopt NO_UNSET SH_WORD_SPLIT KSH_ARRAYS; source ${(q)PLUGIN_FILE}; git-commit-prefixer --dry-run feat 'strict options'")
assert_eq "works under NO_UNSET + SH_WORD_SPLIT + KSH_ARRAYS" "✨ [feat]: strict options" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'eval "gcmp --dry-run feat \"via default gcmp alias\""')
assert_eq "default gcmp alias works out of the box" "✨ [feat]: via default gcmp alias" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" \
  zsh -f -c "alias gcmp='echo existing'; source ${(q)PLUGIN_FILE}; eval gcmp")
assert_eq "default gcmp alias does not clobber existing user alias" "existing" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS=true \
  zsh -f -c "source ${(q)PLUGIN_FILE}; print \${+aliases[gcmp]}")
assert_eq "GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS disables gcmp" "0" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" GIT_COMMIT_PREFIXER_ALIAS="gcpx" \
  zsh -f -c "source ${(q)PLUGIN_FILE}; alias gcpx")
assert_contains "optional custom alias registered when requested" "git-commit-prefixer" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'print ${+aliases[gfeat]}')
assert_eq "per-type aliases disabled by default" "0" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" LANG="${LANG:-en_US.UTF-8}" GIT_COMMIT_PREFIXER_TYPE_ALIASES=true \
  zsh -f -c "source ${(q)PLUGIN_FILE}; eval \"gfeat --dry-run -s auth 'login flow'\"")
assert_eq "opt-in gfeat alias works with flags and scope" "✨ [feat](auth): login flow" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" LANG="${LANG:-en_US.UTF-8}" GIT_COMMIT_PREFIXER_TYPE_ALIASES=true \
  zsh -f -c "source ${(q)PLUGIN_FILE}; git-commit-prefixer-add-type wip '🚧' '…' '[wip]:' 'WIP:' 'wip:' 'WIP'; eval \"gwip --dry-run 'draft'\"")
assert_eq "opt-in type aliases auto-register custom types (gwip)" "🚧 [wip]: draft" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" GIT_COMMIT_PREFIXER_TYPE_ALIASES=true \
  zsh -f -c "gfeat() { print custom_fn; }; source ${(q)PLUGIN_FILE}; gfeat")
assert_eq "opt-in type aliases never clobber existing user function" "custom_fn" "$out"

out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/xdg_default" \
  zsh -f -c "autoload -Uz compinit; compinit -u -d ${(q)TMP_ROOT}/zcompdump; source ${(q)PLUGIN_FILE}; print \${_comps[git-commit-prefixer]:-}:\${_comps[gcmp]:-}:\${_comps[git-prefix]:-}:\${_comps[git-commit-prefix]:-}")
assert_eq "Zsh completions registered via compdef (plugin + gcmp + git prefix + git commit-prefix)" "_git-commit-prefixer:_git-commit-prefixer:_git-prefix:_git-commit-prefix" "$out"

out=$(run_isolated "$TMP_ROOT/xdg_default" "$TMP_ROOT/empty_dir" 'print ${+functions[git-commit-prefixer-widget]}')
assert_eq "ZLE widget function is defined" "1" "$out"

print "=== 13. Team & workflow commands (init, changelog, doctor) ==="
INIT_REPO="$TMP_ROOT/init_repo"
mkdir -p "$INIT_REPO"
git -C "$INIT_REPO" init -q
git -C "$INIT_REPO" config user.name "Test"
git -C "$INIT_REPO" config user.email "test@example.com"

# Preset 2 (conventional), scopes 'api,ui', ticket pattern '[A-Z]+-[0-9]+', position 'footer', install hooks 'y'
printf '2\napi,ui\n[A-Z]+-[0-9]+\nfooter\ny\n' | run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer init >/dev/null 2>&1'
assert_exit "init wizard succeeds" 0 "$?"
init_cfg=$(cat "$INIT_REPO/.git-commit-prefixer")
assert_contains "init writes PREFIX_STYLE=conventional" "PREFIX_STYLE=conventional" "$init_cfg"
assert_contains "init writes SCOPES" 'SCOPES="api,ui"' "$init_cfg"
assert_contains "init writes TICKET_PATTERN" 'TICKET_PATTERN="[A-Z]+-[0-9]+"' "$init_cfg"
if [[ -x "$INIT_REPO/.git/hooks/commit-msg" && -x "$INIT_REPO/.git/hooks/prepare-commit-msg" ]]; then
  pass "init installed Git hooks when confirmed"
else
  fail "init hook installation" "expected hooks to be installed"
fi

# init refuses overwrite without --force
printf '1\n\n\nn\n' | run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer init >/dev/null 2>&1'
assert_exit "init refuses to overwrite existing .git-commit-prefixer without --force" 1 "$?"

# Changelog generation
print "c1" > "$INIT_REPO/a.txt" && git -C "$INIT_REPO" add a.txt
run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer "feat(api)" "add users endpoint" >/dev/null'
print "c2" >> "$INIT_REPO/a.txt" && git -C "$INIT_REPO" add a.txt
run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer "fix(ui)!" "drop IE11 shim" --breaking-desc "IE11 is no longer supported" >/dev/null'
out=$(run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer changelog --title "v1.0.0"')
assert_contains "changelog includes custom title" "## v1.0.0" "$out"
assert_contains "changelog includes Breaking Changes section" "Breaking Changes" "$out"
assert_contains "changelog includes BREAKING CHANGE description" "IE11 is no longer supported" "$out"
assert_contains "changelog groups Features with bold scope" "**api**: add users endpoint" "$out"
assert_contains "changelog groups Bug Fixes" "Bug Fixes" "$out"

# Global config wizard (`config wizard`)
XDG_WIZARD="$TMP_ROOT/xdg_wizard"
# Preset 3 (gitmoji), max_length 64, ticket pattern '[A-Z]+-[0-9]+', position 'scope', alias 'gcpx', type_aliases 'y', no keybind
printf '3\n64\n[A-Z]+-[0-9]+\nscope\ngcpx\ny\n\n' | run_isolated "$XDG_WIZARD" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config wizard >/dev/null 2>&1'
assert_exit "config wizard (preset) succeeds" 0 "$?"
out=$(run_isolated "$XDG_WIZARD" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "from wizard"')
assert_eq "config wizard preset persists to new shell" "✨ feat: from wizard" "$out"
out=$(run_isolated "$XDG_WIZARD" "$TMP_ROOT/empty_dir" 'alias gcpx')
assert_contains "config wizard alias persists and registers in new shell" "git-commit-prefixer" "$out"
out=$(run_isolated "$XDG_WIZARD" "$TMP_ROOT/empty_dir" 'eval "gfeat --dry-run \"from wizard type alias\""')
assert_eq "config wizard type-aliases persists and enables gfeat" "✨ feat: from wizard type alias" "$out"

# Global config wizard custom branch (preset 6, labels, icons=y, minimal, default format, max 72, no ticket, default alias, type_aliases=n, no keybind)
XDG_WIZARD_CUSTOM="$TMP_ROOT/xdg_wizard_custom"
printf '6\nlabels\ny\nminimal\n\n72\n\n\nn\n\n' | run_isolated "$XDG_WIZARD_CUSTOM" "$TMP_ROOT/empty_dir" 'git-commit-prefixer config wizard >/dev/null 2>&1'
assert_exit "config wizard (custom) succeeds" 0 "$?"
out=$(run_isolated "$XDG_WIZARD_CUSTOM" "$TMP_ROOT/empty_dir" 'git-commit-prefixer --dry-run feat "custom wizard"')
assert_eq "config wizard custom default format renders cleanly" "✦ Feature: custom wizard" "$out"

# Doctor diagnostics
out=$(run_isolated "$TMP_ROOT/xdg_default" "$INIT_REPO" 'git-commit-prefixer doctor')
assert_exit "doctor exits 0 on healthy repo" 0 "$?"
assert_contains "doctor confirms valid project config" "Project config valid" "$out"
assert_contains "doctor confirms managed hooks" "installed (managed)" "$out"

# Doctor catches syntax error in user config.zsh
XDG_BROKEN="$TMP_ROOT/xdg_broken"
mkdir -p "$XDG_BROKEN/git-commit-prefixer"
print 'if [[ broken' > "$XDG_BROKEN/git-commit-prefixer/config.zsh"
out=$(env -i PATH="$PATH" HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$XDG_BROKEN" \
  zsh -f -c "source ${(q)PLUGIN_FILE} 2>/dev/null; git-commit-prefixer doctor")
rc=$?
assert_exit "doctor exits 1 when user config.zsh has syntax error" 1 "$rc"
assert_contains "doctor reports syntax error" "User config has Zsh syntax errors" "$out"

print ""
print "Summary: ${TESTS_PASSED}/${TESTS_RUN} passed, ${TESTS_FAILED} failed."
(( TESTS_FAILED == 0 ))
