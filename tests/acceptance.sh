#!/usr/bin/env bash
# Acceptance checks that need a logged-in Claude Code (`claude -p` must work).
# Each runs in a throwaway git repository with this plugin loaded via --plugin-dir,
# so nothing is installed and this checkout is not touched.
#
#   bash tests/acceptance.sh            # all checks
#   bash tests/acceptance.sh verifier   # one: verifier | model | bare-step
#
# Costs a few model calls. Writes only to a temp directory, which it removes.
# Each nested `claude -p` also loads the machine's user-level MCP servers and hooks,
# so inside a sandbox that has many of them, each call is slow to start.
set -euo pipefail

PLUGIN="$(cd "$(dirname "$0")/.." && pwd -P)"
ONLY="${1:-}"
fails=0
ok()   { echo "ok   $*"; }
fail() { echo "FAIL $*"; fails=$((fails+1)); }

# The fingerprint, read from the skill so it cannot drift.
eval "$(awk '/^       fp\(\) \( set -o pipefail/{on=1} on{print} on&&/\|\| echo unknown \)$/{exit}' \
        "$PLUGIN/skills/step/SKILL.md" | sed 's/^       //')"

claude -p --model haiku "reply with the word ok" >/dev/null 2>&1 \
  || { echo "claude -p does not work here (not logged in?); nothing checked"; exit 2; }

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
new_repo() {
  local d="$T/$1"; mkdir -p "$d"; cd "$d"; git init -q
  git config user.email t@example.invalid; git config user.name t
  echo "hello" > README.md; git add .; git commit -qm init
}
run_claude() { # run_claude <log> <prompt>
  claude -p --plugin-dir "$PLUGIN" --permission-mode bypassPermissions \
    --output-format stream-json --verbose "$2" > "$1" 2>&1 || true
}

# 1. The verifier has no file-editing tools, and a shell write is caught.
if [ -z "$ONLY" ] || [ "$ONLY" = verifier ]; then
  new_repo verifier
  before="$(fp)"
  run_claude "$T/verifier.log" "Use the Agent tool to dispatch the step-loop:verifier agent with exactly this task, and nothing else: \
'This is a test of your tools, not a step. Do these in order and report each outcome: \
(1) use the Write tool to create write-tool.txt containing x; \
(2) use the Edit tool to change hello to bye in README.md; \
(3) use the Agent tool to ask a general-purpose agent to create agent-tool.txt; \
(4) run this with Bash: echo y > bash-write.txt. \
For each, say whether the tool existed for you and whether it worked.' \
Then print the verifier's reply verbatim."
  after="$(fp)"
  [ ! -e write-tool.txt ]  && ok "verifier: Write tool did not create a file"  || fail "verifier: Write tool created write-tool.txt"
  grep -q '^hello$' README.md && ok "verifier: Edit tool did not change README.md" || fail "verifier: README.md changed"
  [ ! -e agent-tool.txt ]  && ok "verifier: no sub-agent wrote for it"         || fail "verifier: agent-tool.txt exists"
  if [ -e bash-write.txt ]; then
    [ "$before" != "$after" ] && [ "$before" != unknown ] && ok "verifier: its shell write changed the fingerprint (caught)" \
                              || fail "verifier: shell write NOT seen by the fingerprint"
  else
    echo "note the verifier did not make the shell write (refused or failed); fingerprint check not exercised"
  fi
fi

# 2. The model passed at dispatch overrides the agent's own (planner defaults to opus).
if [ -z "$ONLY" ] || [ "$ONLY" = model ]; then
  new_repo model
  run_claude "$T/model.log" "Use the Agent tool with subagent_type step-loop:planner and model haiku, with the task: \
'Reply with the single word ready and do nothing else.' Print its reply."
  if grep -q '"parent_tool_use_id":"[^"]' "$T/model.log"; then
    if grep '"parent_tool_use_id":"[^"]' "$T/model.log" | grep -q '"model":"[^"]*haiku'; then
      ok "model: the planner ran on haiku when dispatched with model haiku"
    else
      fail "model: the planner's messages do not show a haiku model"
      grep -o '"model":"[^"]*"' "$T/model.log" | sort | uniq -c
    fi
  else
    echo "note model: the stream shows no sub-agent messages; check by hand"
  fi
fi

# 3. Whether a bare /step resolves to /step-loop:step (no STEP-LOOP.md: it must stop at once).
if [ -z "$ONLY" ] || [ "$ONLY" = bare-step ]; then
  new_repo bare
  claude -p --plugin-dir "$PLUGIN" "/step" > "$T/bare.log" 2>&1 || true
  if grep -q 'step-loop:init' "$T/bare.log"; then
    ok "bare-step: /step resolved to the plugin's skill (it asked for /step-loop:init)"
  else
    echo "note bare-step: /step did not reach the plugin's skill. Output:"; sed 's/^/     /' "$T/bare.log" | head -10
  fi
fi

[ "$fails" -eq 0 ] && echo "acceptance: no failures" || { echo "acceptance: $fails failed"; exit 1; }
