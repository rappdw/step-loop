#!/usr/bin/env bash
# Tests scripts/progress.py, which records the step in progress and says where to go on.
# Git, the script and scripts/round-cap.sh are real; the workers' edits are made here.
# Writes only to a temp directory, which it removes. Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/scripts/progress.py"
cap="$here/scripts/round-cap.sh"
# The fingerprint, read from the skill so it cannot drift.
eval "$(awk '/^       fp\(\) \( set -o pipefail/{on=1} on{print} on&&/\|\| echo unknown \)$/{exit}' \
        "$here/skills/step/SKILL.md" | sed 's/^       //')"
command -v fp > /dev/null || { echo "FAIL: no fp() in skills/step/SKILL.md"; exit 1; }
eval "$(awk '/^       snap\(\) \( d=/{on=1} on{print} on&&/echo "\$t" \)$/{exit}' \
        "$here/skills/step/SKILL.md" | sed 's/^       //')"
command -v snap > /dev/null || { echo "FAIL: no snap() in skills/step/SKILL.md"; exit 1; }

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
mkdir "$T/home"
export HOME="$T/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES="$T"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OPTIONAL_LOCKS CLAUDE_PROJECT_DIR XDG_CONFIG_HOME
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted: $3; got: $2)"; fi; }
has()  { case $2 in *"$3"*) pass "$1" ;; *) bad "$1 (no '$3' in: $2)" ;; esac; }

# ---- a template repository: build, and step-07-export on it ----
P=.step-decisions/progress.json
tmpl="$T/tmpl"
mkdir "$tmpl"; cd "$tmpl" || exit 1
git init -q; git config user.email t@example.invalid; git config user.name t
git config commit.gpgsign false
printf -- '---\nintegration_branch: build\n---\n' > STEP-LOOP.md
echo '.step-decisions/' > .gitignore
echo plan > PLAN.md; echo '{}' > COUNT.jsonl; echo code > src.txt
git add .; git commit -qm init
git checkout -q -b build
git checkout -q -b step-07-export

n=0
new() { n=$((n+1)); R="$T/repo $n"; cp -Rp "$tmpl" "$R"; cd "$R" || exit 1; }

# p <args>: run the script; sets status, out, err. say <stdin> <args>: the same with stdin.
p() { python3 "$script" "$@" > "$T/out" 2> "$T/err" < /dev/null; status=$?
      out="$(cat "$T/out")"; err="$(cat "$T/err")"; }
say() { local in="$1"; shift
        printf '%s' "$in" | python3 "$script" "$@" > "$T/out" 2> "$T/err"; status=$?
        out="$(cat "$T/out")"; err="$(cat "$T/err")"; }
# must <args>: a command a case is built from, which has to work.
must() { p "$@"; [ "$status" = 0 ] || bad "set-up: progress.py $* (exit $status: $err)"; }
must_say() { say "$@"; [ "$status" = 0 ] || bad "set-up: progress.py $2 (exit $status: $err)"; }
file() { if [ -L $P ]; then echo "link $(readlink $P)"; elif [ -d $P ]; then echo dir
         elif [ -f $P ]; then cat $P; else echo none; fi; }
# place <label> <wanted>: resume names exactly that place, once, and writes nothing.
place() {
  local before lines
  before="$(file)"
  p resume
  lines="$(printf '%s\n' "$out" | grep -c '^place:')"
  if [ "$status" = 0 ] && [ "$lines" = 1 ] && [ "$(printf '%s\n' "$out" | head -n 1)" = "place: $2" ] \
      && [ "$(file)" = "$before" ]; then
    pass "$1"
  else
    bad "$1 (wanted: place: $2; exit $status; got: $(printf '%s\n' "$out" | head -n 2) $err)"
  fi
}
why() { has "$1" "$(printf '%s\n' "$out" | grep '^why: ')" "$2"; }
# refused <label> <args...>: exit 1, a reason on stderr, the file as it was, no neighbour.
# refused_in <label> <stdin> <args...>: the same with stdin.
refused() { local label="$1"; shift; refused_in "$label" "" "$@"; }
refused_in() {
  local label="$1" in="$2" before; shift 2
  before="$(file)"
  say "$in" "$@"
  if [ "$status" = 1 ] && [[ $err == "step-loop progress: "* ]] && [ "$(file)" = "$before" ] \
      && [ ! -e $P.tmp ]; then pass "$label"
  else bad "$label (exit $status; stderr: $err)"; fi
}

plan()  { mkdir -p steps; echo "the plan" > steps/07-export.md; }
work()  { echo change >> src.txt; echo new > new.txt; }
books() { echo done >> PLAN.md; echo '{"step":"07"}' >> COUNT.jsonl; }
commit() { git add -A; git commit -q --allow-empty -m "${1:-step 07: Export}"; }

# States the loop passes through, each a fresh repository.
started()  { new; must start 07 full; }
planned()  { started; plan; must at build; }
built()    { planned; work; must at verify; }
failed()   { built; must round full; must_say "a finding" verdict FAIL; }
passing()  { built; must round full; must verdict PASS; }
# field <python expression on the record r>
field() { python3 -c 'import json,sys
r = json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' $P "$1"; }
# edit_record <file> <python that changes the record r>: write the changed copy to $P
edit_record() { python3 -c 'import json,sys
r = json.load(open(sys.argv[1])); exec(sys.argv[3]); json.dump(r, open(sys.argv[2], "w"))' "$1" $P "$2"; }

# ---- 1. one place: every row of both tables ----
new;                        place "no record, a step branch with nothing on it" plan
echo x > u;                 place "no record, a step branch with an untracked file" ask
new; echo x >> src.txt;     place "no record, a step branch with a changed file" ask
new; commit;                place "no record, a step branch with a commit of its own" ask
new; git checkout -q build; place "no record, on build, clean" none
echo x > u;                 place "no record, on build, an untracked file" none
echo x >> src.txt;          place "no record, on build, a changed tracked file" ask
git checkout -q src.txt; git checkout -q --detach
                            place "no record, detached, clean" none
echo x >> src.txt;          place "no record, detached, a changed file" ask
new; git checkout -q build; echo x >> src.txt; git add src.txt
                            place "no record, on build, a staged change" ask

started;                    place "start of a full step" plan
new; must start 07 lite;    place "start of a lite step" build
new; must start 07 trivial; place "start of a trivial step" build
planned;                    place "build with a plan only" build
built; must at build;       place "build with built work" build
built;                      place "verify with built work" verify
passing;                    place "passed with built work" verify
planned; must at verify;    place "verify with a plan only" build
started; must at verify;    place "verify with nothing at all" plan
new; commit; must start 07 full; must at verify
                            place "verify, nothing built, clean with a commit of its own" pr
must at passed;             place "passed, nothing built, clean with a commit of its own" pr
started; must at build;     place "build without a plan" plan
new; must start 07 lite;    must at verify
                            place "a lite step with nothing built and no plan" build

# A plan with the same number, committed before the branch.
old_plan() { new; git checkout -q build; mkdir steps; echo "an older plan" > steps/07-old.md
             commit "an older plan"; git checkout -q step-07-export; git merge -q --ff-only build; }
old_plan; must start 07 full; must at build
place "build with only an older plan of that number" plan
work; must at verify
place "built work with only an older plan" ask
why "the reason says there is no plan" "no plan"
old_plan; must start 07 full; echo "the new plan" >> steps/07-old.md; work; must at verify
place "an old plan file that was rewritten is this step's plan" verify
old_plan; echo "" > steps/07-empty.md; : > steps/07-empty.md; must start 07 full; must at build
place "an empty plan file is no plan" plan

passing; books; commit;     place "what passed is committed, pr not recorded" pr
must at pr;                 place "committed and recorded" pr

# Another branch is checked out.
planned; commit; must at pr; git checkout -q build
place "another branch, clean: the recorded branch decides" pr
echo x > u;                 place "another branch with an untracked file" ask
why "the reason says the branch is not checked out" "not checked out"
rm u; echo x >> src.txt;    place "another branch with a changed file" ask

# ---- 2. uncommitted work gets a full round ----
built;                      place "uncommitted work at verify" verify
built; must round full;     place "with a round open" verify
passing;                    place "at passed" verify
books;                      place "at passed with the row and line written" verify
passing; echo "answers" >> steps/07-export.md
                            place "the plan edited after the verdict" verify
built; echo "frozen" >> steps/07-export.md
                            place "the plan edited after verify" verify

# ---- 3. missing, damaged or at odds ----
new; plan;                  place "missing, with a plan only" ask
case $out in *"
record: "*) bad "a record: line with no file" ;; *) pass "no record: line with no file" ;; esac
why "without a record: the reason names untracked files" "changed or untracked files"
new; commit; p resume;      why "without a record: the reason names own commits" "commits of its own"
new; git checkout -q build; echo x >> src.txt; p resume
why "without a record, on build: the reason names a tracked file" "a tracked file is changed"

# One good record with a failed, a passed and an open round, an answered and an open stop.
built; must round full; must_say "a finding" verdict FAIL; must round recheck; must verdict PASS
must round lite
must_say "answered" stop decision; answered="$out"
must_say "yes" answer "$answered" --message m1 --turn t1
must_say "open" stop ci_red
cp $P "$T/good.json"
place "the good record the damaged ones are made from" verify
has "it has a record: line" "$out" "
record: {
  \"v\": 1,"
damaged() { # damaged <label> <python that changes the record r>
  edit_record "$T/good.json" "$2"
  place "damaged: $1" ask
  why "damaged is the reason: $1" "damaged"
  case $out in *"
record: "*|*"
open stop: "*) bad "a damaged record is printed: $1" ;; esac
}
damaged "another v" 'r["v"] = 2'
damaged "v as true" 'r["v"] = True'
damaged "a key missing" 'del r["escalated"]'
damaged "a key too many" 'r["extra"] = 1'
damaged "a step that is none" 'r["step"] = "x7"; r["branch"] = "step-x7-export"; r["stops"] = []'
damaged "an unknown tier" 'r["tier"] = "huge"'
damaged "an unknown escalation" 'r["escalated"] = "full"'
damaged "an unknown stage" 'r["at"] = "review"'
damaged "a wrong branch" 'r["branch"] = "step-08-export"'
damaged "a branch that is a revision" 'r["branch"] = "step-07-export~1"'
damaged "a branch with two dots" 'r["branch"] = "step-07-export..x"'
damaged "a branch with a reflog selector" 'r["branch"] = "step-07-export@{1}"'
damaged "a branch that is no string" 'r["branch"] = 7'
damaged "a head that is no id" 'r["head"] = "HEAD"'
damaged "a tree that is no id" 'r["tree"] = "HEAD"'
damaged "a time that is none" 'r["started"] = "today"'
damaged "rounds that are no list" 'r["rounds"] = {}'
damaged "a round that is no object" 'r["rounds"][0] = "full"'
damaged "a round without its verdict key" 'del r["rounds"][2]["verdict"]'
damaged "a round with a key too many" 'r["rounds"][0]["extra"] = 1'
damaged "a round of an unknown kind" 'r["rounds"][0]["kind"] = "review"'
damaged "a round whose tree is no id" 'r["rounds"][0]["tree"] = "HEAD"'
damaged "an unknown verdict" 'r["rounds"][1]["verdict"] = "MAYBE"'
damaged "a FAIL without findings" 'r["rounds"][0]["blocking"] = None'
damaged "a FAIL with blank findings" 'r["rounds"][0]["blocking"] = " "'
damaged "a PASS with findings" 'r["rounds"][1]["blocking"] = "x"'
damaged "an open round with findings" 'r["rounds"][2]["blocking"] = "x"'
damaged "stops that are no list" 'r["stops"] = {}'
damaged "a stop that is no object" 'r["stops"][1] = "07-20260131T090000Z"'
damaged "a stop with only an id" 'r["stops"] = [{"id": "x"}]'
damaged "a stop without a key" 'del r["stops"][1]["sent"]'
damaged "a stop with a key too many" 'r["stops"][1]["extra"] = 1'
damaged "a stop id of another form" 'r["stops"][1]["id"] = "07-now"'
damaged "a stop id of another step" 'r["stops"][1]["id"] = "08-20260131T090000Z"'
damaged "two stops with one id" 'r["stops"][1]["id"] = r["stops"][0]["id"]'
damaged "a stop of an unknown reason" 'r["stops"][1]["reason"] = "boredom"'
damaged "a stop with blank text" 'r["stops"][1]["text"] = " "'
damaged "a stop whose text is no string" 'r["stops"][1]["text"] = 1'
damaged "sent that is no boolean" 'r["stops"][1]["sent"] = 0'
damaged "an answer that is no object" 'r["stops"][0]["answer"] = "yes"'
damaged "an answer without a key" 'del r["stops"][0]["answer"]["time"]'
damaged "an answer with a key too many" 'r["stops"][0]["answer"]["extra"] = 1'
damaged "an answer with blank words" 'r["stops"][0]["answer"]["words"] = " "'
damaged "an answer whose message is no string" 'r["stops"][0]["answer"]["message"] = 1'
damaged "an answer with a blank turn" 'r["stops"][0]["answer"]["turn"] = ""'
damaged "a turn without a message" 'r["stops"][0]["answer"]["message"] = None'
damaged "an answer at no time" 'r["stops"][0]["answer"]["time"] = "today"'
for content in "" '{"v": 1, "step": "07"' '[]'; do
  new; mkdir .step-decisions; printf '%s' "$content" > $P
  git checkout -q build
  place "damaged, on a clean build: '$content'" ask
  case $out in *"
record: "*) bad "a record: line for a damaged file: '$content'" ;; esac
  must clear; place "and clear removes it: '$content'" none
done
new; mkdir .step-decisions; ln -s nowhere $P; place "damaged: a dangling symlink" ask
must clear; [ ! -L $P ] && pass "clear removes a symlink" || bad "the symlink stays"
new; mkdir -p .step-decisions; must start 07 full; mv $P saved.json; ln -s ../saved.json $P
place "damaged: a symlink to a good record" ask
new; mkdir -p $P;           place "damaged: a directory" ask
must clear;                 [ ! -e $P ] && pass "clear removes an empty directory" || bad "the directory stays"
must clear;                 pass "clear with no record exits 0"

built; echo more >> src.txt
place "at odds: a file touched after verify" ask
why "the reason names the path" "src.txt"
built; echo u > later.txt;  place "at odds: an untracked file added after verify" ask
built; echo more >> PLAN.md
place "at odds: PLAN.md touched at verify" ask
built; echo more >> COUNT.jsonl
place "at odds: COUNT.jsonl touched at verify" ask
passing; echo more >> src.txt
place "at odds: a file touched after the pass" ask
built; for i in 1 2 3 4 5 6; do echo $i > extra$i; done; place "at odds: six new files" ask
has "the reason names five of them" "$(printf '%s\n' "$out" | grep '^why: ')" "extra5, ..."
started; echo more >> src.txt
place "at odds: a source file touched during plan" ask
started; plan;              place "a plan written during plan is not at odds" plan
built; commit "by hand";    place "at odds: a commit nobody recorded" ask
passing; echo more >> src.txt; commit
place "at odds: a commit that is not what passed" ask
passing; commit; git commit -q --allow-empty -m "step 07: more"
place "at odds: two commits after the pass" ask
passing; commit "step 07: parked: four failed rounds"
place "at odds: a parking commit with the tree that passed" ask
passing; commit; echo more >> src.txt
place "at odds: the commit of what passed, then a change" ask
new; must start 07 full; must at pr
place "at odds: pr with nothing committed" ask
planned; commit; must at pr; echo more >> src.txt
place "at odds: a change after the commit" ask
built; git branch -q -D build
place "at odds: no integration branch" ask
new; git branch -q -D build; place "no record and no integration branch" ask
built
python3 -c 'import json,sys
r = json.load(open(sys.argv[1])); r["tree"] = "1" * 40; json.dump(r, open(sys.argv[1], "w"))' $P
place "at odds: a recorded tree that is gone" ask
built; git checkout -q build; git stash -q -u; git checkout -q build; git branch -q -D step-07-export
place "at odds: the recorded branch is gone" ask
why "the reason says it is gone" "is gone"
built; printf 'x' > locked; chmod 000 locked
if [ "$(id -u)" != 0 ]; then place "at odds: a file git cannot read" ask; fi
chmod 644 locked

# Work that is gone.
gone() { place "$1" ask; why "$1: it names git stash list" 'git stash list'; }
built; git stash -q -u;          gone "verify after a stash, on the branch"
git checkout -q build;           gone "verify after a stash, seen from build"
git checkout -q step-07-export; git stash pop -q
place "and back to its place once popped" verify
built; git checkout -q src.txt; rm new.txt
gone "verify with only the plan left"
passing; books; git checkout -q src.txt; rm new.txt
gone "passed with only the plan, the row and the line left"
failed; git stash -q -u;         gone "build after a failed round, the work gone"
git stash pop -q;                place "popped, build again" build
failed; git checkout -q src.txt; rm new.txt
gone "build after a failed round, only the plan left"
failed; must at plan; git checkout -q src.txt; rm new.txt
gone "plan after a failed round, the work gone"
planned; rm steps/07-export.md;  gone "build with the recorded plan gone"
started; plan; must at plan; rm steps/07-export.md
gone "plan with the recorded plan gone"
old_plan; must start 07 full; echo "the new plan" >> steps/07-old.md; must at build
git checkout -q steps/07-old.md; gone "build with the plan gone and an older one there"
old_plan; must start 07 full; echo "the new plan" >> steps/07-old.md; must at plan
git checkout -q steps/07-old.md; gone "plan with the plan gone and an older one there"

# Rows of the two tables that a change in one condition would break.
built; mkdir -p steps; echo other > steps/08-other.md
place "another step's plan added after verify" ask
started; echo more >> PLAN.md; place "PLAN.md changed during plan" ask
why "the reason says when, and the path" "during planning: PLAN.md"
started; echo more >> COUNT.jsonl; place "COUNT.jsonl changed during plan" ask
passing; commit; echo more >> PLAN.md
place "PLAN.md edited after the commit of what passed" ask
why "the reason says the branch moved" "not at the recorded commit"
planned; must at passed; commit
place "a commit after passed with only a plan" ask
passing; git add -A; t="$(git write-tree)"
o="$(git commit-tree -m other "HEAD^{tree}")"
git reset -q "$(git commit-tree -p HEAD -p "$o" -m "step 07: Export" "$t")"
place "a merge commit of what passed" ask
planned; commit; must at pr; must at build
place "a red CI run: build, on a clean branch with its commit" build
echo more >> steps/07-export.md; must at verify
place "then only the plan is edited, at verify" build
must at passed;             place "and at passed" build
planned; commit; must at pr; echo more >> src.txt; p resume
why "the reason says the tree changed, and where" "the tree has changed: src.txt"
new; must start 07 full; must at pr; p resume
why "the reason says there is no commit" "no commit of its own"
new; must start 07 lite; work; must at verify
place "a lite step with built work and no plan" verify
must at build;              place "a lite step at build with built work and no plan" build
new; must start 07 trivial; work; must at verify
place "a trivial step with built work and no plan" verify
started; work; must at build
place "a full step at build with built work and no plan" ask
failed; git checkout -q src.txt
place "a file undone during a build is not at odds" build
built; echo x > "$(printf 'a\nplace: pr \303\251')"
place "a file name with a newline and a letter outside ASCII" ask
has "the reason shows the name escaped" "$out" 'a\nplace: pr \xe9'
same "and the reason stays one line" "$(printf '%s\n' "$out" | sed -n '3p' | cut -c1-8)" "record: "
mkdir -p "$T/plain"; cd "$T/plain" || exit 1
p resume; same "outside a repository: ask, exit 0" "$status $(printf '%s\n' "$out" | head -n 1)" "0 place: ask"
p clear; same "outside a repository a command records nothing" "$status ${err%%:*}" "1 step-loop progress"
new; git checkout -q -b step-07a-next; plan; mv steps/07-export.md steps/07a-next.md
must start 07a full; must at build
place "a step with a letter" build
must_say "a" stop decision
case $out in 07a-[0-9]*Z) pass "a stop's id has the letter" ;; *) bad "stop id: $out" ;; esac

# ---- what each command records ----
# moved: a commit and a change that no record has seen yet
moved() { echo "$1" >> src.txt; git commit -qam "$1"; echo "$1 again" >> src.txt; }
noted() { # noted <label>: the record has HEAD and the tree as they are
  same "$1 records head and tree" "$(field 'r["head"] + " " + r["tree"]')" "$(git rev-parse HEAD) $(snap)"
}
new; moved one; must start 07 full; noted start
same "start writes a whole record" \
  "$(field '[r[k] for k in ("v","step","branch","tier","escalated","at","rounds","stops")]')" \
  "[1, '07', 'step-07-export', 'full', None, 'plan', [], []]"
case $(field 'r["started"]') in 20??-??-??T??:??:??Z) pass "and the start time" ;; *) bad "started" ;; esac
for stage in build verify passed pr plan; do
  moved "$stage"; must at "$stage"; noted "at $stage"
  same "at $stage sets the stage" "$(field 'r["at"]')" "$stage"
done
must at build
for kind in full lite recheck; do
  moved "$kind"; must round "$kind"; noted "round $kind"
  same "round $kind sets stage verify and adds an open round" \
    "$(field '[r["at"], r["rounds"][-1]["kind"], r["rounds"][-1]["verdict"], r["rounds"][-1]["blocking"], r["rounds"][-1]["tree"] == r["tree"]]')" \
    "['verify', '$kind', None, None, True]"
  t="$(field 'r["tree"]')"
  moved "after $kind"
  if [ "$kind" = lite ]; then
    must verdict PASS
    same "verdict PASS sets stage passed, no findings" \
      "$(field '[r["at"], r["rounds"][-1]["verdict"], r["rounds"][-1]["blocking"]]')" "['passed', 'PASS', None]"
  else
    must_say "f" verdict FAIL
    same "verdict FAIL sets stage build" "$(field 'r["at"]')" build
  fi
  noted "verdict after $kind"
  same "the round keeps the tree it went out with" "$(field 'r["rounds"][-1]["tree"]')" "$t"
  must at build
done
must round full
kept_fields="$(field 'r["head"] + r["tree"] + r["at"]')"
git add -A; git commit -qm more; git checkout -q build; echo x > elsewhere
must_say "needed" stop operator; sid="$out"
same "stop keeps reason and text, not sent" \
  "$(field '[r["stops"][-1][k] for k in ("reason","text","sent","answer")]')" "['operator', 'needed', False, None]"
must sent "$sid"
must_say "go" answer "$sid"
same "an answer without ids has none" \
  "$(field '[r["stops"][-1]["answer"][k] for k in ("words","message","turn")]')" "['go', None, None]"
case $(field 'r["stops"][-1]["answer"]["time"]') in 20??-??-??T??:??:??Z) pass "and a time" ;; *) bad "time" ;; esac
must_say "needed" stop other; sid="$out"
must_say "go" answer "$sid" --message m9
same "a message without a turn" \
  "$(field '[r["stops"][-1]["answer"][k] for k in ("message","turn")]')" "['m9', None]"
same "stop, sent and answer leave head, tree and stage alone" \
  "$(field 'r["head"] + r["tree"] + r["at"]')" "$kept_fields"
for c in "at build" "round full" "verdict PASS"; do
  refused "$c needs the step's branch, open round or not" $c
done
rm elsewhere; git checkout -q step-07-export
printf 'bad \377 byte \303\251' > "$T/bytes"
python3 "$script" verdict FAIL < "$T/bytes" > /dev/null 2>&1
same "findings that are not UTF-8 are recorded" "$? $(field 'ascii(r["rounds"][-1]["blocking"])')" "0 'bad \ufffd byte \xe9'"
python3 "$script" stop decision < "$T/bytes" > "$T/out" 2>&1
same "so is a stop's text" "$? $(field 'ascii(r["stops"][-1]["text"])')" "0 'bad \ufffd byte \xe9'"
python3 "$script" answer "$(cat "$T/out")" < "$T/bytes" > /dev/null 2>&1
same "and an answer" "$? $(field 'ascii(r["stops"][-1]["answer"]["words"])')" "0 'bad \ufffd byte \xe9'"
same "the file is ASCII" "$(LC_ALL=C tr -d '\000-\177' < $P | wc -c | tr -d ' ')" 0

# A write that fails leaves the file and no neighbour. With no file size allowed, the
# neighbour is made and cannot be filled.
must_say "a" stop decision; sid="$out"
before="$(file)"
out="$( (ulimit -f 0; python3 "$script" sent "$sid" 2>&1) )"; status=$?
same "a failed write" "$status ${out%%:*} $([ -e $P.tmp ] && echo neighbour)" "1 step-loop progress "
same "leaves the file as it was" "$(file)" "$before"
ln $P "$T/old-record"; echo junk > $P.tmp; must sent "$sid"
same "a write puts a new file in place and leaves the old one whole" "$(cat "$T/old-record")" "$before"
[ ! -e $P.tmp ] && pass "a neighbour left by a killed run is replaced" || bad "the neighbour stays"

# ---- 4. stops and answers ----
built
refused_in "a stop needs a text" "" stop decision
refused_in "white space is no text for a stop" "
 " stop decision
must_say "needed: A or B" stop decision; id="$out"
case $id in 07-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) pass "a stop's id" ;;
  *) bad "a stop's id: $id" ;; esac
p resume;                   has "an open stop is listed" "$out" "open stop: $id (decision), not sent"
must sent "$id"; p resume;  has "then as sent" "$out" "open stop: $id (decision), sent"
ids="$id"
for i in 1 2 3; do must_say "another" stop ci_red; ids="$ids $out"; done
same "stops in one second have their own ids" "$(printf '%s\n' $ids | sort -u | wc -l | tr -d ' ')" 4
same "each of the same form" "$(printf '%s\n' $ids | grep -cE '^07-[0-9]{8}T[0-9]{6}Z$')" 4
before="$(file)"; say B answer "$id" --turn t1
same "--turn alone is refused" "$status $(file)" "2 $before"
must_say 'B, `do` it for $5 – "yes" é' answer "$id" --message m1 --turn t1
got="$(python3 -c 'import json,sys
a = [s for s in json.load(open(sys.argv[1]))["stops"] if s["id"] == sys.argv[2]][0]["answer"]
print(a["words"], a["message"], a["turn"], sep="|")' $P "$id")"
same "an answer keeps the words and both ids" "$got" 'B, `do` it for $5 – "yes" é|m1|t1'
p resume
case $out in *"open stop: $id "*) bad "an answered stop is still listed" ;; *) pass "an answered stop is not listed" ;; esac
same "the other three are" "$(printf '%s\n' "$out" | grep -c '^open stop:')" 3
refused_in "a second answer, under new ids, is refused" "A instead" answer "$id" --message m2 --turn t2
refused_in "and without ids" "A instead" answer "$id"
refused_in "an answer for an unknown id" B answer 07-20000101T000000Z
refused_in "white space is no answer" " " answer "${ids##* }"
refused "sent for an unknown id" sent 07-20000101T000000Z
refused "sent for an answered stop" sent "$id"

# Usage: exit 2, nothing written.
usage() { local label="$1" before; shift; before="$(file)"; say words "$@"
          same "usage: $label" "$status $(file)" "2 $before"; }
usage "nothing"
usage "an unknown command" go
usage "an unknown stage" at review
usage "a word that is not full" at build lite
usage "an unknown kind" round review
usage "an unknown verdict" verdict MAYBE
usage "an unknown tier" start 07 huge
usage "an unknown reason" stop nonsense
usage "an unknown option" answer "${ids##* }" --from x
usage "an option without a value" answer "${ids##* }" --message
usage "resume with a word" resume now
usage "start without a tier" start 07
usage "start with a word too many" start 07 full now
usage "clear with a word" clear all
usage "verdict without an outcome" verdict
usage "sent without an id" sent
usage "stop with a word too many" stop decision now

# Refusals of their own.
built
refused "start over a record" start 07 full
refused "start over a record, another tier" start 07 lite
refused "a verdict with no round" verdict PASS
must round full
refused_in "verdict FAIL needs a BLOCKING list" "" verdict FAIL
refused_in "and white space is none" "  " verdict FAIL
must verdict PASS
refused "a second verdict for a round" verdict PASS
refused_in "nor a FAIL after it" findings verdict FAIL
git checkout -q -b step-08-next
for c in "at build" "round full"; do
  refused "$c on another branch" $c
done
git checkout -q build; refused "at on build" at build
git checkout -q --detach; refused "at with a detached HEAD" at build
new; refused "start for another step's number" start 08 full
git checkout -q build;      refused "start on build" start 07 full
new; refused "at without a record" at build

# ---- 5. git status, fp and the index stay as they are ----
new
echo staged >> src.txt; git add src.txt; echo unstaged >> src.txt; echo u > untracked.txt; plan
tree() { GIT_OPTIONAL_LOCKS=0 git status --porcelain -uall; GIT_OPTIONAL_LOCKS=0 fp; }
index() { git hash-object --no-filters .git/index; }
# A tracked file with an unchanged content and another time makes git want to write the
# index. The time is years from the one the index has, however coarse the file system's.
year=2000
stale() { year=$((year+1)); touch -t ${year}01010000 PLAN.md; }
quiet() { # quiet <stdin> <args>: the command works and leaves tree, fp and index alone
  local t i t2 i2; t="$(tree)"; stale; i="$(index)"
  say "$@"; i2="$(index)"; t2="$(tree)"; shift
  if [ "$status" = 0 ] && [ "$t2" = "$t" ] && [ "$i2" = "$i" ]; then pass "$* leaves git alone"
  else bad "$* leaves git alone (exit $status; $err)"; fi
}
case "$(tree)" in *unknown) bad "the fingerprint is unknown" ;; esac
stale; i="$(index)"; git status > /dev/null
[ "$(index)" != "$i" ] && pass "the set-up makes a plain git status write the index" \
  || bad "the set-up does not reach the index"
quiet "" resume
quiet "" start 07 full
quiet "" resume
quiet "" at build
quiet "" at verify
quiet "" round full
quiet "a finding" verdict FAIL
quiet "" round recheck
quiet "" verdict PASS
quiet "text" stop decision
sid="$out"
quiet "" sent "$sid"
quiet "B" answer "$sid"
quiet "" at pr full
quiet "" resume
quiet "" clear
quiet "" resume
quiet "text" stop other --step 07
kid="$out"
quiet "" sent "$kid"
quiet "text" stop other --step 07
quiet "" drop "$out"
quiet "" start 07 full
quiet "text" stop decision
quiet "" park
quiet "B" answer "$kid"
quiet "" resume
new; quiet "" resume
git checkout -q build; quiet "" resume
git checkout -q --detach; quiet "" resume
planned; commit; git checkout -q build; quiet "" resume
echo x > u; quiet "" resume
[ ! -e $P.tmp ] && pass "no temporary file is left" || bad "a temporary file is left"

new; : > .gitignore; commit "no ignore"
refused "start where the directory is not ignored" start 07 full
[ ! -e .step-decisions ] && pass "and nothing is created" || bad "something was created"
new; echo "$P" > .gitignore; commit "only the file is ignored"
refused "start where the temporary neighbour is not ignored" start 07 full
[ ! -e .step-decisions ] && pass "nothing is created then either" || bad "something was created"
started; : > .gitignore
refused "a later command where it is no longer ignored" at build

# ---- 6. the round cap ----
new
rounds_file=.git/step-loop/rounds
hash_rounds() { if [ -e $rounds_file ]; then git hash-object --no-filters $rounds_file; ls -A .git/step-loop; else echo none; fi; }
kept() { # kept <stdin> <args>: the command leaves the hook's record alone
  local h; h="$(hash_rounds)"; say "$@"; shift
  [ "$status" = 0 ] && [ "$(hash_rounds)" = "$h" ] || bad "$* leaves the hook's rounds alone (exit $status; $err)"
}
hook() { printf '{"tool_input":{"subagent_type":"step-loop:verifier"}}' | bash "$cap" > /dev/null 2>&1; hooked=$?; }
kept "" start 07 full
plan; work
got=""
for i in 1 2 3 4; do
  kept "" round full
  hook; got="$got$hooked"
  [ "$(hash_rounds)" != none ] || bad "the hook recorded nothing"
  kept "finding $i" verdict FAIL
  kept "" at plan
  kept "" at build
  kept "" at verify
  kept "" resume
  kept "stopped" stop decision; sid="$out"
  kept "" sent "$sid"
  kept "go" answer "$sid"
  kept "" park
  kept "stopped" stop decision --step 07
  kept "" drop "$out"
  kept "" clear
  kept "" start 07 full
done
same "four rounds run" "$got" 0000
kept "" at verify
h="$(hash_rounds)"
place "a restart finds the step" verify
same "resume leaves the hook's rounds alone" "$(hash_rounds)" "$h"
hook; same "and the fifth verifier is refused" "$hooked" 2
if [ "$(id -u)" != 0 ]; then
  chmod 000 .git/step-loop
  place "resume does not need the hook's directory" verify
  must at build
  chmod 755 .git/step-loop
fi

# ---- 9. the record is enough to go on ----
built; must round recheck
findings='1. `src.txt` costs $5 and $(HOME)
2. a "quoted" word, a \backslash and an é'
must_say "$findings" verdict FAIL
p resume
got="$(printf '%s\n' "$out" | sed -n '/^record: /,$p' | sed 's/^record: //' | python3 -c 'import json,sys
r = json.load(sys.stdin)["rounds"][-1]
sys.stdout.buffer.write((r["kind"] + "|" + r["verdict"] + "|" + r["tree"] + "|" + r["blocking"]).encode("utf-8"))')"
git add -A; t="$(git write-tree)"; git reset -q
same "resume prints the failed round: kind, tree and the whole findings" "$got" "recheck|FAIL|$t|$findings"

# ---- 10. escalation ----
tier() { python3 -c 'import json,sys
r = json.load(open(sys.argv[1])); print(r["tier"], r["escalated"], r["at"])' $P; }
new; must start 07 lite; must at plan full
same "at plan full moves a lite step up" "$(tier)" "full lite plan"
must at plan full;          same "again, it stays lite" "$(tier)" "full lite plan"
new; must start 07 trivial; must at verify full
same "a trivial step too" "$(tier)" "full trivial verify"
started; must at build full; same "a full step stays as it was" "$(tier)" "full None build"

# ---- 11. importing count.py writes nothing into the plugin ----
mkdir "$T/plugin"; cp "$here/scripts/progress.py" "$here/scripts/count.py" "$T/plugin/"
new
python3 "$T/plugin/progress.py" start 07 full > /dev/null 2>&1; same "the copy runs" "$?" 0
python3 "$T/plugin/progress.py" resume > /dev/null 2>&1
same "no __pycache__ beside the script" "$(ls -A "$T/plugin" | tr '\n' ' ')" "count.py progress.py "

# ---- 12. where the file is ----
built; mkdir -p "sub dir"; cd "sub dir" || exit 1
p resume; same "from a subdirectory" "$(printf '%s\n' "$out" | head -n 1)" "place: verify"
must at build; cd "$R" || exit 1
same "and it writes the same file" "$(tier)" "full None build"
[ ! -e "sub dir/.step-decisions" ] && pass "nothing under the subdirectory" || bad "a second file"
setting() { # setting <STEP-LOOP.md line> <directory>
  new; git checkout -q build
  printf -- '---\n%b\nintegration_branch: "build"  # here\n---\n' "$1" > STEP-LOOP.md
  echo "$2/" >> .gitignore; commit settings; git checkout -q step-07-export; git merge -q --ff-only build
  must start 07 full
  [ -f "$2/progress.json" ] && pass "the file is in $2 for $1" || bad "no $2/progress.json for $1"
  place "and resume finds it there: $1" plan
  [ ! -e .step-decisions ] && pass "not in the default place: $1" || bad "the default place was used: $1"
}
setting 'unattended_log: plain' plain
setting 'unattended_log: notes/log/  # here' notes/log
setting 'unattended_log: "quoted dir"  # here' 'quoted dir'
setting "unattended_log: 'single/'\r" single
setting 'unattended_log: first/\nunattended_log: second/' first
new; git rm -q STEP-LOOP.md; commit "no settings"; must start 07 full
[ -f $P ] && pass "without STEP-LOOP.md the file is in the default place" || bad "no default place"

# ---- 7. a stop without a record has an id ----
K=.step-decisions/stops.json
kfile() { if [ -L $K ]; then echo "link $(readlink $K)"; elif [ -f $K ]; then cat $K; else echo none; fi; }
# kfield <python expression on the list k of kept stops>
kfield() { python3 -c 'import json,sys
k = json.load(open(sys.argv[1]))["stops"]; print(eval(sys.argv[2]))' $K "$1"; }
open_lines() { printf '%s\n' "$out" | grep -F "open stop: $1 " | wc -l | tr -d ' '; }
hasnt() { case $2 in *"$3"*) bad "$1 ('$3' in: $2)" ;; *) pass "$1" ;; esac; }
# refused_both <label> <stdin> <args>: refused, and the file of kept stops is as it was
refused_both() { local label="$1" k; k="$(kfile)"; refused_in "$@"; same "$label: the kept stops stay" "$(kfile)" "$k"; }

for where in "on build" "on the step's branch" "with a damaged record"; do
  new
  case $where in
    "on build") git checkout -q build ;;
    with*) mkdir .step-decisions; echo junk > $P ;;
  esac
  must_say "needed: A or B" stop other --step 07; a="$out"
  must_say "more" stop decision --step 07; b="$out"
  case $a in 07-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) pass "$where: a kept stop's id" ;;
    *) bad "$where: a kept stop's id: $a" ;; esac
  [ "$a" != "$b" ] && pass "$where: two in one second differ" || bad "$where: one id for two stops"
  must sent "$a"
  must_say "A, please" answer "$a" --message m1 --turn t1
  same "$where: sent, the words and both ids are kept" \
    "$(kfield '[k[0]["sent"], k[0]["answer"]["words"], k[0]["answer"]["message"], k[0]["answer"]["turn"]]')" \
    "[True, 'A, please', 'm1', 't1']"
  refused_both "$where: a second answer" "B" answer "$a" --message m2
  refused_both "$where: an unknown id" "B" answer 07-20000101T000000Z
  case $where in with*) has "$where: the refusal names the damage" "$err" "damaged" ;; esac
  p resume
  has "$where: resume lists it as kept" "$out" "open stop: $b (decision), not sent, kept"
  same "$where: the answered one is not open" "$(open_lines "$a")" 0
  has "$where: resume prints the kept stops with their text" \
    "$(printf '%s\n' "$out" | grep '^kept stops: ')" '"text": "needed: A or B"'
done
started
refused_both "a stop beside a record of that step" "t" stop other --step 07
[ ! -e $K ] && pass "and no file of kept stops is made" || bad "a file was made"
must_say "t" stop other --step 08; same "beside another step's record it is kept" "$(kfield 'len(k)')" 1
new; refused_both "a stop without --step and without a record" "t" stop other
usage "stop with a wrong option" stop other --stop 07
usage "--step without a number" stop other --step
usage "--step with what is no number" stop other --step x7
usage "--step with a word too many" stop other --step 07 now
[ ! -e $K ] && pass "usage writes no kept stop" || bad "a file was made"

# ---- 8. a parked step's stops last ----
started
must_say "A" stop decision; a="$out"; must_say "yes" answer "$a" --message m1
must_say "B" stop ci_red; b="$out"
git checkout -q build
p park; same "park works from build" "$status" 0
[ ! -e $P ] && pass "the record is gone" || bad "the record stays"
place "then no step is in progress, whatever is kept" none
has "the open stop is listed" "$out" "open stop: $b (ci_red), not sent, kept"
same "the answered one is not listed as open" "$(open_lines "$a")" 0
same "both stops are kept" "$(kfield 'sorted(x["id"] for x in k) == sorted(["'"$a"'", "'"$b"'"])')" True
has "resume prints both" "$(printf '%s\n' "$out" | grep '^kept stops: ')" "$a"
must_say "ok" answer "$b"; same "answer works on a parked step's stop" "$(kfield '[x["answer"]["words"] for x in k]')" "['yes', 'ok']"
started; p park
same "park without stops" "$status $([ -e $K ] && echo made) $([ -e $P ] && echo record)" "0  "
new; refused "park without a record" park
new; mkdir .step-decisions; echo junk > $P; refused "park with a damaged record" park
new; printf '%s\n' "$P" "$P.tmp" > .gitignore; commit "only the record is ignored"
must start 07 full; must_say "a" stop decision
refused "park where the kept stops would not be ignored" park
[ -f $P ] && [ ! -e $K ] && pass "the record stays, and nothing else is made" || bad "the record went"
started; must_say "a" stop decision; must_say "b" stop other --step 08; b="$out"
must clear
same "clear drops the record's stops and leaves kept ones" \
  "$([ -e $P ] && echo record) $(kfield '[x["id"] for x in k]')" " ['$b']"

# ---- 13. start takes a step's kept stops along; drop ----
new
must_say "a" stop other --step 07; a="$out"
must_say "b" stop decision --step 07; b="$out"; must_say "yes" answer "$b"
must_say "c" stop other --step 07a; c="$out"
p start 07 full
same "start with kept stops" "$status" 0
has "it prints the open one" "$out" "open stop: $a (other), not sent"
same "it prints only that one" "$(printf '%s\n' "$out" | grep -c '^open stop:')" 1
same "its step's stops are in the record, open and answered" "$(field '[s["id"] for s in r["stops"]]')" "['$a', '$b']"
same "another step's stay kept" "$(kfield '[x["id"] for x in k]')" "['$c']"
new
must_say "a" stop other --step 08; a="$out"
must_say "b" stop other --step 08; b="$out"; must_say "yes" answer "$b"
must start 07 full; must_say "r" stop decision; r="$out"
must drop "$a"
same "drop removes an open kept stop" "$(kfield '[x["id"] for x in k]')" "['$b']"
refused_both "drop of an unknown id" "" drop 08-20000101T000000Z
refused_both "drop of the record's stop" "" drop "$r"
has "the reason says it is in the record" "$err" "in the record"
refused_both "drop of an answered stop" "" drop "$b"
new; must_say "a" stop other --step 08; a="$out"; echo junk > $P
must drop "$a"
same "drop works beside a damaged record" "$(kfield 'len(k)') $(cat $P)" "0 junk"

# ---- 14. a damaged file of kept stops, and one id in both files ----
new; must_say "a" stop other --step 07; must_say "b" stop other --step 07
cp $K "$T/kept.json"
bad_kept() { # bad_kept <label>: on a clean build, with $K as it is now
  git checkout -q build
  place "damaged kept stops: $1" ask
  why "it names the file: $1" "stops.json"
  why "and says damaged: $1" "damaged"
  case $out in *"
kept stops: "*|*"
open stop: "*) bad "a damaged file is listed: $1" ;; esac
}
for content in "" '{"v": 1, "stops": [' '[]'; do
  new; mkdir .step-decisions; printf '%s' "$content" > $K; bad_kept "'$content'"
done
for change in 'r["v"] = 2' 'r["extra"] = 1' 'r["stops"] = {}' 'del r["stops"][0]["sent"]' \
    'r["stops"][0]["extra"] = 1' 'r["stops"][1]["id"] = r["stops"][0]["id"]' \
    'r["stops"][0]["id"] = "now"'; do
  new; mkdir .step-decisions
  python3 -c 'import json,sys
r = json.load(open(sys.argv[1])); exec(sys.argv[3]); json.dump(r, open(sys.argv[2], "w"))' "$T/kept.json" $K "$change"
  bad_kept "$change"
done
new; mkdir .step-decisions; cp "$T/kept.json" saved.json; ln -s ../saved.json $K; git add saved.json
git commit -qm kept; git checkout -q build; git merge -q --ff-only step-07-export; bad_kept "a symlink"
started; must_say "r" stop decision; r="$out"; echo junk > $K
place "damaged kept stops beside a record" ask
why "it names the file beside a record" "stops.json"
has "the record is still printed" "$out" "record: "
must sent "$r"; same "a record's stop can still be marked sent" "$(field 'r["stops"][0]["sent"]')" True
new; mkdir .step-decisions; echo junk > $K
refused_both "start with damaged kept stops" "" start 07 full

new; printf '%s\n' "$K" "$K.tmp" > .gitignore; commit "only the kept stops are ignored"
must_say "a" stop other --step 07; a="$out"
refused_both "start where the record would not be ignored" "" start 07 full
p resume; same "and the kept stop is still there" "$(open_lines "$a")" 1

started; must_say "a" stop decision; a="$out"; cp $P "$T/before-park.json"
must park; cp "$T/before-park.json" $P
p resume
same "one id in both files is listed once" "$(open_lines "$a")" 1
hasnt "and not as kept" "$out" "kept"
must_say "yes" answer "$a"
same "the answer goes to the record" \
  "$(field 'r["stops"][0]["answer"]["words"]') $(kfield 'k[0]["answer"]')" "yes None"
refused_both "the record's answer counts" "no" answer "$a"
p resume; same "so nothing is open" "$(printf '%s\n' "$out" | grep -c '^open stop:')" 0
must park
same "after park there is one, answered" "$(kfield '[(x["id"], x["answer"]["words"]) for x in k]')" "[('$a', 'yes')]"

# ---- 15. parked work never gives pr ----
own_work() { plan; work; }
park_commit() { commit "step 07: parked: a host action"; }
alone()  { new; own_work; park_commit; }
on_top() { new; own_work; commit; echo more >> src.txt; park_commit; }
merged() { alone; git checkout -q build; echo other > other.txt; commit "step 08: Other"
           git checkout -q step-07-export
           git merge -q --no-ff -m "step 07: parked: build brought in" build; }
only_plan() { new; plan; park_commit; }
for shape in alone on_top merged only_plan; do
  "$shape"
  case $shape in only_plan) v=build ;; *) v=verify ;; esac
  must start 07 full; place "parked, $shape, at plan" plan
  must at build;      place "parked, $shape, at build" build
  must at verify;     place "parked, $shape, at verify" "$v"
  must at passed;     place "parked, $shape, at passed" "$v"
  must at pr;         place "parked, $shape, at pr" ask
  why "parked, $shape: the reason names the parking commit" "parking commit"
  echo again >> src.txt
  must at verify;     place "parked, $shape, then a change" verify
  must at passed; commit
  place "parked, $shape, passed and committed" pr
  must at pr;         place "parked, $shape, recorded as committed" pr
done
# What passed may be what is under the parking commit, with nothing left to change.
alone; must start 07 full; must at passed; books; commit
place "parked work that passed as it is, then committed" pr
new; own_work; commit; must start 07 full; must at verify
place "without a parking commit, built work that is committed is not built again" pr
must at passed; place "nor at passed" pr


# ---- 16. an outside review ----
hasnt() { case $2 in *"$3"*) bad "$1 ('$3' in: $2)" ;; *) pass "$1" ;; esac; }
# refused_why <label> <reason> <stdin> <args...>: refused, for that reason
refused_why() {
  local label="$1" reason="$2"; shift 2
  refused_in "$label" "$@"
  has "$label: the reason" "$err" "$reason"
}
atpr() { passing; books; commit; must at pr; }
TIME='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
entry() { field '[r["review"][k] for k in ("commit","asked","reminded")] if "review" in r else None'; }

started; same "start writes no entry" "$(field '"review" in r')" False
atpr; refused_why "reminded before anything was asked" "no review was asked for" "" review reminded
kept_fields="$(field '[r["head"], r["tree"], r["at"], r["rounds"]]')"
must review asked; asked="$out"
grep -qE "$TIME" <<< "$asked" && pass "review asked prints the time" || bad "review asked printed: $asked"
same "review asked notes the commit and the time" "$(entry)" "['$(git rev-parse HEAD)', '$asked', None]"
p resume; has "resume prints the entry" "$out" "\"asked\": \"$asked\""
place "and the place stays pr" pr
edit_record $P 'r["review"]["asked"] = "2026-01-01T00:00:00Z"'
must review reminded; reminded="$out"
grep -qE "$TIME" <<< "$reminded" && pass "review reminded prints the time" || bad "reminded printed: $reminded"
same "review reminded notes it and keeps the rest" "$(entry)" \
  "['$(git rev-parse HEAD)', '2026-01-01T00:00:00Z', '$reminded']"
p resume; has "resume prints the reminder" "$out" "\"reminded\": \"$reminded\""
same "neither changes head, tree, stage or rounds" "$(field '[r["head"], r["tree"], r["at"], r["rounds"]]')" "$kept_fields"
must review asked; same "asked again starts over" "$(field 'r["review"]["reminded"]')" None
must at pr; same "the entry stays where HEAD is the same" "$(field '"review" in r')" True
commit "a further commit"; must at pr
same "the entry goes with a new commit" "$(entry)" None

for what in asked reminded failed; do
  atpr; must review asked; must at passed
  refused_why "review $what off pr" "the record is not at pr" "f" review $what
  atpr; must review asked; git checkout -q build
  refused_why "review $what from another branch" "is not checked out" "f" review $what
  atpr; must review asked; commit "moved on"
  refused_why "review $what where HEAD moved" "HEAD is not the recorded commit" "f" review $what
done
atpr
for words in "review" "review approved" "review asked x" "round review"; do
  before="$(file)"; say f $words; same "usage: $words" "$status $(file)" "2 $before"
done

atpr; refused_why "a failed review needs findings" "no findings" "" review failed
refused_why "white space is no findings" "no findings" "
 " review failed
must review asked
findings='1. `src.txt` costs $5 and $(HOME)
2. a "quoted" word'
must_say "$findings" review failed
same "a failed review prints nothing" "$out" ""
same "it adds a review round, at build, without the entry" \
  "$(field '[r["at"], r["rounds"][-1]["kind"], r["rounds"][-1]["verdict"], r["rounds"][-1]["tree"], "review" in r, len(r["rounds"])]')" \
  "['build', 'review', 'FAIL', '$(git rev-parse 'HEAD^{tree}')', False, 2]"
same "with the findings whole" "$(field 'r["rounds"][-1]["blocking"]')" "$findings"
place "after a failed review: build" build
has "resume prints the findings" "$out" "a \\\"quoted\\\" word"
refused_why "a second failed" "the record is not at pr" "again" review failed
for kind in recheck lite; do
  refused_why "a $kind after a failed review" "after a failed review is a full one" "" round $kind
done
must at verify; place "nothing changed since a failed review, at verify" verify
why "and that is the reason" "nothing changed since a failed review"
must at passed; place "nothing changed since a failed review, at passed" verify
must round full; must verdict PASS
place "nothing changed since a failed review, after the full round" verify
git checkout -q build; place "and so from another branch" verify
git checkout -q step-07-export
work; must at verify; place "with a fix in the tree: verify" verify
why "as uncommitted work" "not committed"
commit; must at pr; place "the fix committed" pr
must at verify; place "a commit after the failed review: nothing to verify" pr
atpr; must_say f review failed; echo more >> steps/07-export.md; must at verify
p resume; hasnt "a changed tree is no 'nothing changed'" "$out" "nothing changed since a failed review"
atpr; must at build; must at verify
place "without a failed review nothing is verified again" pr
atpr; edit_record $P 'r["rounds"] = []'
must_say f review failed; same "a step without a round" "$(field '[x["kind"] for x in r["rounds"]]')" "['review']"
must round full; same "and a full one follows" "$(field '[x["kind"] for x in r["rounds"]]')" "['review', 'full']"
failed; commit; must at pr
refused_why "a failed review after a failed round" "the last round is not a PASS" "f" review failed

# Damaged forms of the entry and of a review round.
atpr; must_say f review failed; must round full; cp $P "$T/rev.json"
place "the record that the next ones are made from" verify
bad_review() { # bad_review <label> <python that changes the record r>
  edit_record "$T/rev.json" "$2"; place "damaged: $1" ask; why "damaged is the reason: $1" "damaged"
}
E='r["review"] = {"commit": r["head"], "asked": "2026-01-01T00:00:00Z", "reminded": None}'
edit_record "$T/rev.json" "$E"; place "an entry in its right form" verify
bad_review "an entry that is no object" 'r["review"] = "asked"'
bad_review "an entry that is null" 'r["review"] = None'
bad_review "an entry without a key" "$E; del r['review']['reminded']"
bad_review "an entry with a key too many" "$E; r['review']['extra'] = 1"
bad_review "an entry without a commit id" "$E; r['review']['commit'] = 'HEAD'"
bad_review "an entry asked at no time" "$E; r['review']['asked'] = None"
bad_review "an entry reminded at no time" "$E; r['review']['reminded'] = 'later'"
bad_review "a review that passed" 'r["rounds"][1].update(verdict="PASS", blocking=None)'
bad_review "a review without a verdict" 'r["rounds"][1].update(verdict=None, blocking=None)'
bad_review "a review after a FAIL" 'r["rounds"][0].update(verdict="FAIL", blocking="x")'
bad_review "a review after a review" 'r["rounds"].insert(2, dict(r["rounds"][1]))'
bad_review "a recheck after a failed review" 'r["rounds"][2]["kind"] = "recheck"'
bad_review "a lite round after a failed review" 'r["rounds"][2]["kind"] = "lite"'
bad_review "an unknown kind" 'r["rounds"][1]["kind"] = "outside"'

# The new commands leave git alone, and the hook's files too.
atpr; mkdir -p .git/step-loop; echo x > .git/step-loop/rounds; echo y > .git/step-loop/reviews
h="$(cat .git/step-loop/*; ls -A .git/step-loop)"
quiet "" review asked
quiet "" review reminded
quiet "a finding" review failed
same "the review commands leave the hook's files alone" "$(cat .git/step-loop/*; ls -A .git/step-loop)" "$h"

# ---- 17. two commits for a step ----
split() { # a fresh repository with split_commit: true, or with the value given
  new; git checkout -q build
  printf -- '---\nintegration_branch: build\nsplit_commit: %s\n---\n' "${1-true}" > STEP-LOOP.md
  git commit -qam settings; git checkout -q step-07-export; git merge -q --ff-only build
}
spassed() { split "$@"; must start 07 full; plan; must at build; work; must at verify; must round full; must verdict PASS; }
second() { commit "step 07: status and count"; }
firsted() { spassed "$@"; commit; }
paired() { firsted "$@"; books; second; }

spassed; place "split: nothing committed" verify
firsted; place "split: the first of two commits" count
git checkout -q build; place "split: the first of two, from build" count
firsted; books; place "split: one commit, the row and line written" count
firsted; echo done >> PLAN.md; place "split: one commit, only PLAN.md changed" count
firsted; echo x >> src.txt; place "split: one commit, then a source change" ask
firsted; echo x > u; place "split: one commit, then an untracked file" ask
spassed; echo "- mutation" >> steps/07-export.md; echo other >> PLAN.md; commit
place "split: a mutation list and PLAN.md in the first commit" count
paired; place "split: the pair" pr
git checkout -q build; place "split: the pair, from build" pr
git checkout -q step-07-export; must at pr; place "split: the pair, recorded as committed" pr
firsted; echo done >> PLAN.md; second; place "split: a second commit with PLAN.md alone" pr
firsted; echo '{}' >> COUNT.jsonl; second; place "split: a second commit with COUNT.jsonl alone" pr
paired; git checkout -q build; echo x > u; place "split: the pair, an untracked file elsewhere" ask
paired; books; place "split: the pair, then the books changed" ask
firsted; books; echo x >> src.txt; second; place "split: a second commit with a source file" ask
firsted; books; echo x >> steps/07-export.md; second; place "split: a second commit with a plan file" ask
firsted; second; place "split: an empty second commit" ask
paired; commit; place "split: a third commit" ask
paired; books; commit; place "split: a third commit with the books" ask
firsted; books; commit "step 07: parked: a host action"; place "split: a parking commit as the second" ask
spassed; commit "step 07: parked: a host action"; books; second; place "split: a parking commit as the first" ask
spassed; commit "step 07: parked: a host action"; place "split: a parking commit alone" ask
spassed; echo x >> src.txt; commit; books; second; place "split: a first commit that is not what passed" ask
spassed; echo x >> src.txt; commit; place "split: one commit that is not what passed" ask
spassed; git commit -q --allow-empty -m "step 07: before"; commit; books; second
place "split: a commit before the pair" ask
merge_tip() { # merge_tip: HEAD becomes a merge commit with the same tree and first parent
  local o t; t="$(git rev-parse 'HEAD^{tree}')"; o="$(git commit-tree -m other "$t")"
  git reset -q "$(git commit-tree -p 'HEAD^' -p "$o" -m "step 07: merged" "$t")"
}
paired; merge_tip; place "split: a merge commit as the second" ask
firsted; merge_tip; place "split: a merge commit as the only one" ask
firsted; merge_tip; books; second; place "split: a merge commit as the first" ask
# A second pair, after a failed review.
paired; must at pr; must_say "f" review failed; work; must at verify; must round full; must verdict PASS
place "split: the fix, not committed" verify
commit; place "split: the first of the second pair" count
books; second; place "split: the second pair" pr
git checkout -q build; place "split: the second pair, from build" pr
paired; must at pr; must_say "f" review failed; must at verify
place "split: nothing changed since a failed review" verify
why "split: and that is the reason" "nothing changed since a failed review"
paired; commit; git checkout -q build; place "split: a third commit, from build" ask
firsted; books; echo x >> src.txt; second; git checkout -q build
place "split: a second commit with a source file, from build" ask
spassed; git checkout -q build; echo x >> src.txt; place "split: a change on build before the first commit" ask
# A parked step taken up again: its work is under a parking commit, and only the plan changed since.
taken_up() { # taken_up <1 to bring in the integration branch>: parked, taken up, passed
  split; plan; work; commit "step 07: parked: four failed rounds"
  if [ "$1" = 1 ]; then
    git checkout -q build; echo other > other.txt; commit "step 08: Other"; git checkout -q step-07-export
    git merge -q --no-ff -m "step 07: parked: build brought in" build
  fi
  must start 07 full; echo "revised" >> steps/07-export.md
  must at build; must at verify; must round full; must verdict PASS
}
for brought in 1 0; do
  taken_up $brought; place "split: parked and taken up, not committed ($brought)" verify
  commit; place "split: parked and taken up, the first commit ($brought)" count
  books; second; place "split: parked and taken up, the pair ($brought)" pr
  git checkout -q build; place "split: parked and taken up, the pair from build ($brought)" pr
done
# A round without built work, after a failed review: nothing for the script to go by.
nothing_built() { paired; must at pr; must_say "f" review failed; must at verify; must round full; must verdict PASS; }
nothing_built; books; commit; place "split: a PASS without built work, then the books committed" ask
nothing_built; echo "- mutation" >> steps/07-export.md; commit; books; second
place "split: a PASS without built work, then a pair" ask
# Without the setting two commits are one too many, and one is enough.
for value in false "" '"yes"'; do
  paired "$value"; place "two commits, setting off ('$value')" ask
  firsted "$value"; place "one commit, setting off ('$value')" pr
done
passing; commit; books; second; place "two commits, setting off (no key)" ask

[ "$fails" -eq 0 ] && echo "progress: all passed" || { echo "progress: $fails failed"; exit 1; }
