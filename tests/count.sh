#!/usr/bin/env bash
# Tests scripts/count.py and the SubagentStop hook's command. The script is always run
# as a command (importing it would leave a __pycache__ in the checkout). Transcripts and
# hook inputs are hand-written; git is real. Writes only to a temp directory, which it
# removes. Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
count="$here/scripts/count.py"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { [ "$2" = "$3" ] && pass "$1" || bad "$1 (wanted: $3; got: $2)"; }

GOOD='{"v": 2, "step": "07", "title": "Export", "tier": "full", "escalated": null,
 "rounds": [{"kind": "full", "verdict": "PASS",
   "blocking": {"behaviour": 0, "test": 0, "doc": 0, "rule": 0}, "repeats": 0}],
 "stops": [], "human_items": 0, "dark_items": 0,
 "started": "2026-01-31T09:00:00Z", "finished": "2026-01-31T11:30:00Z",
 "tokens": {"planner": {"output": 1, "cache_read": 2}, "implementer": null, "verifier": null}}'

# line "<python edit of d>": the good line with that edit, on one line. R(verdict, ...) is a round.
line() {
  python3 -c '
import json, sys
d = json.loads(sys.argv[1])
def R(verdict="FAIL", kind="full", repeats=0, **found):
    if verdict == "FAIL" and not found:
        found = {"test": 1}
    return {"kind": kind, "verdict": verdict, "repeats": repeats,
            "blocking": dict({"behaviour": 0, "test": 0, "doc": 0, "rule": 0}, **found)}
exec(sys.argv[2])
print(json.dumps(d))' "$GOOD" "${1:-}"
}

f="$T/count.jsonl"
accepts() { # accepts <label> <edit>
  { line "d['step']='01'"; line "$2"; } > "$f"
  local out status; out="$(python3 "$count" check "$f" 2>&1)"; status=$?
  [ "$status" = 0 ] && [ "$out" = "2 good, 0 bad, 0 from version 1 (not checked)" ] \
    && pass "accepts $1" || bad "accepts $1 (exit $status: $out)"
}
rejects() { # rejects <label> <edit> <fault text>: the bad line is line 2
  { line "d['step']='01'"; line "$2"; } > "$f"
  local out status; out="$(python3 "$count" check "$f" 2>&1)"; status=$?
  if [ "$status" = 1 ] && printf '%s\n' "$out" | grep -F "$f:2: " | grep -qF -- "$3" \
    && printf '%s\n' "$out" | grep -qF "1 good, 1 bad, 0 from version 1" \
    && ! printf '%s\n' "$out" | grep -qF Traceback; then
    pass "rejects $1"
  else
    bad "rejects $1 (exit $status: $out)"
  fi
}

accepts "a good line" ''
accepts "a trivial step with no rounds" "d['tier']='trivial'; d['rounds']=[]"
accepts "all-null tokens" "d['tokens']={'planner':None,'implementer':None,'verifier':None}"
accepts "PASS then FAIL then PASS (red CI)" "d['rounds']=[R('PASS'), R(), R('PASS', repeats=0)]; d['stops']=['ci_red','ci_red']"
accepts "finished equal to started" "d['finished']=d['started']"
accepts "an escalated step" "d['escalated']='lite'; d['rounds']=[R(kind='lite'), R('PASS')]"
accepts "a repeat in a later round" "d['rounds']=[R(), R(repeats=1), R('PASS', kind='recheck')]"

rejects "a missing top-level key" "del d['tokens']" "missing key tokens"
rejects "a missing v" "del d['v']" "missing key v"
rejects "an unknown key" "d['extra']=1" "unknown key extra"
rejects "a missing key in a round" "del d['rounds'][0]['repeats']" "round 1: missing key repeats"
rejects "an unknown key in a round" "d['rounds'][0]['extra']=1" "round 1: unknown key extra"
rejects "a missing key in blocking" "del d['rounds'][0]['blocking']['doc']" "round 1: blocking: missing key doc"
rejects "an unknown finding kind" "d['rounds'][0]['blocking']['gate']=0" "round 1: blocking: unknown key gate"
rejects "a missing role in tokens" "del d['tokens']['verifier']" "tokens: missing key verifier"
rejects "an unknown role in tokens" "d['tokens']['other']=None" "tokens: unknown key other"
rejects "a missing token figure" "del d['tokens']['planner']['cache_read']" "tokens: planner: missing key cache_read"
rejects "an unknown token figure" "d['tokens']['planner']['total']=3" "tokens: planner: unknown key total"
rejects "version 3" "d['v']=3" "unknown version 3"
rejects "version 2.0" "d['v']=2.0" "unknown version 2.0"
rejects "version 1 written as v" "d['v']=1" "unknown version 1"
rejects "an unknown tier" "d['tier']='huge'" "unknown tier huge"
rejects "an unknown round kind" "d['rounds'][0]['kind']='quick'" "round 1: unknown kind quick"
rejects "an unknown verdict" "d['rounds']=[R('MAYBE'), R('PASS')]" "round 1: unknown verdict MAYBE"
rejects "an unknown stop reason" "d['stops']=['bored']" "unknown stop reason bored"
rejects "a PASS with blocking findings" "d['rounds']=[R('PASS', test=1)]" "round 1: a PASS with blocking findings"
rejects "a FAIL with none" "d['rounds']=[R(test=0), R('PASS')]" "round 1: a FAIL with no blocking findings"
rejects "a last round that is a FAIL" "d['rounds']=[R('PASS'), R()]" "the last round is not a PASS"
rejects "no rounds in full" "d['rounds']=[]" "no rounds, and the tier is not trivial"
rejects "no rounds in lite" "d['tier']='lite'; d['rounds']=[]" "no rounds, and the tier is not trivial"
rejects "a trivial step ending in FAIL" "d['tier']='trivial'; d['rounds']=[R()]" "the last round is not a PASS"
rejects "a finish before the start" "d['finished']='2026-01-31T08:59:59Z'" "finished is before started"
rejects "a time in another form" "d['started']='2026-1-31T09:00:00Z'" "started or finished is not a time"
rejects "a repeated step" "d['step']='01'" "step 01 is also on line 1"
rejects "true as a count" "d['human_items']=True" "human_items is not a count"
rejects "a negative count" "d['rounds']=[R(test=-1), R('PASS')]" "round 1: blocking: test is not a count"
rejects "more repeats than findings" "d['rounds']=[R(), R(repeats=2), R('PASS')]" "round 2: more repeats than blocking findings"
rejects "a repeat in round 1" "d['rounds']=[R(repeats=1), R('PASS')]" "round 1: repeats in the first round"
rejects "escalated without full" "d['tier']='lite'; d['escalated']='trivial'" "escalated is set but tier is not full"
rejects "rounds that are null" "d['rounds']=None" "rounds is not a list"
rejects "a list as the tier" "d['tier']=[]" "unknown tier []"
rejects "a list as a stop" "d['stops']=[[1]]" "unknown stop reason [1]"
rejects "a number as the title" "d['title']=5" "title is not a non-empty string"
rejects "a list as blocking" "d['rounds'][0]['blocking']=[]" "round 1: blocking: not an object"

for raw in 'nope' '[1]' "$(printf '\377')" "$(python3 -c 'print("["*100000)')"; do
  { line "d['step']='01'"; printf '%s\n' "$raw"; } > "$f"
  out="$(python3 "$count" check "$f" 2>&1)"; status=$?
  [ "$status" = 1 ] && printf '%s\n' "$out" | grep -qF "$f:2: not a JSON object" \
    && ! printf '%s\n' "$out" | grep -qF Traceback \
    && pass "rejects a line that is not a JSON object" || bad "rejects a line that is not a JSON object (exit $status)"
done

# The round cap.
four="d['rounds']=[R(), R(), R(), R(kind='recheck'), R('PASS')]"
rejects "four failed rounds without round_cap" "$four" "4 failed rounds and no round_cap stop"
accepts "four failed rounds with round_cap" "$four; d['stops']=['round_cap']"
accepts "three failed rounds without round_cap" "d['rounds']=[R(), R(), R(), R('PASS')]"

# Reviews from outside the loop: beside the verifier's rounds, never in place of one.
RV="kind='review'"
accepts "reviews beside the verifier's rounds" "d['rounds']=[R('PASS'), R($RV), R('PASS'), R('PASS', $RV)]"
for reason in question_sent review_unavailable publish; do
  accepts "the stop reason $reason" "d['stops']=['$reason']"
done
rejects "a review PASS with blocking findings" "d['rounds']=[R('PASS'), R('PASS', $RV, test=1)]" "round 2: a PASS with blocking findings"
rejects "a review FAIL with none" "d['rounds']=[R('PASS'), R($RV, test=0), R('PASS')]" "round 2: a FAIL with no blocking findings"
rejects "a failed review as the last round" "d['rounds']=[R('PASS'), R($RV)]" "the last round is not a PASS"
mixed="d['rounds']=[R(), R(), R($RV), R(), R('PASS')]"
rejects "a failed review counted towards the four" "$mixed" "4 failed rounds and no round_cap stop"
accepts "failed reviews and rounds with round_cap" "$mixed; d['stops']=['round_cap']"
rejects "a review and no verifier round" "d['rounds']=[R('PASS', $RV)]" "no verifier round, and the tier is not trivial"
rejects "a review PASS after a verifier FAIL" "d['rounds']=[R(), R('PASS', $RV)]" "the last verifier round is not a PASS"
rejects "a round that is not an object before a review" "d['rounds']=[5, R('PASS', $RV)]" "round 1: not an object"
accepts "a trivial step with a review alone" "d['tier']='trivial'; d['rounds']=[R('PASS', $RV)]"
accepts "a round that never finished" "d['rounds']=[R(test=0, rule=1), R('PASS')]"

# ext: any object, and only at the top level.
accepts "an empty ext" "d['ext']={}"
accepts "an ext of any content" "d['ext']={'v': None, 'rounds': [[1, {'a': 'b'}]], 'extra': {'ext': 5}}"
for value in None '[]' "'x'" 0 True; do
  rejects "ext as $value" "d['ext']=$value" "ext is not an object"
done
rejects "an unknown key beside ext" "d['ext']={}; d['extra']=1" "unknown key extra"
rejects "ext in a round" "d['rounds'][0]['ext']={}" "round 1: unknown key ext"

# Version 1: the three key sets that have existed.
V1='"rounds": 1, "verdicts": ["PASS"], "stops": [], "human_items": 0, "started": "x", "finished": "y", "tokens": {}'
{ echo "{\"step\": \"01\", \"title\": \"a\", $V1}"
  echo "{\"step\": \"02\", \"title\": \"a\", $V1, \"dark_items\": 0}"
  echo
  echo "{\"step\": \"02\", \"title\": \"a\", $V1, \"dark_items\": 0, \"tier\": \"full\", \"escalated\": null}"
  line ''; } > "$f"
out="$(python3 "$count" check "$f" 2>&1)"; status=$?
same "accepts version 1 lines and counts them" "$status $out" "0 1 good, 0 bad, 3 from version 1 (not checked)"
{ echo "{\"step\": \"07\", \"title\": \"a\", $V1}"; line ''; } > "$f"
out="$(python3 "$count" check "$f" 2>&1)"
printf '%s\n' "$out" | grep -qF "$f:2: step 07 is also on line 1" \
  && pass "a version 2 line repeating a version 1 step" || bad "a version 2 line repeating a version 1 step ($out)"
{ line ''; echo "{\"step\": \"07\", \"title\": \"a\", $V1}"; } > "$f"
out="$(python3 "$count" check "$f" 2>&1)"
printf '%s\n' "$out" | grep -qF "$f:2: step 07 is also on line 1" \
  && pass "a version 1 line repeating a version 2 step" || bad "a version 1 line repeating a version 2 step ($out)"
: > "$f"; out="$(python3 "$count" check "$f")"; same "an empty file is clean" "$? $out" "0 0 good, 0 bad, 0 from version 1 (not checked)"
mkdir "$T/cwd"; line '' > "$T/cwd/COUNT.jsonl"
out="$(cd "$T/cwd" && python3 "$count" check)"; same "check reads COUNT.jsonl by default" "$? $out" "0 1 good, 0 bad, 0 from version 1 (not checked)"

# The example in COUNT.md is itself a valid line.
python3 -c '
import json, sys
rows, on = [], False
for row in open(sys.argv[1], encoding="utf-8"):
    on = on or row.startswith("    {\"v\"")
    if on and not row.strip():
        break
    if on:
        rows.append(row)
print(json.dumps(json.loads("".join(rows))))' "$here/skills/step/COUNT.md" > "$f"
out="$(python3 "$count" check "$f")"; same "the example in COUNT.md passes check" "$? $out" "0 1 good, 0 bad, 0 from version 1 (not checked)"

# report
T0="{'planner':None,'implementer':None,'verifier':None}"
{ line "d['step']='01'; d['rounds']=[R(test=2), R('PASS')]; d['tokens']={'planner':{'output':10,'cache_read':100},'implementer':{'output':20,'cache_read':200},'verifier':None}"
  line "d['step']='02'; d['rounds']=[R(test=1, doc=1), R(behaviour=1, repeats=1), R('PASS', kind='recheck')]; d['tokens']={'planner':{'output':1,'cache_read':2},'implementer':None,'verifier':None}"
  line "d['step']='03'; d['tier']='trivial'; d['rounds']=[]; d['tokens']=$T0"
  line "d['step']='04'; d['tier']='lite'; d['rounds']=[R('PASS', kind='lite')]; d['tokens']=$T0"
  echo "{\"step\": \"00\", \"title\": \"a\", $V1}"
  line "d['step']='05'; d['rounds']=[R(test=9)]"; } > "$f"
out="$(python3 "$count" report "$f")"; status=$?
same "report" "$status $out" "0 steps counted: 4 (left out: 1 from version 1, 1 with faults)
passed round 1: 1 of 3 (33.3%)
failed round 1 on test findings alone: 1 of 3 (33.3%)
verify rounds per step: 2.00
rounds: full 4, recheck 1, lite 1
blocking findings: behaviour 1, test 3, doc 1, rule 0; repeats 1
planner tokens: output 11, cache reads 102 (known for 2 of 4 steps)
implementer tokens: output 20, cache reads 200 (known for 1 of 4 steps)
verifier tokens: output none, cache reads none (known for 0 of 4 steps)"
# Reviews change no figure of the verifier's: the same steps with and without them.
steps() { # steps <1 to add reviews, else 0>
  local on="$1"
  line "d['step']='01'; d['rounds']=[R('PASS')]; on=$on
if on: d['rounds']=[R(kind='review', test=1), R('PASS')]"
  line "d['step']='02'; d['rounds']=[R(doc=1), R('PASS')]; on=$on
if on: d['rounds']+=[R(kind='review', behaviour=2, repeats=1), R('PASS', kind='review')]"
  line "d['step']='03'; d['tier']='trivial'; d['rounds']=[]; on=$on
if on: d['rounds']=[R('PASS', kind='review')]"
}
steps 0 > "$f"; plain="$(python3 "$count" report "$f")"
steps 1 > "$f"; out="$(python3 "$count" report "$f")"; status=$?
same "report keeps reviews out of the verifier's figures" "$status $(printf '%s\n' "$out" | grep -v '^reviews: ')" "0 $plain"
same "report gives reviews a row" "$(printf '%s\n' "$out" | grep -A1 '^blocking findings: ' | tail -n 1)" \
  "reviews: 4, 2 failed; blocking findings: behaviour 2, test 1, doc 0, rule 0; repeats 1"
: > "$f"; out="$(python3 "$count" report "$f")"; status=$?
[ "$status" = 0 ] && printf '%s\n' "$out" | grep -qx 'passed round 1: none' \
  && printf '%s\n' "$out" | grep -qx 'verify rounds per step: none' \
  && pass "report on an empty file" || bad "report on an empty file (exit $status: $out)"

# Exit codes and messages.
for verb in check report; do
  out="$(python3 "$count" "$verb" "$T/absent" 2>"$T/err")"; status=$?
  [ "$status" = 1 ] && [ -z "$out" ] && [ "$(grep -c . "$T/err")" = 1 ] && grep -q '^step-loop: ' "$T/err" \
    && pass "$verb on a file that is not there" || bad "$verb on a file that is not there (exit $status)"
done
for args in '' 'nonsense' 'record x' 'check a b'; do
  out="$(python3 "$count" $args 2>"$T/err" </dev/null)"; status=$?
  [ "$status" = 2 ] && [ -z "$out" ] && [ -s "$T/err" ] && pass "usage: '$args'" || bad "usage: '$args' (exit $status)"
done

# tokens and record, in a throwaway repository.
repo="$T/repo"; mkdir -p "$repo" "$T/elsewhere" "$T/tr"
cd "$repo" || exit 1
git init -q; git config user.email t@example.invalid; git config user.name t
echo a > a.txt; git add .; git commit -qm init; git checkout -q -b step-01-probe
workers="$repo/.git/step-loop/workers.jsonl"

# msg <id> <output> <cache read>: one transcript row (the last two are JSON values).
msg() { printf '{"type":"assistant","message":{"id":"%s","usage":{"output_tokens":%s,"cache_read_input_tokens":%s}}}\n' "$1" "$2" "$3"; }
noteit() { # noteit <role> <transcript json value> [branch]
  mkdir -p "${workers%/*}"
  printf '{"branch":"%s","role":"%s","transcript":%s}\n' "${3:-step-01-probe}" "$1" "$2" >> "$workers"
}
note() { noteit "$1" "\"$2\"" "${3:-}"; }
tk() { python3 "$count" tokens "$@" 2>/dev/null; }
NONE='{"planner": null, "implementer": null, "verifier": null}'

out="$(tk)"; same "no workers file gives null" "$? $out" "0 $NONE"

{ echo '{"type":"user","message":{"role":"user"}}'; msg m1 5 100; msg m1 5 100; msg m1 7 100; msg m2 11 null; } > "$T/tr/a"
{ msg m1 1 2; } > "$T/tr/b"; { msg m1 30 40; } > "$T/tr/c"
note planner "$T/tr/a"; note planner "$T/tr/a"
note verifier "$T/tr/b"; note verifier "$T/tr/c"
note implementer "$T/tr/c" step-02-other
out="$(tk)"
same "a message once, a transcript once, a role's workers added, this branch only" "$out" \
  '{"planner": {"output": 18, "cache_read": 100}, "implementer": null, "verifier": {"output": 31, "cache_read": 42}}'
out="$(tk step-02-other)"
same "tokens takes a branch" "$out" '{"planner": null, "implementer": {"output": 30, "cache_read": 40}, "verifier": null}'
HOME="$T" note implementer '~/tr/c'
out="$(HOME="$T" tk)"
printf '%s' "$out" | grep -qF '"implementer": {"output": 30, "cache_read": 40}' \
  && pass "a path starting with ~ is expanded" || bad "a path starting with ~ is expanded ($out)"

# One bad transcript beside a good one in the same role: null, and the other role keeps its number.
nulls() { # nulls <label> <transcript json value>
  rm -f "$workers"
  note planner "$T/tr/b"; noteit planner "$2"; note verifier "$T/tr/c"
  local out status; out="$(python3 "$count" tokens 2>"$T/err")"; status=$?
  if [ "$status" = 0 ] && ! grep -q Traceback "$T/err" \
    && [ "$out" = '{"planner": null, "implementer": null, "verifier": {"output": 30, "cache_read": 40}}' ]; then
    pass "null for $1"
  else
    bad "null for $1 (exit $status: $out)"
  fi
}
x="$T/tr/x"
nulls "no transcript path" null
nulls "a missing transcript" "\"$T/tr/absent\""
nulls "a directory as transcript" "\"$T/tr\""
{ msg m1 1 1; printf '{"type":"assist'; } > "$x"; nulls "a cut-off last row" "\"$x\""
{ msg m1 1 1; echo '[1]'; } > "$x"; nulls "a row that is not an object" "\"$x\""
{ msg m1 1 1; printf '\377\n'; } > "$x"; nulls "a row that is not UTF-8" "\"$x\""
{ msg m1 1 1; echo '{"type":"assistant","message":{"usage":{"output_tokens":1,"cache_read_input_tokens":1}}}'; } > "$x"; nulls "a message without an id" "\"$x\""
{ msg m1 1 1; echo '{"type":"assistant","message":{"id":"m2"}}'; } > "$x"; nulls "a message without usage" "\"$x\""
{ msg m1 1 1; echo '{"type":"assistant","message":{"id":"m2","usage":{"cache_read_input_tokens":1}}}'; } > "$x"; nulls "no output_tokens" "\"$x\""
{ msg m1 1 1; msg m2 null 1; } > "$x"; nulls "null output_tokens" "\"$x\""
{ msg m1 1 1; msg m2 '"3"' 1; } > "$x"; nulls "output_tokens that is not a count" "\"$x\""
{ msg m1 1 1; echo '{"type":"assistant","message":{"id":"m2","usage":{"output_tokens":1}}}'; } > "$x"; nulls "no cache_read_input_tokens" "\"$x\""
{ msg m1 1 1; msg m2 1 true; } > "$x"; nulls "cache reads that are not a count" "\"$x\""
echo '{"type":"user"}' > "$x"; nulls "no assistant message" "\"$x\""
if [ "$(id -u)" != 0 ]; then
  msg m1 1 1 > "$x"; chmod 000 "$x"; nulls "an unreadable transcript" "\"$x\""; chmod 644 "$x"
else
  echo "skip unreadable transcript (running as root)"
fi
for row in 'nope' '[1]' '{"branch":"step-01-probe"}' '{"branch":"step-01-probe","role":"other","transcript":null}'; do
  rm -f "$workers"; note planner "$T/tr/b"; echo "$row" >> "$workers"
  out="$(python3 "$count" tokens 2>"$T/err")"; status=$?
  same "a workers line that cannot be read ($row) makes every role null" "$status $out" "0 $NONE"
done
out="$(cd "$T/elsewhere" && GIT_CEILING_DIRECTORIES="$T" python3 "$count" tokens 2>"$T/err")"; status=$?
[ "$status" = 1 ] && [ -z "$out" ] && grep -q '^step-loop: ' "$T/err" \
  && pass "tokens outside a repository" || bad "tokens outside a repository (exit $status: $out)"
rm -rf "$repo/.git/step-loop"

# record, through the command in hooks.json.
hook="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["SubagentStop"][0]["hooks"][0]["command"])' "$here/hooks/hooks.json")"
export GIT_CEILING_DIRECTORIES="$T"
fire() { # fire <stdin>; sets status and out. Runs from outside the repository.
  out="$(cd "$T/elsewhere" && printf '%s' "$1" | CLAUDE_PLUGIN_ROOT="${ROOT:-$here}" PATH="${HOOKPATH:-$PATH}" /bin/sh -c "$hook" 2>"$T/err")"
  status=$?
}
input() { printf '{"cwd":"%s","agent_type":"%s","agent_transcript_path":"%s","transcript_path":"/main"}' "$repo" "$1" "${2:-/t/$1}"; }
rows() { if [ -f "$workers" ]; then cat "$workers"; fi; }
quiet() { [ "$status" = 0 ] && [ -z "$out" ] && ! grep -q Traceback "$T/err"; }
tree="$(git status --porcelain --ignored -uall)"

for role in planner implementer verifier; do
  rm -f "$workers"; fire "$(input "step-loop:$role")"
  if quiet && [ "$(rows)" = "{\"branch\": \"step-01-probe\", \"role\": \"$role\", \"transcript\": \"/t/step-loop:$role\"}" ]; then
    pass "record notes step-loop:$role"
  else
    bad "record notes step-loop:$role (exit $status: $(rows))"
  fi
done
same "record writes nothing in the working tree" "$(git status --porcelain --ignored -uall)" "$tree"

rm -f "$workers"
fire "{\"cwd\":\"$repo\",\"agent_type\":\"step-loop:planner\"}"
same "record notes a worker without a transcript path as null" "$(rows)" \
  '{"branch": "step-01-probe", "role": "planner", "transcript": null}'
rm -f "$workers"

ignored() { # ignored <label> <stdin>
  fire "$2"
  quiet && [ -z "$(rows)" ] && pass "record: $1" || bad "record: $1 (exit $status: $(rows))"
}
for agent in other:planner planner general-purpose step-loop:planner2 step-loop:; do
  ignored "ignores $agent" "$(input "$agent")"
done
ignored "empty input" ''
ignored "input that is not JSON" 'nope'
ignored "a JSON list" '[]'
ignored "an empty object" '{}'
ignored "a cwd that is not there" "{\"cwd\":\"$T/absent\",\"agent_type\":\"step-loop:planner\"}"
ignored "a cwd that is not a repository" "{\"cwd\":\"$T/elsewhere\",\"agent_type\":\"step-loop:planner\"}"
mkdir "$T/empty" "$T/nogit"; ln -s "$(command -v python3)" "$T/nogit/python3"
HOOKPATH="$T/empty" ignored "without python3" "$(input step-loop:planner)"
HOOKPATH="$T/nogit" ignored "without git" "$(input step-loop:planner)"
ROOT="$T/absent" ignored "with the plugin root pointing nowhere" "$(input step-loop:planner)"
git checkout -q -B main
ignored "on branch main" "$(input step-loop:planner)"
git checkout -q --detach
ignored "on a detached HEAD" "$(input step-loop:planner)"
same "record still writes nothing in the working tree" "$(git status --porcelain --ignored -uall)" "$tree"

# The hook's matcher (Python's engine here, JavaScript's in Claude Code).
python3 -c '
import json, re, sys
m = json.load(open(sys.argv[1]))["hooks"]["SubagentStop"][0]["matcher"]
yes = ["step-loop:planner", "step-loop:implementer", "step-loop:verifier"]
no = ["step-loop:planner2", "x-step-loop:planner", "general-purpose", ""]
sys.exit(not (all(re.search(m, a) for a in yes) and not any(re.search(m, a) for a in no)))' \
  "$here/hooks/hooks.json" && pass "the matcher takes the three workers only" || bad "the matcher takes the three workers only"


# A failed outside review, as the loop writes it: after a PASS, then the fix's own rounds.
failed_review="d['rounds']=[R(), R('PASS'), R($RV), R(), R('PASS')]"
accepts "a failed review and the rounds after it" "$failed_review"
four="d['rounds']=[R(), R('PASS'), R($RV), R(), R(), R('PASS')]"
rejects "four failures, one a review, need round_cap" "$four" "4 failed rounds and no round_cap stop"
accepts "four failures, one a review, with round_cap" "$four; d['stops']=['round_cap']"

[ "$fails" -eq 0 ] && echo "count: all checks passed" || { echo "count: $fails failed"; exit 1; }
