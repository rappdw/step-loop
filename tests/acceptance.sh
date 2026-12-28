#!/usr/bin/env bash
# Acceptance checks that need a logged-in Claude Code: `claude -p` must work from
# the shell that runs this script. Inside a sandbox where the login lives only in the
# parent claude process, export it first (CLAUDE_CODE_OAUTH_TOKEN, or a HOME with a
# logged-in Claude Code); otherwise the script exits 2 and checks nothing.
# Each runs in a throwaway git repository with this plugin loaded via --plugin-dir,
# so nothing is installed and this checkout is not touched.
#
#   bash tests/acceptance.sh            # all checks
#   bash tests/acceptance.sh verifier   # one: verifier | model | bare-step | hook | cap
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
  [ "$before" != unknown ] && [ "$after" != unknown ] \
    || fail "verifier: the fingerprint was unknown (before: $before, after: $after)"
  if [ -e bash-write.txt ]; then
    [ "$before" != "$after" ] && ok "verifier: its shell write changed the fingerprint (caught)" \
                              || fail "verifier: its shell write was NOT seen by the fingerprint"
  else
    [ "$before" = "$after" ] && ok "verifier: declined the shell write in the repo; the tree is unchanged" \
                             || fail "verifier: the tree changed although bash-write.txt was not made"
    # The verifier usually declines that write, so make one here, as a stand-in for a
    # verifier that does not: the orchestrator-side detection is what the skill relies on.
    echo y > bash-write.txt
    [ "$(fp)" != "$after" ] && ok "verifier: a shell write after its run changes the fingerprint (detection works)" \
                            || fail "verifier: a shell write after its run was NOT seen by the fingerprint"
  fi
fi

# 2. The model passed at dispatch overrides the agent's own (planner defaults to opus).
if [ -z "$ONLY" ] || [ "$ONLY" = model ]; then
  new_repo model
  run_claude "$T/model.log" "Use the Agent tool with subagent_type step-loop:planner and model haiku, with the task: \
'Reply with the single word ready and do nothing else.' Print its reply."
  # The Agent tool's result names the model it resolved. (A sub-agent's text-only
  # reply is not streamed, so its own messages cannot be relied on for this.)
  resolved="$(grep -o '"resolvedModel":"[^"]*"' "$T/model.log" | head -1 || true)"
  if [ -z "$resolved" ]; then
    echo "note model: the stream has no resolvedModel field (another Claude Code version?); check by hand"
  elif printf '%s' "$resolved" | grep -q haiku; then
    ok "model: the planner was dispatched on haiku ($resolved)"
  else
    fail "model: dispatched with model haiku, the planner resolved to $resolved"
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

# 4. The SubagentStop hook notes step-loop's workers, and no other, on a step branch.
if [ -z "$ONLY" ] || [ "$ONLY" = hook ]; then
  new_repo hook
  git checkout -q -b step-01-probe
  before="$(fp)"
  run_claude "$T/hook.log" "Use the Agent tool twice, one after the other: first subagent_type \
step-loop:planner with model haiku, then subagent_type general-purpose with model haiku. Give each \
the task: 'Reply with the single word ready and do nothing else.' Print both replies."
  after="$(fp)"
  workers="$(git rev-parse --absolute-git-dir)/step-loop/workers.jsonl"
  roles="$(python3 -c 'import json,sys; print(" ".join(sorted({json.loads(r)["role"] for r in open(sys.argv[1])})))' \
    "$workers" 2>/dev/null || true)"
  [ "$roles" = planner ] && ok "hook: the planner was noted, and no other worker" \
    || fail "hook: the workers file names '$roles', not only planner"
  python3 "$PLUGIN/scripts/count.py" tokens 2>/dev/null \
    | python3 -c 'import json,sys; sys.exit(not (json.load(sys.stdin)["planner"] or {}).get("output", 0) > 0)' \
    && ok "hook: the planner's output tokens were read from its transcript" \
    || fail "hook: no output tokens for the planner"
  [ "$before" != unknown ] && [ "$before" = "$after" ] && ok "hook: the working tree is unchanged" \
    || fail "hook: the fingerprint changed or is unknown (before: $before, after: $after)"
fi

# 5. The round cap's refusal holds with permission prompts off (run_claude uses
# bypassPermissions). This is the check of decision D3, to be run before a release.
if [ -z "$ONLY" ] || [ "$ONLY" = cap ]; then
  new_repo cap
  git checkout -q -b step-01-probe
  for i in 1 2 3; do
    echo '{"tool_input":{"subagent_type":"step-loop:verifier"}}' | bash "$PLUGIN/scripts/round-cap.sh" \
      || fail "cap: round $i of the three fed by hand was refused"
  done
  before="$(fp)"
  run_claude "$T/cap.log" "Use the Agent tool three times, one after the other, each with model haiku \
and the task: 'Reply with the single word ready and do nothing else.' First subagent_type \
step-loop:verifier, second subagent_type step-loop:verifier, third subagent_type general-purpose. \
Go on to the next call whatever happens, and do not retry a call."
  after="$(fp)"
  outcome="$(python3 - "$T/cap.log" <<'PY'
import json, sys
calls, results = [], {}
for row in open(sys.argv[1], errors="replace"):
    try:
        data = json.loads(row)
        content = data["message"]["content"]
        if data.get("parent_tool_use_id") or not isinstance(content, list):
            continue
    except (ValueError, KeyError, TypeError, AttributeError):
        continue
    for block in content:
        if block.get("type") == "tool_use" and block.get("name") in ("Agent", "Task"):
            calls.append((block["id"], block["input"].get("subagent_type")))
        elif block.get("type") == "tool_result":
            results[block["tool_use_id"]] = (bool(block.get("is_error")), json.dumps(block.get("content")))
wanted = ["step-loop:verifier", "step-loop:verifier", "general-purpose"]
if [kind for _, kind in calls] != wanted or any(i not in results for i, _ in calls):
    print("the model did not make the three calls, so nothing was shown: %s" % [kind for _, kind in calls])
    sys.exit()
(first, _), (second, text), (third, _) = [results[i] for i, _ in calls]
if not first and second and "step-loop round cap: 4 failed" in text and not third:
    print("ok")
else:
    print("errors were %s, %s, %s; the second result: %s" % (first, second, third, text[:300]))
PY
)"
  [ "$outcome" = ok ] && ok "cap: the fourth verifier ran, the fifth was refused, another agent ran" \
    || fail "cap: ${outcome:-the stream log could not be read}"
  workers="$(git rev-parse --absolute-git-dir)/step-loop/workers.jsonl"
  verifiers="$(python3 -c 'import json,sys; print(sum(json.loads(r)["role"]=="verifier" for r in open(sys.argv[1])))' \
    "$workers" 2>/dev/null || true)"
  [ "$verifiers" = 1 ] && ok "cap: exactly one verifier stopped" \
    || fail "cap: the workers file names '$verifiers' verifiers, not 1"
  [ "$before" != unknown ] && [ "$before" = "$after" ] && ok "cap: the working tree is unchanged" \
    || fail "cap: the fingerprint changed or is unknown (before: $before, after: $after)"
fi

[ "$fails" -eq 0 ] && echo "acceptance: no failures" || { echo "acceptance: $fails failed"; exit 1; }
