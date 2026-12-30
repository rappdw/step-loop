#!/usr/bin/env bash
# Tests scripts/review.py, which says what the checks of a commit mean for an outside
# review, and the commands of skills/step/REVIEW.md, read from that file. Git, review.py,
# progress.py and round-cap.sh are real; gh is a fake that prints prepared files. Writes
# only to a temp directory, which it removes. Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/scripts/review.py"
progress="$here/scripts/progress.py"
skill="$here/skills/step/REVIEW.md"

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
mkdir "$T/home"
export HOME="$T/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES="$T"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE CLAUDE_PROJECT_DIR XDG_CONFIG_HOME
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted: $3; got: $2)"; fi; }
has()  { case $2 in *"$3"*) pass "$1" ;; *) bad "$1 (no '$3' in: $2)" ;; esac; }

# ---- the fake gh ----
# Each answer is a file in $F: view.json, checks.json, runs.json. view2.json answers the
# second look at the pull request, and view.json.<n> or checks.json.<n> the n-th such call. A file
# that starts with "!" is a failure with the rest as its message; "SLEEP" does not end.
mkdir "$T/bin"
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
F="$FAKE_GH"
echo "$*" >> "$F/calls"
case "$1 $2" in
  "pr view") f=$F/view.json; n=$(grep -c '^pr view' "$F/calls")
             if [ $((n % 2)) = 0 ] && [ -f "$F/view2.json" ]; then f=$F/view2.json; fi
             if [ -f "$F/view.json.$n" ]; then f=$F/view.json.$n; fi ;;
  "pr checks") f=$F/checks.json; n=$(grep -c '^pr checks' "$F/calls")
               if [ -f "$f.$n" ]; then f=$f.$n; fi ;;
  "run list") f=$F/runs.json ;;
  *) echo "fake gh: $*" >&2; exit 9 ;;
esac
c=$(cat "$f")
case $c in
  SLEEP) exec sleep 30 ;;
  '!'*) printf '%s\n' "${c#?}" >&2; exit 1 ;;
esac
printf '%s\n' "$c"
EOF
chmod +x "$T/bin/gh"
export FAKE_GH="$T/gh"
PATH="$T/bin:$PATH"

C=0123456789012345678901234567890123456789
OTHER=9999999999999999999999999999999999999999
CK=outside-review
NEW=2026-01-02T00:00:00Z
OLD=2026-01-01T00:00:00Z

# chk <name> <workflow> <bucket> [startedAt]: a row of `gh pr checks`
chk() {
  local state
  case $3 in pass) state=SUCCESS ;; fail) state=FAILURE ;; pending) state=IN_PROGRESS ;;
    skipping) state=SKIPPED ;; cancel) state=CANCELLED ;; *) state=$3 ;; esac
  printf '{"name":"%s","workflow":"%s","bucket":"%s","state":"%s","link":"https://x.invalid/%s","startedAt":"%s"}' \
    "$1" "$2" "$3" "$state" "$1" "${4:-$OLD}"
}
# status <name> <bucket>: a commit status
status_row() { chk "$1" "" "$2" 0001-01-01T00:00:00Z; }
# wfrun <workflow> <status> <conclusion>: a row of `gh run list`
wfrun() { printf '{"workflowName":"%s","status":"%s","conclusion":"%s","url":"https://x.invalid/run/%s"}' \
  "$1" "$2" "$3" "$1"; }
list() { local IFS=,; printf '[%s]' "$*"; }
checks() { list "$@" > "$FAKE_GH/checks.json"; }
wfruns() { list "$@" > "$FAKE_GH/runs.json"; }
view() { printf '{"state":"%s","headRefOid":"%s"}' "$1" "$2" > "$FAKE_GH/${3:-view}.json"; }
GREEN="$(chk $CK Review pass)"
CI="$(chk build CI pass)"
# fresh: an open pull request at $C, one green CI job and its run, the review check green
fresh() {
  rm -rf "$FAKE_GH"; mkdir "$FAKE_GH"
  view OPEN $C; checks "$CI" "$GREEN"; wfruns "$(wfrun CI completed success)" "$(wfrun Review completed success)"
}

# a repository to stand in: its STEP-LOOP.md says what ci is
repo="$T/repo"; mkdir "$repo"; cd "$repo" || exit 1
git init -q; git config user.email t@example.invalid; git config user.name t; git config commit.gpgsign false

# run <seconds> <command...>: with a limit of this test's own (macOS has no timeout); 124 if reached
run() {
  local limit="$1"; shift
  python3 -c 'import subprocess, sys
try:
    sys.exit(subprocess.run(sys.argv[2:], timeout=float(sys.argv[1])).returncode)
except subprocess.TimeoutExpired:
    sys.exit(124)' "$limit" "$@" > "$T/out" 2> "$T/err" < /dev/null
  status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
  first="$(head -n 1 "$T/out")"; why="$(sed -n 2p "$T/out")"
}
look() { run 60 python3 "$script" o/r 7 $C $CK "$@"; }
# is <label> <first line> <text the why line holds>: of one look, with its exit status
is() {
  look
  local want=1; [ "$2" = green ] && want=0
  if [ "$status" = $want ] && [ "$first" = "$2" ] && [[ $why == "why: "*"$3"* ]] && [ -z "$err" ]; then
    pass "$1"
  else
    bad "$1 (wanted: $2 ... $3; exit $status; got: $out $err)"
  fi
}
calls() { grep -c "^$1" "$FAKE_GH/calls" 2>/dev/null || true; }

# ---- 1. one look ----
fresh; is "green" green "the check $CK is green"
same "one look is four calls" "$(wc -l < "$FAKE_GH/calls" | tr -d ' ')" 4
same "with these arguments" "$(cat "$FAKE_GH/calls")" "pr view 7 -R o/r --json state,headRefOid
pr checks 7 -R o/r --json name,workflow,bucket,state,link,startedAt
run list -R o/r --commit $C --limit 100 --json workflowName,status,conclusion,url
pr view 7 -R o/r --json state,headRefOid"
same "green lists nothing" "$(wc -l < "$T/out" | tr -d ' ')" 2

# error: every way in which gh can fail
for one in view view2 checks runs; do
  fresh; view OPEN $C view2; echo '!HTTP 502: bad gateway' > "$FAKE_GH/$one.json"
  is "gh fails: $one" error "bad gateway"
  for junk in 'not json' '{"a": 1}' 'null' '[1]' '"text"' '[{"name": "x"}]'; do
    fresh; view OPEN $C view2; printf '%s' "$junk" > "$FAKE_GH/$one.json"
    is "unreadable: $one $junk" error "cannot be read"
  done
done
fresh; view OPEN $C; printf '{"state": 1, "headRefOid": "%s"}' $C > "$FAKE_GH/view.json"
is "a number where a text belongs, in the view" error "cannot be read"
fresh; checks "$CI" '{"name":"x","workflow":"w","bucket":1,"state":"s","link":"l","startedAt":"t"}'
is "a number where a text belongs, in a row" error "cannot be read"
fresh; echo '!some other trouble' > "$FAKE_GH/checks.json"; is "no other message means no rows" error "other trouble"
fresh; printf '!bad \303\251 news\nsecond line' > "$FAKE_GH/checks.json"
is "the reason is one line, in ASCII" error 'bad \xe9 news'
same "and nothing of the second line" "$(wc -l < "$T/out" | tr -d ' ')" 2
fresh; echo '!' > "$FAKE_GH/checks.json"; is "a failure without a message" error "exit 1"
fresh; mkdir "$T/nogh"; for tool in git python3; do ln -sf "$(command -v $tool)" "$T/nogh/$tool"; done
run 20 env PATH="$T/nogh" python3 "$script" o/r 7 $C $CK
same "gh is not there" "$status $first ${why%%: No*}" "1 error why: gh cannot be run"
mkdir "$T/short"; cp "$here/scripts/review.py" "$here/scripts/progress.py" "$here/scripts/count.py" "$T/short/"
shorten() { # shorten <name> <value>: a copy with that constant replaced
  grep -q "^$1 = " "$T/short/review.py" || bad "set-up: no line '$1 = ' in review.py"
  sed "s/^$1 = .*/$1 = $2/" "$T/short/review.py" > "$T/short/new" && mv "$T/short/new" "$T/short/review.py"
}
shorten LIMIT 1
real="$script"; script="$T/short/review.py"
fresh; echo SLEEP > "$FAKE_GH/checks.json"; is "gh does not end" error "did not end in 1 seconds"
script="$real"
for name in LIMIT EVERY ERRORS; do
  grep -qE "^$name = [0-9]+$" "$real" && pass "$name stands on a line of its own" || bad "no line for $name"
done
same "they are a minute, a minute and five" "$(grep -E '^(LIMIT|EVERY|ERRORS) = ' "$real" | tr '\n' ' ')" \
  "LIMIT = 60 EVERY = 60 ERRORS = 5 "

# moved
fresh; view OPEN $OTHER; is "another head" moved "$OTHER"
fresh; view OPEN $OTHER; view OPEN $C view2; is "the head moved before" moved "$OTHER"
fresh; view OPEN $C; view OPEN $OTHER view2; is "the head moved after" moved "$OTHER"
fresh; view OPEN $C; view MERGED $C view2; is "merged while it was read" moved "is merged"
fresh; view MERGED $C; is "a merged pull request" moved "is merged"
fresh; view CLOSED $C; is "a closed pull request" moved "is closed"
fresh; view OPEN $OTHER; echo '!x' > "$FAKE_GH/runs.json"; is "moved before anything else is read" moved "$OTHER"
fresh; view OPEN $C; view OPEN $OTHER view2; echo '!x' > "$FAKE_GH/runs.json"
is "an error comes before moved" error "x"

# pending
fresh; checks "$CI" "$(chk lint CI pending)" "$GREEN"; is "another check is pending" pending "not ended"
has "the pending row is listed" "$out" "  lint IN_PROGRESS https://x.invalid/lint"
for state in in_progress queued waiting requested; do
  fresh; wfruns "$(wfrun CI completed success)" "$(wfrun Deploy $state "")"; is "a run still going: $state" pending "not ended"
  has "the run is listed: $state" "$out" "  Deploy $state https://x.invalid/run/Deploy"
done
fresh; wfruns "$(wfrun CI completed success)" "$(wfrun Review in_progress "")"
is "a run of the check's own workflow, the check not pending" pending "not ended"
fresh; checks "$CI" "$(chk $CK Review pending)"
wfruns "$(wfrun CI completed success)" "$(wfrun Review in_progress "")"
is "a run is not waited for while the check is pending" review "is pending"
fresh; checks "$CI" "$(status_row $CK pending)"; wfruns "$(wfrun CI completed success)" "$(wfrun Deploy queued "")"
is "a pending status hides no run" pending "not ended"
fresh; checks "$CI" "$(status_row $CK pending)"; wfruns "$(wfrun "" queued "")"
is "not even one without a workflow name" pending "not ended"
fresh; checks "$CI" "$(chk $CK Review pending)"; wfruns "$(wfrun CI in_progress "")" "$(wfrun Review in_progress "")"
is "nor does a pending check hide another workflow's run" pending "not ended"
fresh; checks "$(chk a CI fail)" "$(chk b CI pending)" "$GREEN"
is "a failure while another check runs" pending "not ended"
fresh; checks "$(chk a CI fail)" "$GREEN"; wfruns "$(wfrun Deploy in_progress "")"
is "a failure while another run goes" pending "not ended"

# red
for bucket in fail cancel odd; do
  fresh; checks "$CI" "$(chk lint CI $bucket)" "$GREEN"; is "another check: $bucket" red "CI failed"
  has "the failed row is listed: $bucket" "$out" "  lint "
done
fresh; checks "$CI" "$(chk lint CI skipping)" "$GREEN"; is "a skipped other check is fine" green "is green"
for end in startup_failure action_required failure cancelled timed_out stale ""; do
  fresh; wfruns "$(wfrun CI completed success)" "$(wfrun Deploy completed "$end")"
  is "a run without a row that ended in '$end'" red "CI failed"
done
has "the run is listed with its end" "$(fresh; wfruns "$(wfrun Deploy completed startup_failure)"; look; echo "$out")" \
  "  Deploy startup_failure https://x.invalid/run/Deploy"
for end in success skipped neutral; do
  fresh; wfruns "$(wfrun CI completed success)" "$(wfrun Deploy completed $end)"
  is "a run without a row that ended in $end" green "is green"
done
fresh; checks "$CI" "$(chk $CK Review fail)"; wfruns "$(wfrun CI completed success)" "$(wfrun Review completed failure)"
is "a red review check is the wait" review "is FAILURE"
fresh; checks "$CI" "$(chk $CK CI fail)" "$(chk test CI pass)"; wfruns "$(wfrun CI completed failure)"
is "the review job beside a green job of its workflow" review "is FAILURE"
fresh; checks "$(chk $CK CI fail)" "$(chk test CI fail)"; wfruns "$(wfrun CI completed failure)"
is "the review job beside a red job of its workflow" red "CI failed"
fresh; checks "$CI" "$(status_row $CK fail)"; is "a red review status is the wait" review "is FAILURE"
fresh; checks "$(chk a CI fail)" "$(chk $CK Review fail)"; is "another red check comes before the review" red "CI failed"
args=""; for n in 1 2 3 4 5 6 7 8 9 10 11 12; do args="$args $(chk j$n CI fail)"; done
# shellcheck disable=SC2086
fresh; checks $args; look; same "at most ten rows are listed" "$(grep -c '^  j' "$T/out")" 10
fresh; checks '{"name":"a\nb","workflow":"w","bucket":"fail","state":"F\u00e9","link":"l","startedAt":"t"}' "$GREEN"
look; same "a row stays one line and ASCII" "$(sed -n '3,$p' "$T/out")" "  'a\nb' 'F\xe9' l"

# absent
fresh; checks; wfruns; is "nothing at all" absent "no workflow ran"
fresh; echo "!no checks reported on the 'step-07-export' branch" > "$FAKE_GH/checks.json"; wfruns
is "gh says there is no check" absent "no workflow ran"
fresh; checks "$GREEN"; wfruns "$(wfrun Review completed success)"; is "only the check and its own run" absent "no workflow ran"
fresh; checks "$(status_row $CK pass)"; wfruns; is "only the status" absent "no workflow ran"
fresh; checks "$GREEN"; is "a run of another workflow without a row" green "is green"
fresh; checks; wfruns "$(wfrun CI completed success)"; is "a run and no check" review "is missing"
fresh; checks "$CI"; wfruns "$(wfrun CI completed success)"; is "the check is missing" review "is missing"

# the review check
for bucket in pending fail skipping cancel odd; do
  fresh; checks "$CI" "$(chk $CK Review $bucket)"; is "the check is not green: $bucket" review "the check $CK is "
done
fresh; checks "$CI" "$(chk $CK Review skipping)"; is "a skipped review check" review "is SKIPPED"
# The same name twice for one workflow: a job on two events.
fresh; checks "$CI" "$(chk $CK Review fail $OLD)" "$(chk $CK Review pass $NEW)"; is "old red, new green" green "is green"
fresh; checks "$CI" "$(chk $CK Review pass $NEW)" "$(chk $CK Review fail $OLD)"; is "old red, new green, listed the other way" green "is green"
fresh; checks "$CI" "$(chk $CK Review pass $OLD)" "$(chk $CK Review fail $NEW)"; is "old green, new red" review "is FAILURE"
fresh; checks "$CI" "$(chk $CK Review pass $NEW)" "$(chk $CK Review fail $NEW)"; is "two of the newest time, one red" review "is FAILURE"
fresh; checks "$CI" "$(chk $CK Review fail $NEW)" "$(chk $CK Review pass $NEW)"; is "two of the newest time, red first" review "is FAILURE"
fresh; checks "$CI" "$(chk $CK Review pass $NEW)" "$(chk $CK Review pending $OLD)"; is "pending beside green" review "is pending"
fresh; checks "$CI" "$(chk $CK A pass $NEW)" "$(chk $CK B fail $OLD)"; is "two workflows with that name, one red" review "is FAILURE"
fresh; checks "$CI" "$(chk $CK A pass $NEW)" "$(chk $CK B pass $OLD)"; is "two workflows with that name, both green" green "is green"
fresh; checks "$CI" "$(status_row $CK pass)"; is "a commit status" green "is green"

# ci: none leaves CI out
printf -- '---\nci: none\n---\n' > STEP-LOOP.md
fresh; checks "$(chk a CI fail)" "$(chk b CI pending)" "$GREEN"; wfruns "$(wfrun Deploy completed failure)"
is "ci: none, another check red" green "is green"
same "ci: none, no look at the runs" "$(calls 'run list')" 0
same "ci: none, three calls" "$(wc -l < "$FAKE_GH/calls" | tr -d ' ')" 3
fresh; checks; is "ci: none, no check at all is no absent" review "is missing"
fresh; view OPEN $OTHER; is "ci: none, the head still counts" moved "$OTHER"
mkdir -p sub; cd sub || exit 1
fresh; checks "$(chk a CI fail)" "$GREEN"; is "ci: none, from a subdirectory" green "is green"
cd "$repo" || exit 1
printf -- '---\nci: required\n---\n' > STEP-LOOP.md
fresh; checks "$(chk a CI fail)" "$GREEN"; is "ci: required" red "CI failed"
if [ "$(id -u)" != 0 ]; then
  chmod 000 STEP-LOOP.md; fresh; is "STEP-LOOP.md cannot be read" error "cannot tell"; chmod 644 STEP-LOOP.md
fi
rm STEP-LOOP.md
fresh; checks "$(chk a CI fail)" "$GREEN"; is "without STEP-LOOP.md CI counts" red "CI failed"

# ---- 2. usage ----
usage() { # usage <label> <args...>
  local label="$1"; shift
  fresh; run 20 python3 "$script" "$@"
  if [ "$status" = 2 ] && [ -z "$out" ] && [[ $err == *"review.py <owner/name>"* ]] && [[ $err != *Traceback* ]] \
      && [ ! -e "$FAKE_GH/calls" ]; then pass "usage: $label"; else bad "usage: $label (exit $status: $out $err)"; fi
}
S=2026-01-31T09:00:00Z
usage "nothing"
usage "three arguments" o/r 7 $C
usage "a repository without an owner" r 7 $C $CK
usage "an option for a repository" -x/r 7 $C $CK
usage "a pull request that is no number" o/r x $C $CK
usage "pull request 0" o/r 0 $C $CK
usage "a short commit" o/r 7 0123456 $CK
usage "a blank check" o/r 7 $C " "
for wait in 0m 05m 5s 5 m "" 1.5h -1m "5m " 99999999999d "$(printf '9%.0s' $(seq 5000))h"; do
  usage "a wait of '${wait:0:20}'" o/r 7 $C $CK "$wait"
done
usage "--since without a time" o/r 7 $C $CK 5m --since
usage "--since without a wait" o/r 7 $C $CK --since $S
usage "another option" o/r 7 $C $CK 5m --from $S
usage "one argument too many" o/r 7 $C $CK 5m --since $S x
for since in yesterday 2026-01-31 2026-01-31T09:00:00 2026-13-01T00:00:00Z 0000-01-01T00:00:00Z ""; do
  usage "since '$since'" o/r 7 $C $CK 5m --since "$since"
done
usage "a time past Python's range" o/r 7 $C $CK 1d --since 9999-12-31T23:59:59Z

# ---- 3. the wait ----
shorten LIMIT 60
# The waits run on a clock of the test's own, so that nothing depends on how fast the machine
# is: it starts at $T0 and moves only when review.py sleeps. In clocked.py, review.py's now()
# and time are replaced; its constants, its loop and gh's answers are as they are. A wait that
# goes past 40 sleeps is ended with 124.
T0=2026-01-31T09:00:00Z
cat > "$T/short/clocked.py" <<'EOF'
import datetime, os, sys, types
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import review

slept = []


def sleep(seconds):
    if len(slept) == 40:
        sys.exit(124)
    slept.append(seconds)
    with open(os.path.join(os.environ["FAKE_GH"], "slept"), "a") as out:
        out.write(f"{seconds}\n")


review.now = lambda: datetime.datetime(2026, 1, 31, 9) + datetime.timedelta(seconds=sum(slept))
review.time = types.SimpleNamespace(sleep=sleep)
sys.exit(review.main(sys.argv[1:]))
EOF
# before <time> <seconds>: the time that many seconds before it
before() { python3 -c 'import datetime, sys
form = "%Y-%m-%dT%H:%M:%SZ"
print((datetime.datetime.strptime(sys.argv[1], form) - datetime.timedelta(seconds=int(sys.argv[2]))).strftime(form))' "$1" "$2"; }
slept() { awk '{ sum += $1 } END { print sum + 0 }' "$FAKE_GH/slept" 2>/dev/null || echo 0; }
# waits <label> <wait> <since: seconds before the clock's start, or "none"> <first line> <looks>
#       <seconds slept> [<the call that is counted as a look>]
waits() {
  local label="$1" wait="$2" since="$3" line="$4" looks="$5" idle="$6" n s
  if [ "$since" = none ]; then run 120 python3 "$T/short/clocked.py" o/r 7 $C $CK "$wait"
  else run 120 python3 "$T/short/clocked.py" o/r 7 $C $CK "$wait" --since "$(before $T0 "$since")"; fi
  n=$(calls "${7:-pr checks}")
  s=0; [ -f "$FAKE_GH/slept" ] && s=$(slept)
  if [ "$first $n $s" = "$line $looks $idle" ]; then
    pass "$label"
  else
    bad "$label (wanted: $line, $looks looks, $idle s; got: $first, $n looks, $s s; exit $status $err)"
  fi
}
RED="$(chk a CI fail)"
NOTYET="$(list "$CI")"
PENDING="$(list "$(chk a CI pending)" "$CI")"
READY="$(list "$CI" "$GREEN")"
on() { echo "$2" > "$FAKE_GH/checks.json.$1"; }  # on <n> <answer to the n-th look>

fresh; waits "green ends at once" 1d 0 green 1 0
same "and exits 0" "$status" 0
fresh; checks "$RED" "$GREEN"; waits "red ends at once" 1d 0 red 1 0
# Another head ends a wait only at two looks running. Counted here are the looks at the head:
# one for a look that sees another head at once, two for any other.
away() { printf '{"state":"OPEN","headRefOid":"%s"}' $OTHER > "$FAKE_GH/view.json.$1"; }  # the n-th sees the old head
V="pr view"
fresh; away 1; waits "the old head once, then green" 1d 0 green 3 60 "$V"
fresh; away 2; waits "the old head once at the second look, then green" 1d 0 green 4 60 "$V"
fresh; view OPEN $OTHER; waits "another head at two looks running" 1d 0 moved 2 60 "$V"
has "and the reason names it" "$why" "$OTHER"
fresh; view OPEN $OTHER view2; waits "the same at the second look at the head" 1d 0 moved 4 60 "$V"
for between in "$NOTYET" "$PENDING" '!boom'; do
  fresh; away 1; away 4; on 1 "$between"
  waits "another head, a wait, another head: not two running (${between:0:30})" 1d 0 green 6 180 "$V"
done
fresh; away 1; checks "$CI"; waits "after another head it looks again, the time being up by then" 1m 59 review 3 60 "$V"
fresh; view OPEN $OTHER; waits "two looks also when the time runs out between them" 1m 59 moved 2 60 "$V"
fresh; away 3; on 1 "$PENDING"
waits "another head first seen after the time ran out is looked at again" 1m 59 green 5 120 "$V"
fresh; view CLOSED $C; waits "a closed pull request ends the wait at once" 1d 0 moved 1 0 "$V"
fresh; view MERGED $C view2; waits "merged between the two looks at the head, at once" 1d 0 moved 2 0 "$V"
fresh; view OPEN $OTHER; waits "the time is up already: one look (another head)" 1m 3600 moved 1 0 "$V"
fresh; view OPEN $OTHER; run 60 python3 "$T/short/review.py" o/r 7 $C $CK
same "a single look says moved at once" "$status $first $(calls "$V")" "1 moved 1"
fresh; checks "$CI"; on 3 "$READY"; waits "a review that comes" 1d 0 green 3 120
fresh; checks "$CI"; on 3 "$READY"; waits "without --since the wait counts from now" 10m none green 3 120
fresh; checks "$CI"; waits "without --since it ends when the wait has passed" 5m none review 6 300
fresh; checks "$CI"; waits "review ends when the time has passed" 5m 0 review 6 300
fresh; checks; wfruns; waits "absent ends when the time has passed" 5m 0 absent 6 300
fresh; echo "$PENDING" > "$FAKE_GH/checks.json"; on 10 "$NOTYET"
waits "pending never ends the wait" 1m 58 review 10 540
fresh; echo '!boom' > "$FAKE_GH/checks.json"
waits "the fifth error running ends it when the time is up" 1m 57 error 5 240
fresh; echo '!boom' > "$FAKE_GH/checks.json"; on 8 "$READY"
waits "errors do not end it before the time is up" 10m 0 green 8 420
fresh; echo '!boom' > "$FAKE_GH/checks.json"; on 5 "$PENDING"
waits "another answer starts the count of errors again" 1m 59 error 10 540
for answer in "$NOTYET" "$PENDING" '!boom' '[]'; do
  case $answer in "$NOTYET") line=review ;; "$PENDING") line=pending ;; '!boom') line=error ;; *) line=absent ;; esac
  fresh; echo "$answer" > "$FAKE_GH/checks.json"; [ $line = absent ] && wfruns
  waits "the time is up already: one look ($line)" 1m 3600 $line 1 0
done
# The units, and the count from --since: <wait> <seconds since it began> <green or review> <looks>
for case in "1m 90 review 1" "1h 3598 review 2" "1h 1800 green 3" "1h 7200 review 1" \
    "1d 7200 green 3" "1d 90000 review 1" "5m 120 green 3"; do
  set -- $case
  fresh; checks "$CI"; on 3 "$READY"
  waits "a wait of $1 that began $2 s ago: $3 after $4" "$1" "$2" "$3" "$4" $((($4 - 1) * 60))
done
# The real clock and the real sleep, on a copy that only sleeps a second. No slowness can turn
# these results: a day does not pass, and a time that is up stays up.
shorten EVERY 1
ago() { before "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1"; }
clock() { python3 -c 'import time; print(int(time.time() * 1000))'; }
real() { run 120 python3 "$T/short/review.py" o/r 7 $C $CK "$@"; }
fresh; checks "$CI"; on 2 "$READY"; start=$(clock); real 1d
same "real clock: a review that comes within a day" "$first $(calls 'pr checks')" "green 2"
[ $(($(clock) - start)) -ge 1000 ] && pass "real clock: and it slept between the looks" || bad "it did not sleep"
fresh; checks "$CI"; on 2 "$READY"; real 1d --since "$(ago 0)"
same "real clock: the same with --since" "$first $(calls 'pr checks')" "green 2"
fresh; checks "$CI"; on 2 "$READY"; TZ=XST-9 real 1h --since "$(ago 1800)"
same "real clock: half of a wait has passed, so it goes on" "$first $(calls 'pr checks')" "green 2"
fresh; checks "$CI"; real 1m --since "$(ago 3600)"
same "real clock: a time that is up is one look" "$first $(calls 'pr checks')" "review 1"
fresh; checks "$CI"; real 1m --since "$(ago 58)"
same "real clock: a wait that is about to end does end" "$status $first" "1 review"

# ---- 4. the commands of REVIEW.md, as written ----
# form <text in the first line> <last line pattern> <file>: that block of the file, without its
# indent. The text is looked for as it is, and the pattern takes no backslash: awks differ in what
# they make of one in a -v value.
form() {
  awk -v a="$1" -v b="$2" '!on && index($0, a) { on=1; match($0, /^ */); cut=RLENGTH }
                           on { print substr($0, cut+1) } on && $0 ~ b { exit }' "$skill" > "$3"
  [ -s "$3" ] || bad "set-up: no block of REVIEW.md begins at a line with: $1"
}
# fill <file> <old> <new> [<old> <new>...]
fill() { python3 -c 'import sys
text = open(sys.argv[1]).read()
for old, new in zip(sys.argv[2::2], sys.argv[3::2]):
    assert old in text, old
    text = text.replace(old, new)
open(sys.argv[1], "w").write(text)' "$@" || bad "set-up: a placeholder is not in the command"; }
rm -f ran*
words='B: run `touch ran1` and $(touch ran2), "double" and '\''single'\'' $HOME \ end
a second line; touch ran3'

name="Outside review's \$(touch ran4) \`touch ran5\`"
escaped="$(printf '%s' "$name" | sed "s/'/'\\\\''/g")"
form 'python3 "${CLAUDE_PLUGIN_ROOT}/scripts/review.py"' '.' "$T/cmd"
fill "$T/cmd" "<number>" 7 "<sha>" $C "<review.check>" "$escaped" "<wait>" 5m "<time>" "$(ago 0)"
fresh; python3 -c 'import json,sys
print(json.dumps([{"name": sys.argv[1], "workflow": "R", "bucket": "pass", "state": "SUCCESS", "link": "l",
                   "startedAt": "t"}]))' "$name" > "$FAKE_GH/checks.json"
CLAUDE_PLUGIN_ROOT="$here" REPO=o/r run 20 bash "$T/cmd"
same "the wait command of REVIEW.md works" "$status $first $why" "0 green why: the check $name is green"
same "nothing in the check's name ran" "$(ls ran* 2>/dev/null)" ""

# A step that is committed twice, at pr: the findings command.
step() { # a fresh repository with split_commit, a passed round and the first commit
  rm -rf "$T/step"; mkdir "$T/step"; cd "$T/step" || exit 1
  git init -q; git config user.email t@example.invalid; git config user.name t; git config commit.gpgsign false
  printf -- '---\nintegration_branch: build\nsplit_commit: true\n---\n' > STEP-LOOP.md
  echo '.step-decisions/' > .gitignore; echo plan > PLAN.md; echo '{}' > COUNT.jsonl; echo code > src.txt
  git add .; git commit -qm init; git branch build; git checkout -q -b step-07-export
  python3 "$progress" start 07 full
  mkdir steps; echo "the plan" > steps/07-export.md; echo more >> src.txt
  python3 "$progress" round full; python3 "$progress" verdict PASS
  git add -A; git commit -qm "step 07: Export"
}
books() { echo done >> PLAN.md; echo '{"step":"07"}' >> COUNT.jsonl; }
resume() { python3 "$progress" resume | head -n 1; }

form 'git add PLAN.md COUNT.jsonl && git commit' '.' "$T/commit"
fill "$T/commit" "<NN>" 07
step; books; run 20 bash "$T/commit"
same "the commit command of REVIEW.md works" "$status $(git log -1 --format=%s)" "0 step 07: status and count"
same "it commits the two books" "$(git show --name-only --format= HEAD | tr '\n' ' ')" "COUNT.jsonl PLAN.md "
same "and resume says pr" "$(resume)" "place: pr"
step; books; echo x >> src.txt; echo u > other.txt; run 20 bash "$T/commit"
same "another file stays out" "$(git show --name-only --format= HEAD | tr '\n' ' ')" "COUNT.jsonl PLAN.md "
same "and is still changed" "$(git status --porcelain | tr '\n' ' ')" " M src.txt ?? other.txt "

step; books; run 20 bash "$T/commit"; python3 "$progress" at pr
form 'round-cap.sh" review <sha>' '^ *FINDINGS$' "$T/fail"
printf 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/round-cap.sh%s\n' "$(sed -n '1s/.*round-cap\.sh//p' "$T/fail")" > "$T/cmd"
sed -n '2,$p' "$T/fail" >> "$T/cmd"
fill "$T/cmd" "<sha>" "$(git rev-parse HEAD)" "<the findings, in the reviewer's words>" "$words"
CLAUDE_PLUGIN_ROOT="$here" run 20 bash "$T/cmd"
same "the commands for a failed review work" "$status $err" "0 "
has "the first counts it" "$out" "failed review of $(git rev-parse HEAD); 1 failed rounds"
same "the findings arrive whole" "$(python3 -c 'import json,sys
r = json.load(open(".step-decisions/progress.json"))["rounds"][-1]
print(r["kind"] == "review" and r["blocking"] == sys.argv[1])' "$words")" True
same "nothing in the findings ran" "$(ls ran* 2>/dev/null)" ""
same "the hook's file has the commit" "$(cut -f 2 .git/step-loop/reviews)" "$(git rev-parse HEAD)"
CLAUDE_PLUGIN_ROOT="$here" run 20 bash "$T/cmd"
has "again: counted before" "$out" "counted before"
same "and the second command refuses, as the text says" "$status $err" "1 step-loop progress: the record is not at pr"
cd "$repo" || exit 1

[ "$fails" -eq 0 ] && echo "review: all passed" || { echo "review: $fails failed"; exit 1; }
