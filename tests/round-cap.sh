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

# 14. An approval by message. The progress file is real, and so is progress.py.
prog="$here/scripts/progress.py"
pg() { # pg <stdin> <args>: progress.py, which has to work; sets out
  local in="$1"; shift
  out="$(printf '%s' "$in" | python3 "$prog" "$@" 2> "$T/perr")" || bad "set-up: progress.py $* ($(cat "$T/perr"))"
}
cap_repo() { # a step branch with a record and an open stop, whose id is in SID
  new_repo; echo '.step-decisions/' >> .git/info/exclude
  pg "" start 07 full; pg "more rounds?" stop round_cap; SID="$out"
}
# record <file> <id> <python expression on the stop s>
record() { python3 -c 'import json,sys
s = [x for x in json.load(open(sys.argv[1]))["stops"] if x["id"] == sys.argv[2]][0]; print(eval(sys.argv[3]))' \
  ".step-decisions/$1.json" "$2" "$3"; }
open_stop() { same "$1: the stop stays open" "$(record progress "$SID" 's["answer"]')" None; }
ledger() { cat "$state/approvals" 2>/dev/null || echo none; cat .step-decisions/*.json 2>/dev/null; }
# nothing <label> <text the reason holds> <approve args>: refused, and nothing changes
nothing() {
  local label="$1" reason="$2" before; shift 2
  before="$(ledger)"
  approve "$@"
  refused "$label" "$reason"
  same "$label: nothing changes" "$(ledger)" "$before"
}

words=$'B, and one more\nplease'
cap_repo; rounds 4
approve 1 "$words" --stop "$SID" --message m1 --turn t1
same "an approval by message" "$status $out" "0 step-loop round cap: step-07-export: 1 more rounds, limit now 5"
same "the row has the stop and both ids" "$(tail -n 1 "$state/approvals" | cut -f 5)" "stop $SID, message m1, turn t1"
same "the number and the words" "$(tail -n 1 "$state/approvals" | cut -f 2,4)" "$(printf '1\tB, and one more please')"
same "one row" "$(wc -l < "$state/approvals" | tr -d ' ')" 1
same "the stop has the whole words and both ids" \
  "$(record progress "$SID" '[s["answer"][k] for k in ("words", "message", "turn")]')" \
  "['B, and one more\nplease', 'm1', 't1']"
rounds 2; same "exactly one more verifier runs" "$got" "0 2"

cap_repo; rounds 4
approve 2 "go" --stop "$SID" --message m1
same "without a turn" "$status $(tail -n 1 "$state/approvals" | cut -f 5) $(record progress "$SID" 's["answer"]["turn"]')" \
  "0 stop $SID, message m1 None"
rounds 3; same "two rounds for 2" "$got" "0 0 2"

mkdir "$T/copy"; cp "$here/scripts/round-cap.sh" "$here/scripts/progress.py" "$here/scripts/count.py" "$T/copy/"
cap_repo; rounds 4; mkdir "sub dir"; cd "sub dir" || exit 1
bash ../../copy/round-cap.sh approve 1 go --stop "$SID" --message m1 > "$T/out" 2> "$T/err"; status=$?
cd "$R" || exit 1
same "from a subdirectory, by a relative path" "$status $(cat "$T/err")" "0 "
rounds 1; same "and it allows a round" "$got" 0

# Refused: no usable ids.
cap_repo; rounds 4
nothing "--stop alone" "message's id" 1 go --stop "$SID"
nothing "--message without a value" "message's id" 1 go --stop "$SID" --message
nothing "--turn without --message" "message's id" 1 go --stop "$SID" --turn t1
nothing "an empty message id" "an id that is" 1 go --stop "$SID" --message ""
nothing "a blank message id" "an id that is" 1 go --stop "$SID" --message " "
nothing "a space in the message id" "an id that is" 1 go --stop "$SID" --message "a b"
nothing "a control character in it" "an id that is" 1 go --stop "$SID" --message $'a\001b'
nothing "an empty stop id" "an id that is" 1 go --stop "" --message m1
nothing "a space in the stop id" "an id that is" 1 go --stop "$SID x" --message m1
nothing "an empty turn id" "an id that is" 1 go --stop "$SID" --message m1 --turn ""
nothing "a newline in the turn id" "an id that is" 1 go --stop "$SID" --message m1 --turn $'t\n1'
nothing "another option after the message" "only --turn" 1 go --stop "$SID" --message m1 --from x
nothing "--message without --stop" "usage" 1 go --message m1
nothing "--turn without --stop" "usage" 1 go --turn t1
open_stop "after bad ids"
rounds 1; same "none of those allowed a round" "$got" 2

# Refused: not an open stop of a step with a counted round.
cap_repo; rounds 4
nothing "an unknown stop" "no stop" 1 go --stop 07-20000101T000000Z --message m1
pg "t" stop other --step 08; other="$out"
nothing "a stop of a step with no counted round" "no verify round was ever counted for step 08" \
  1 go --stop "$other" --message m1
git checkout -q -b step-08-next; rounds 1; git checkout -q step-07-export; git branch -q -D step-08-next
nothing "a stop whose branch is gone" "is gone" 1 go --stop "$other" --message m1
mkdir -p "$T/fake"; printf '#!/bin/sh\necho "no luck" >&2\nexit 1\n' > "$T/fake/python3"; chmod +x "$T/fake/python3"
path="$PATH"
PATH="$T/fake:$path"; nothing "python3 fails" "no luck" 1 go --stop "$SID" --message m1; PATH="$path"
mkdir -p "$T/nopython"
for tool in bash git date mkdir cat; do ln -sf "$(command -v $tool)" "$T/nopython/$tool"; done
PATH="$T/nopython"; approve 1 go --stop "$SID" --message m1; PATH="$path"
refused "without python3" "needs python3"
open_stop "without python3"
approve 1 go --stop "$SID" --message m1; same "the stop can still be answered" "$status" 0
rounds 2
nothing "the same stop again, at the cap once more" "answer already" 1 go --stop "$SID" --message m2
rounds 1; same "and it allows nothing" "$got" 2
cap_repo; rounds 4; rm -rf .step-decisions
nothing "without a progress file" "no stop" 1 go --stop "$SID" --message m1

# Refused while the marker exists, before the cap, with a bad number, or unwritable.
cap_repo; rounds 3
nothing "by message before the cap" "nothing to approve" 1 go --stop "$SID" --message m1
open_stop "before the cap"
rounds 1
nothing "by message, 0 rounds" "from 1 to 9" 0 go --stop "$SID" --message m1
nothing "by message, 10 rounds" "from 1 to 9" 10 go --stop "$SID" --message m1
nothing "by message, blank words" "words" 1 " " --stop "$SID" --message m1
echo x > .step-decisions/DARK
nothing "by message with the dark-mode marker" "dark-mode marker" 1 go --stop "$SID" --message m1 --turn t1
open_stop "with the marker"
rounds 1; same "and the verifier is refused (marker)" "$got" 2
rm .step-decisions/DARK
if [ "$(id -u)" != 0 ]; then
  : > "$state/approvals"; chmod 444 "$state/approvals"
  nothing "by message, approvals not writable" "cannot write" 1 go --stop "$SID" --message m1
  open_stop "with approvals not writable"
  chmod 644 "$state/approvals"
fi
rounds 1; same "after those refusals the verifier is still refused" "$got" 2
approve 1 go --stop "$SID" --message m1 --turn t1
same "the same command works once nothing is in the way" "$status" 0
rounds 1; same "and allows a round" "$got" 0

# The terminal's form is as before and leaves the progress file alone.
cap_repo; rounds 4; before="$(cat .step-decisions/progress.json)"
approve 1 "go"
same "at the terminal, with an open stop" "$status $(awk -F '\t' 'END { print NF }' "$state/approvals")" "0 4"
same "the progress file is as it was" "$(cat .step-decisions/progress.json)" "$before"

# 15. More rounds for a parked step, while another step is in progress.
park_repo() { # step 07 at the cap and parked; step 09 in progress with one round of its own
  new_repo tmp; echo '.step-decisions/' >> .git/info/exclude
  printf -- '---\nintegration_branch: build\n---\n' > STEP-LOOP.md; git add .; git commit -qm settings
  git branch build; git checkout -q -b step-07-export
  pg "" start 07 full; mkdir steps; echo "the plan" > steps/07-export.md; echo x >> a.txt
  rounds 4
  pg "more rounds?" stop round_cap; SID="$out"
  git add -A; git commit -qm "step 07: parked: four failed rounds"
  git checkout -q build; pg "" park
  echo b > b.txt; git add -A; git commit -qm "step 08: Other"
  git checkout -q -b step-09-next; pg "" start 09 full
  mkdir -p steps; echo "the plan" > steps/09-next.md; echo y >> a.txt
  pg "" at verify; pg "" round full; rounds 1
}
# The place, the reason and the record of the step in progress; the kept stops aside.
seen() { python3 "$prog" resume | sed -n '/^place: /p;/^why: /p;/^record: /,$p'; git status --porcelain -uall; }
answered() { record stops "$SID" '[s["answer"][k] for k in ("words", "message", "turn")]'; }
take_up() { # as the skill says, after build has moved on past the branch
  git add -A; git commit -qm "step 09: Next"; pg "" clear   # step 09 is done
  git checkout -q build; echo c > c.txt; git add -A; git commit -qm "step 10: Later"
  git checkout -q step-07-export
  git merge -q --no-ff -m "step 07: parked: build brought in" build
  pg "" start 07 full
}
for from in "step 09's branch" "build" "a detached HEAD"; do
  park_repo
  case $from in
    build | a*) git stash -q -u; git checkout -q build ;;
  esac
  case $from in a*) git checkout -q --detach ;; esac
  before="$(seen)"
  echo x > .step-decisions/DARK
  nothing "parked, from $from, with the marker" "dark-mode marker" 2 "two more" --stop "$SID" --message m1
  same "parked: the stop stays open ($from)" "$(record stops "$SID" 's["answer"]')" None
  rm .step-decisions/DARK
  approve 2 "two more" --stop "$SID" --message m1 --turn t1
  same "rounds for a parked step, from $from" "$status $out" \
    "0 step-loop round cap: step-07-export: 2 more rounds, limit now 6"
  same "the row names the parked branch ($from)" "$(tail -n 1 "$state/approvals" | cut -f 1)" step-07-export
  same "the kept stop has the words and ids ($from)" "$(answered)" "['two more', 'm1', 't1']"
  same "the other step, its place and the tree are unchanged ($from)" "$(seen)" "$before"
  case $from in build | a*) git checkout -q step-09-next; git stash pop -q ;; esac
  rounds 4; same "the other step's rounds are unchanged ($from)" "$got" "0 0 0 2"
  take_up
  rounds 3; same "taken up, exactly two verifiers run ($from)" "$got" "0 0 2"
done
park_repo; take_up
rounds 1; same "without an approval none runs" "$got" 2

# The branch of the newest row for the step gets the approval.
cap_repo; rounds 4; git checkout -q -b step-07-export-2; commit; rounds 4; git checkout -q step-07-export
approve 1 go --stop "$SID" --message m1
same "a second branch of the step: the newest row's gets it" "$status $(tail -n 1 "$state/approvals" | cut -f 1)" \
  "0 step-07-export-2"
rounds 1; same "and the older branch gets nothing" "$got" 2
git checkout -q step-07-export-2; rounds 2; same "the newer one gets its round" "$got" "0 2"

# A lettered sibling is another step, although its rows are newer.
cap_repo; rounds 4; git checkout -q -b step-07a-next; commit; rounds 4; git checkout -q step-07-export
approve 1 go --stop "$SID" --message m1
same "07's stop goes to 07's branch, not 07a's" "$status $(tail -n 1 "$state/approvals" | cut -f 1)" \
  "0 step-07-export"

# The first approval, where the state directory cannot be written.
if [ "$(id -u)" != 0 ]; then
  cap_repo; rounds 4; chmod 555 "$state"
  nothing "a first approval in an unwritable directory" "cannot write" 1 go --stop "$SID" --message m1
  open_stop "with an unwritable directory"
  chmod 755 "$state"
fi

# 16. The loop's commands for an approval, read from the instruction files: the words arrive
# whole and nothing in them runs.
words='B: run `touch ran1` and $(touch ran2), "double" and '\''single'\'', don'\''t stop) here
a second line; touch ran3 \ $HOME'
for file in SKILL.md MESSAGES.md; do
  cap_repo; rounds 4
  awk '/^ *read -r -d .. words <<.WORDS.$/{on=1; match($0, /^ */); cut=RLENGTH}
       on {print substr($0, cut+1)} on && /round-cap\.sh" approve/{exit}' "$here/skills/step/$file" > "$T/form"
  python3 -c 'import sys
text = open(sys.argv[1]).read()
for old, new in (("<n>", "1"), ("--stop <id>", "--stop " + sys.argv[2]), ("--message <id>", "--message m1"),
                 ("--turn <id>", "--turn t1"), ("<their words>", sys.argv[3])):
    text = text.replace(old, new)
open(sys.argv[1], "w").write(text)' "$T/form" "$SID" "$words"
  CLAUDE_PLUGIN_ROOT="$here" bash "$T/form" > "$T/out" 2> "$T/err"; status=$?
  same "$file: its command for an approval works" "$status $(cat "$T/err")" "0 "
  same "$file: nothing in the words ran" "$(ls ran* 2>/dev/null)" ""
  same "$file: the words arrive whole, on one line in the row" \
    "$(tail -n 1 "$state/approvals" | cut -f 4)" "${words//$'\n'/ }"
  if [ "$file" = MESSAGES.md ]; then
    same "$file: and whole in the stop" \
      "$(python3 -c 'import json,sys
s = json.load(open(".step-decisions/progress.json"))["stops"][0]
print(s["answer"]["words"] == sys.argv[1], s["answer"]["turn"])' "$words")" "True t1"
  fi
done


# 17. A failed outside review counts, although a commit followed the PASS.
review() { # review <args...>; sets status, out, err
  bash "$script" review "$@" > "$T/out" 2> "$T/err" < /dev/null
  status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
}
tip() { git rev-parse HEAD; }
counted() { # counted <number of failed rounds> <limit> [, counted before]: the line of the last review
  same "${4:-review}: exit 0 and the count" "$status $out$err" \
    "0 step-loop round cap: step-07-export: failed review of $(tip)${3:-}; $1 failed rounds, the limit is $2"
}
revrows() { cat "$state/reviews" 2>/dev/null | wc -l | tr -d ' '; }
# noted <label> <reason> <args...>: refused for that reason, and nothing is recorded
noted() {
  local label="$1" reason="$2" before; shift 2
  before="$(cat "$state/reviews" 2>/dev/null)"
  review "$@"
  refused "$label" "$reason"
  same "$label: nothing is recorded" "$(cat "$state/reviews" 2>/dev/null)" "$before"
}
reviewed() { # three failed rounds, a PASS and its commit: the review is the fourth failure
  new_repo; rounds 4; commit; [ "$got" = "0 0 0 0" ] || bad "set-up: four rounds ($got)"
}

reviewed; rounds 1; same "without a failed review the next verifier runs" "$got" 0
reviewed; review "$(tip)"; counted 4 4 "" "a review after three failed rounds and a commit"
same "one row: the branch and the commit" "$(cat "$state/reviews")" "$(printf 'step-07-export\t%s' "$(tip)")"
rounds 1; same "a review after three failed rounds and a commit: the next verifier is refused" "$got" 2
refused "and the refusal says four" "4 failed verify rounds on step-07-export, and the limit is 4"
before="$(cat "$state/reviews")"
review "$(tip)"; counted 4 4 ", counted before" "twice"
same "twice writes one row" "$(cat "$state/reviews")" "$before"
old="$(tip)"; commit; review "$old"
same "one that is there already is taken after a further commit too" "$status $out $(cat "$state/reviews")" \
  "0 step-loop round cap: step-07-export: failed review of $old, counted before; 4 failed rounds, the limit is 4 $before"

new_repo; rounds 3; commit; review "$(tip)"; counted 3 4 "" "two failed rounds, a PASS and a review"
printf 'step-07-export\t%s\n' "$(tip)" >> "$state/reviews"
rounds 1; same "a doubled row counts once" "$got" 0

new_repo; rounds 2; commit; review "$(tip)"; counted 2 4 "" "the first commit's review"
rounds 1; commit; review "$(tip)"; counted 3 4 "" "the second commit's review"
same "two commits, two rows" "$(revrows)" 2
rounds 2; same "two reviews count two" "$got" "0 2"

new_repo; rounds 4; commit
printf 'step-07a-export\t%s\nstep-08-next\t%s\n' "$(tip)" "$(tip)" > "$T/other"; cp "$T/other" "$state/reviews"
rounds 1; same "another branch's review does not count" "$got" 0

reviewed; review "$(tip)"
approve 2 "two more"; same "approve after a failed review" "$status $out" \
  "0 step-loop round cap: step-07-export: 2 more rounds, limit now 6"
rounds 3; same "typed: exactly two more run" "$got" "0 0 2"
cap_repo; rounds 4; commit
nothing "before the review there is nothing to approve" "nothing to approve" 1 go --stop "$SID" --message m1
review "$(tip)"; approve 1 go --stop "$SID" --message m1
same "by message after a failed review" "$status $out" \
  "0 step-loop round cap: step-07-export: 1 more rounds, limit now 5"
rounds 2; same "by message: exactly one more runs" "$got" "0 2"

reviewed; mkdir .step-decisions; echo 'until: 2999-01-01T00:00:00Z' > .step-decisions/DARK
review "$(tip)"; counted 4 4 "" "counted with the marker"
same "counted with the marker: the row is there" "$(revrows)" 1

reviewed; review "$(tip)"; commit; review "$(tip)"; counted 5 4 "" "a review that fails at the cap"
same "a review that fails at the cap is recorded" "$(revrows)" 2

new_repo; rounds 2; commit; old="$(tip)"; commit; new="$(tip)"
noted "another commit is refused" "is not the newest commit of step-07-export" "$old"
noted "a 64-digit id is an id, only not this commit" "is not the newest commit" "$(printf '%064d' 1)"
for id in "" HEAD "${new:0:12}" "${new}0" "$(printf '%041d' 1)" "$(printf %s "$new" | tr a-f A-F)x" "step-07-export"; do
  noted "not a full id: '$id'" "full id of the commit" "$id"
done
noted "review without a commit" "usage: round-cap.sh"
has_usage() { case $err in *"round-cap.sh review <commit>"*) pass "$1" ;; *) bad "$1: $err" ;; esac; }
has_usage "the usage text names review"
noted "review with two words" "usage" "$new" x
commit "step 07: parked: a host action"
noted "the parking commit itself" "is not the newest commit" "$(tip)"
review "$new"; same "the commit under a parking commit is accepted" "$status $(revrows)" "0 1"

new_repo; rounds 1; commit; git checkout -q --detach
noted "a detached HEAD" "HEAD is detached" "$(tip)"
git checkout -q -b main
noted "not on a step branch" "not on a step branch" "$(tip)"
same "no file for either" "$([ -e "$state/reviews" ] && echo there)" ""
if [ "$(id -u)" != 0 ]; then
  git checkout -q step-07-export; : > "$state/reviews"; chmod 444 "$state/reviews"
  noted "reviews cannot be written" "cannot write" "$(tip)"
  chmod 644 "$state/reviews"
fi

# A damaged reviews file refuses the hook, an approval and a review.
damaged() { # damaged <label> <reason>
  dispatch; refused "a damaged reviews file refuses the hook: $1" "$2"
  approve 1 go; refused "and an approval: $1" "$2"
  review "$(tip)"; refused "and a review: $1" "$2"
}
h="$(printf '%040d' 1)"
for row in 'nope' "step-07-export $h" "$(printf 'step-07-export\tabc')" "$(printf 'main\t%s' "$h")" "" \
    "$(printf 'step-07-export\t%s\r' "$h")"; do
  new_repo; mkdir "$state"; printf '%s\n' "$row" > "$state/reviews"
  damaged "row '$row'" "$state/reviews holds a line"
done
new_repo; mkdir -p "$state/reviews"; damaged "a directory" "$state/reviews is not a readable file"
new_repo; mkdir "$state"; ln -s nowhere "$state/reviews"
damaged "a dangling symlink" "$state/reviews is not a readable file"
if [ "$(id -u)" != 0 ]; then
  new_repo; mkdir "$state"; : > "$state/reviews"; chmod 000 "$state/reviews"
  damaged "unreadable" "$state/reviews is not a readable file"
  chmod 644 "$state/reviews"
fi
reviewed
printf 'step-07-export\t%s' "$(printf '%040d' 1)" > "$state/reviews"
rounds 1; same "a last row without a newline is a row" "$got" 2
review "$(tip)"
same "and the next review goes on its own line" "$status $(revrows) $(grep -c '^step-07-export' "$state/reviews")" "0 2 2"

new_repo; echo ignored.log > .gitignore; echo x > untracked; echo y > ignored.log; rounds 2; commit
tree() { fp; git status --porcelain --ignored -uall; git rev-parse HEAD; }
before="$(tree)"
review "$(tip)"; same "a review leaves the tree and fp alone" "$status $(tree)" "0 $before"

[ "$fails" -eq 0 ] && echo "round-cap: all passed" || { echo "round-cap: $fails failed"; exit 1; }
