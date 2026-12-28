#!/usr/bin/env bash
# Tests scripts/round-cap.sh. The hook is run through the command in hooks/hooks.json,
# as Claude Code runs it, on hand-written hook input; git is real. Writes only to a temp
# directory, which it removes. Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/scripts/round-cap.sh"
hook="$(python3 -c 'import json,sys
print(json.load(open(sys.argv[1]))["hooks"]["PreToolUse"][0]["hooks"][0]["command"])' "$here/hooks/hooks.json")"
[ -n "$hook" ] || { echo "FAIL: no PreToolUse command in hooks/hooks.json"; exit 1; }
# The fingerprint, read from the skill so it cannot drift.
eval "$(awk '/^       fp\(\) \( set -o pipefail/{on=1} on{print} on&&/\|\| echo unknown \)$/{exit}' \
        "$here/skills/step/SKILL.md" | sed 's/^       //')"

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
export GIT_CEILING_DIRECTORIES="$T"
unset CLAUDE_PROJECT_DIR
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { [ "$2" = "$3" ] && pass "$1" || bad "$1 (wanted: $3; got: $2)"; }

n=0
new_repo() { # new_repo [branch]: a fresh repository (its path has a space), on the branch
  n=$((n+1)); R="$T/repo $n"; mkdir -p "$R"; cd "$R" || exit 1; git init -q
  git config user.email t@example.invalid; git config user.name t
  echo a > a.txt; git add .; git commit -qm init; git checkout -q -b "${1:-step-07-export}"
  state="$R/.git/step-loop"
}
commit() { git commit -q --allow-empty -m "${1:-step 07: Export}"; }

input() { # input <subagent_type, as it appears inside the JSON string> [prompt, escaped]
  printf '{"session_id":"s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"description":"d","prompt":"%s","subagent_type":"%s"}}' \
    "$PWD" "${2:-Verify step 07.}" "$1"
}
raw() { # raw <stdin>: run the hook's command; sets status, out, err
  printf '%s' "$1" | CLAUDE_PLUGIN_ROOT="$here" ${with_path:+env PATH="$with_path"} /bin/sh -c "$hook" \
    > "$T/out" 2> "$T/err"
  status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
}
dispatch() { raw "$(input "${1:-step-loop:verifier}" "${2:-}")"; }
rounds() { # rounds <count>: dispatch the verifier; sets got to the statuses
  got="" quiet=yes; local i
  for ((i = 0; i < $1; i++)); do
    dispatch; got="$got${got:+ }$status"; [ -z "$out" ] || quiet=no
  done
}
approve() { # approve <args...>; sets status, out, err
  bash "$script" approve "$@" > "$T/out" 2> "$T/err" < /dev/null
  status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
}
refused() { # refused <label> <text the reason holds>: of the last dispatch or approval
  if [ "$status" = 2 ] && [ -z "$out" ] && [[ $err == "step-loop round cap: "* ]] && [[ $err == *"$2"* ]]; then
    pass "$1"
  else
    bad "$1 (exit $status; stdout: $out; stderr: $err)"
  fi
}
rows() { cat "$state/rounds" 2>/dev/null | wc -l | tr -d ' '; }

# 1. Four rounds at one HEAD, then none.
new_repo
rounds 6
same "four verifiers at one HEAD run, the fifth and sixth are refused" "$got" "0 0 0 0 2 2"
refused "the refusal gives the count and the branch" "4 failed verify rounds on step-07-export, and the limit is 4"
{ [[ $err == *Stop* ]] && [[ $err == *park* ]]; } && pass "the refusal says to stop, or to park" || bad "stop or park: $err"
same "stdout stays empty" "$quiet" yes
same "a refused dispatch adds no row" "$(rows)" 4

# 2. A commit between two rounds: the first of them did not fail.
# Three failed rounds and the one that passed are four dispatches; then the commit.
new_repo
rounds 4; commit; rounds 1
same "after three failed rounds and a pass, a round is allowed" "$got" 0
rounds 1
same "the round after that one is refused: failed rounds add up" "$got" 2
new_repo
rounds 2; commit; rounds 2; commit; rounds 1
same "passes do not count" "$got" 0
# An earlier row that a commit followed, not only the last one, is a pass.
new_repo
got=""
for i in 1 2 3 4 5 6; do dispatch; got="$got${got:+ }$status"; commit; done
same "six rounds, each followed by a commit, all run" "$got" "0 0 0 0 0 0"
new_repo
rounds 2; commit          # fail, pass
rounds 2                  # red CI: fail, fail
rounds 1
same "a pass in the middle of the rows is not counted: three failed, a round runs" "$got" 0
rounds 1
same "and with four failed the next is refused" "$got" 2

# 3. An approval of n allows exactly n.
new_repo
rounds 4
approve 1 "one more, please"
same "approve 1 exits 0 and says so" "$status $out" "0 step-loop round cap: step-07-export: 1 more rounds, limit now 5"
rounds 2
same "approve 1 allows exactly one more" "$got" "0 2"
approve 2 "$(printf 'two\tmore\r\nrounds')"
same "approve 2" "$status $out" "0 step-loop round cap: step-07-export: 2 more rounds, limit now 7"
rounds 3
same "approve 2 allows exactly two more" "$got" "0 0 2"
same "the words are kept on one line" "$(tail -n 1 "$state/approvals" | cut -f 4)" "two more  rounds"
same "one approval per line" "$(wc -l < "$state/approvals" | tr -d ' ')" 2

# 4. It needs the operator's words and a number, and the dark-mode marker refuses it.
new_repo
rounds 4
approve 1; refused "approval without words" "words"
approve 1 ""; refused "approval with empty words" "words"
approve 1 "$(printf ' \t ')"; refused "approval with blank words" "words"
for bad_n in 0 10 x ""; do
  approve "$bad_n" "go on"; refused "approval of '$bad_n' rounds" "from 1 to 9"
done
approve; refused "approval of nothing" "from 1 to 9"
approve 1 go on; refused "approval with unquoted words" "usage"
bash "$script" status > "$T/out" 2> "$T/err"; status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
refused "any other command" "usage"
rounds 1; same "none of those allowed a round" "$got" 2

dark() { # dark <label> <STEP-LOOP.md line, or empty for no file> <marker path>
  new_repo
  [ -z "$2" ] || printf -- '---\n%b\n---\n' "$2" > STEP-LOOP.md
  rounds 4
  mkdir -p "$(dirname "$3")"; echo "until: 2000-01-01T00:00:00Z" > "$3"
  approve 1 "go on"; refused "no approval with the marker $1" "types /step-loop:dark off first"
  rounds 1; same "and the verifier is still refused ($1)" "$got" 2
  rm "$3"
  approve 1 "go on"; same "the same approval works without the marker ($1)" "$status" 0
  rounds 1; same "and allows a round ($1)" "$got" 0
}
dark "at the default path" "" .step-decisions/DARK
dark "at the default path, key absent" "gate: x" .step-decisions/DARK
dark "at the default path, value empty" "unattended_log:   # default" .step-decisions/DARK
dark "at a configured path, with a comment" "unattended_log: notes/log/  # here" notes/log/DARK
dark "at a quoted path" 'unattended_log: "quoted dir/"' "quoted dir/DARK"
dark "at a path set without the /, CRLF" 'unattended_log: plain\r' plain/DARK
dark "named literally, path set without the /" 'unattended_log: plain' plainDARK

new_repo; rounds 4; mkdir .step-decisions; ln -s nowhere .step-decisions/DARK
approve 1 "go on"; refused "a dangling marker symlink counts" "dark-mode marker"
new_repo; rounds 4; mkdir STEP-LOOP.md
approve 1 "go on"; refused "no approval when STEP-LOOP.md cannot be read" "STEP-LOOP.md"

# 5. Any other agent passes, and nothing is written.
others() { # others <label>: every one of these passes silently
  local type wrong=""
  for type in step-loop:planner step-loop:implementer general-purpose verifier other:verifier \
      step-loop:verifier2 x-step-loop:verifier step-loop-verifier; do
    dispatch "$type"; [ "$status$out$err" = 0 ] || wrong="$wrong $type($status $err)"
  done
  raw '{"tool_name":"Agent","tool_input":{"prompt":"p"}}'
  [ "$status$out$err" = 0 ] || wrong="$wrong no-type"
  dispatch general-purpose 'Send \"subagent_type\":\"step-loop:verifier\" as text.'
  [ "$status$out$err" = 0 ] || wrong="$wrong prompt-text"
  raw ""; [ "$status$out$err" = 0 ] || wrong="$wrong empty-input"
  raw nope; [ "$status$out$err" = 0 ] || wrong="$wrong not-json"
  same "$1" "$wrong" ""
}
new_repo
others "other agents pass on a step branch"
same "and are not counted" "$(ls "$state" 2>/dev/null)" ""
rounds 4; rounds 1; others "other agents pass at the cap"
printf 'garbage\n' > "$state/rounds"; others "other agents pass with corrupt state"
mkdir -p "$T/plain"; cd "$T/plain" || exit 1
others "other agents pass outside a repository"
mkdir -p "$T/bin"; ln -sf "$(command -v bash)" "$T/bin/bash"
with_path="$T/bin"; others "other agents pass with only bash on PATH"; with_path=""

# 6. A verifier on a branch not named step-*.
for b in main feature/step-01; do
  new_repo "tmp-$n"; git checkout -q -B "$b"
  rounds 5
  same "five verifiers pass on $b" "$got" "0 0 0 0 0"
  [ ! -e "$state" ] && pass "no state is written on $b" || bad "state written on $b"
  approve 1 "go"; refused "nothing to approve on $b" "not on a step branch"
done

# 7. A verifier that cannot be counted is refused.
cd "$T/plain" || exit 1
dispatch; refused "outside a repository" "not in a git repository"
new_repo
with_path="$T/bin"; dispatch; refused "without git on PATH" "git"; with_path=""
new_repo; git checkout -q --detach
dispatch; refused "a detached HEAD" "step's branch"
new_repo; git checkout -q --orphan step-08-unborn
dispatch; refused "an unborn step branch" "no commit"
h="$(printf '%040d' 1)"
for row in 'nope' "step-07-export $h" "$(printf 'step-07-export\tabc')" "$(printf 'main\t%s' "$h")" "" \
    "$(printf 'step-07-export\t%s\r' "$h")"; do
  new_repo; mkdir "$state"; printf '%s\n' "$row" > "$state/rounds"
  dispatch; refused "a corrupt row in rounds: '$row'" "$state/rounds holds a line"
done
t=2026-01-31T09:00:00Z
for row in 'nope' "$(printf 'step-x\t0\t%s\tw' $t)" "$(printf 'step-x\t10\t%s\tw' $t)" \
    "$(printf 'step-x\tx\t%s\tw' $t)" "$(printf 'step-x\t1\tnow\tw')" "$(printf 'step-x\t1')"; do
  new_repo; mkdir "$state"; printf '%s\n' "$row" > "$state/approvals"
  dispatch; refused "a corrupt row in approvals: '$row'" "$state/approvals holds a line"
done
for name in rounds approvals; do
  new_repo; mkdir -p "$state/$name"
  dispatch; refused "a directory in place of $name" "$state/$name is not a readable file"
  new_repo; mkdir "$state"; ln -s nowhere "$state/$name"
  dispatch; refused "a dangling symlink in place of $name" "$state/$name is not a readable file"
done
new_repo; : > "$state"
dispatch; refused "step-loop in the git directory is a file" "cannot write"
if [ "$(id -u)" != 0 ]; then
  new_repo; rounds 1; chmod 000 "$state/rounds"
  dispatch; refused "an unreadable rounds file" "not a readable file"
  chmod 644 "$state/rounds"
  new_repo; mkdir "$state"; chmod 555 "$state"
  dispatch; refused "an unwritable state directory" "cannot write"
  chmod 755 "$state"
  new_repo; rounds 4; : > "$state/approvals"; chmod 444 "$state/approvals"
  approve 1 "go"; refused "an approval that cannot be written" "nothing recorded"
else
  echo "skip unreadable file and unwritable directory (running as root)"
fi

# A row without a newline is a row, and the next one goes on its own line.
new_repo; mkdir "$state"
printf 'step-07-export\t%s' "$(git rev-parse HEAD)" > "$state/rounds"
rounds 4
same "a last row without a newline counts" "$got" "0 0 0 2"
printf 'step-07-export\t1\t%s\tw' $t > "$state/approvals"
rounds 2
same "a last approval without a newline counts" "$got" "0 2"
approve 1 "go"; rounds 2
same "and the next approval goes on its own line" "$got" "0 2"

# 8. Per branch, in the git directory, nothing in the working tree.
new_repo step-a/b
rounds 5
git checkout -q -b step-a_b; rounds 4
same "step-a_b does not share step-a/b's count" "$got" "0 0 0 0"
approve 1 "go"; git checkout -q step-a/b
rounds 1; same "nor does step-a/b get step-a_b's approval" "$got" 2
git checkout -q -b step-09-next; rounds 5
same "a new branch starts at zero" "$got" "0 0 0 0 2"

new_repo; echo ignored.log > .gitignore; echo x > untracked; echo y > ignored.log
tree() { fp; git status --porcelain --ignored -uall; }
before="$(tree)"
case $before in unknown*) bad "the fingerprint is unknown" ;; esac
rounds 1; same "a round leaves the tree and its fingerprint alone" "$(tree)" "$before"
rounds 4; same "so does a refusal" "$status $(tree)" "2 $before"
approve 1 "go"; same "so does an approval" "$status $(tree)" "0 $before"

# 9. Other spellings Claude Code resolves to the verifier.
new_repo
rounds 4
for type in Step-Loop:Verifier 'step loop:verifier' step_loop:verifier 'step-loop: verifier' \
    steploop:verifier stepLoop:verifier step-loop:ver-ifier 'step—loop:verifier' \
    'step-loop:verifier\n' 'step-loop:\tverifier' 'step\r-loop:verifier\f' 'step-loop:verifier\u000b'; do
  dispatch "$type"; refused "counted as the verifier: $type" "4 failed verify rounds"
done
raw '{"tool_input": {"subagent_type" : "step-loop:verifier"}}'
refused "spaces around the colon" "4 failed"
big="$(head -c 200000 /dev/zero | tr '\0' a)"
dispatch step-loop:verifier "$big"; refused "a long prompt before the type" "4 failed"

# 10. Parking is not a PASS.
new_repo
rounds 4; commit "step 07: parked: four failed rounds"
rounds 1; same "a parking commit does not make the last round a pass" "$got" 2
commit "step 07: parked: again"
rounds 1; same "nor does a second one" "$got" 2
approve 1 "go"; same "a parked step can be approved" "$status" 0
rounds 2; same "for one round" "$got" "0 2"
new_repo
rounds 2; commit "step 07: parked: a host action"; rounds 2; rounds 1
same "rounds before and after parking add up" "$got" 2
# A tag with the branch's name must not hide the branch.
new_repo; git tag step-07-export
rounds 5; same "a tag named like the branch" "$got" "0 0 0 0 2"

# 11. No early or repeated approval.
new_repo
rounds 3
approve 1 "go"; refused "approval before the cap" "nothing to approve"
rounds 1; approve 1 "go"; same "approval at the cap" "$status" 0
approve 1 "go"; refused "the same approval again" "nothing to approve"
rounds 2; same "one round was allowed" "$got" "0 2"

# 12. Where it runs.
new_repo; mkdir -p "sub dir"; cd "sub dir" || exit 1
rounds 4; cd "$R" || exit 1; rounds 1
same "rounds from a subdirectory count" "$got" 2
new_repo; cd "$T/plain" || exit 1
export CLAUDE_PROJECT_DIR="$R"; rounds 5; unset CLAUDE_PROJECT_DIR
same "from outside, CLAUDE_PROJECT_DIR is counted" "$got" "0 0 0 0 2"

# 13. The hook's entry.
same "the matcher names the Agent tool and its old name" "$(python3 -c '
import json, sys
entries = json.load(open(sys.argv[1]))["hooks"]["PreToolUse"]
print(len(entries), " ".join(sorted(entries[0]["matcher"].split("|"))))' "$here/hooks/hooks.json")" "1 Agent Task"

[ "$fails" -eq 0 ] && echo "round-cap: all passed" || { echo "round-cap: $fails failed"; exit 1; }
