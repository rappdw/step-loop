#!/usr/bin/env bash
# Tests scripts/dark.py: dark mode switched on and off by a message. Git and the scripts are
# real; origin is a bare repository here, and the messages' ids are made up. The commands for
# `on` and `off` are read from the skill agent-dark. A fetch that hangs and a move that fails
# are made here. Writes only to a temp directory, which it removes with whatever it started.
# Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/scripts/dark.py"
cap="$here/scripts/round-cap.sh"
skill="$here/skills/agent-dark/SKILL.md"

T="$(cd "$(mktemp -d)" && pwd -P)"
# A script in the background, and the process group of a fetch that was made to hang.
bg="" fetch_group="" helper=""
own_group="$(ps -o pgid= -p $$ | tr -d ' ')"
sweep() {
  [ -z "$bg" ] || { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
  # Never the group of this test, where the fetch has none of its own.
  if [ -n "$fetch_group" ] && [ "$fetch_group" != "$own_group" ]; then
    kill -KILL -- "-$fetch_group" 2>/dev/null
  fi
  [ -z "$helper" ] || kill -KILL "$helper" 2>/dev/null
  bg="" fetch_group="" helper=""
}
trap 'sweep; rm -rf "$T"' EXIT
trap 'exit 1' INT TERM
mkdir "$T/home"
export HOME="$T/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES="$T"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OPTIONAL_LOCKS XDG_CONFIG_HOME GIT_SSH GIT_SSH_COMMAND
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX CLAUDE_PROJECT_DIR
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted: $3; got: $2)"; fi; }
has()  { case $2 in *"$3"*) pass "$1" ;; *) bad "$1 (no '$3' in: $2)" ;; esac; }
absent() { if [ ! -e "$2" ] && [ ! -L "$2" ]; then pass "$1"; else bad "$1 ($2 is there)"; fi; }
# at <offset in seconds> [format]: a UTC time from now.
at() { python3 -c 'import datetime,sys
t=datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(seconds=int(sys.argv[1]))
print(t.strftime(sys.argv[2]))' "$1" "${2:-%Y-%m-%dT%H:%M:%SZ}"; }

# ---- a template: origin, and a clone on build ----
# front <lines>: a STEP-LOOP.md with them in its front matter, under integration_branch: build.
front() { printf -- '---\nintegration_branch: build\n%s\n---\n\nProse.\n' "$1"; }
keys=$'dark_from_stops_to: true\nstops_to: op@example.invalid   # the operator'
git init -q --bare "$T/tmpl/origin.git"
git init -q "$T/tmpl/work"; cd "$T/tmpl/work" || exit 1
git config user.email t@example.invalid; git config user.name t; git config commit.gpgsign false
git symbolic-ref HEAD refs/heads/build
front "$keys" > STEP-LOOP.md
echo '.step-decisions/' > .gitignore; echo code > src.txt
git add .; git commit -qm init
git remote add origin "$T/tmpl/origin.git"; git push -q origin build:build

n=0
new() { n=$((n+1)); R="$T/$n"; cp -Rp "$T/tmpl" "$R"; cd "$R/work" || exit 1
        git remote set-url origin "$R/origin.git"; }
commit() { git add -A; git commit -qm change; }
push() { git push -q origin "HEAD:${1:-build}"; }
published() { printf '%s\n' "$1" > STEP-LOOP.md; commit; push; }

L=.step-decisions
M=$L/DARK
# run <args>: the script, with words on stdin. Sets status, out, err, first.
run() { printf 'dark please\n' | python3 "$script" "$@" > "$T/out" 2> "$T/err"; status=$?; got; }
got() { out="$(cat "$T/out")"; err="$(cat "$T/err")"; first="$(head -n 1 "$T/out")"; }
on()  { local id=$1; shift; run on --from op@example.invalid --message "$id" "$@"; }
off() { local id=$1; shift; run off --from op@example.invalid --message "$id" "$@"; }
row() { sed -n "s/^$1: //p" "$T/out" | head -n 1; }
marker() { mkdir -p "$(dirname "${2:-$M}")"; printf 'started: 2026-01-01T00:00:00Z\nuntil: %s\nmax_steps: none\nlog: %s\n' "$1" "$L/dark-old.md" > "${2:-$M}"; }
logs() { find . -name 'dark-*.md' | sort; }
# is <label> <first> <exit>
is() { if [ "$first" = "$2" ] && [ "$status" = "$3" ]; then pass "$1"
       else bad "$1 (wanted $2, exit $3; exit $status: $out $err)"; fi; }
# refused <label> <words of the reason>: and no marker is written.
refused() {
  if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $(sed -n 2p "$T/out") == "why: "*"$2"* ]] &&
     [ ! -e "$M" ] && [ -z "$(logs)" ]
  then pass "$1"; else bad "$1 (exit $status: $out $err; logs: $(logs))"; fi
}

# fill <on|off> <words file>: the skill's command with its placeholders filled in.
fill() {
  awk -v want="dark.py\" $1 " 'index($0, want) && /WORDS/ { p = 1 }
       p { sub(/^       /, ""); print } p && $0 == "WORDS" { exit }' "$skill" |
  sed -e 's|<sender>|op@example.invalid|' -e "s|--message <id>|--message $3|" -e "s|--turn <id>|--turn $4|" \
      -e "s|--sent <time>|--sent $(at -60)|" -e "s|--until <time>|--until $(at 7200 %H:%M)|" \
      -e 's|<zone>|UTC|' -e 's|<n>|3|' |
  awk -v f="$2" '$0 == "<their words>" { while ((getline l < f) > 0) print l; next } { print }'
}
skill_run() { CLAUDE_PLUGIN_ROOT="$here" bash -c "$1" > "$T/out" 2> "$T/err" < /dev/null; status=$?; got; }

# ---- T9 first: the skill's commands ----
new
cat > "$T/words" <<'W'
dark on `touch pwned1` $(touch pwned2) "double" 'single'
a second line; touch pwned3
W
cmd="$(fill on "$T/words" m1 t1)"
case ${cmd%%<<*} in *'<'*|'') bad "T9 no command, or a placeholder is left: $cmd" ;; esac
skill_run "$cmd"; is "T9 the skill's command for on" on 0
same "T9 its words arrive whole" "$(python3 -c 'import json;print(json.load(open(".step-decisions/dark.json"))["requests"][0]["words"])')" "$(cat "$T/words")"
same "T9 the zone and steps are given" "$(row max_steps)" 3
skill_run "$(fill off "$T/words" m2 t2)"; is "T9 the skill's command for off" off 0
same "T9 ... its words too" "$(python3 -c 'import json;print(json.load(open(".step-decisions/dark.json"))["requests"][1]["words"])')" "$(cat "$T/words")"
[ -z "$(find . -name 'pwned*')" ] && pass "T9 nothing in the words ran" || bad "T9 something ran"

# ---- T1: on ----
new; git checkout -q -b step-09-x; front '' > STEP-LOOP.md; commit
before="$(git status --porcelain; git rev-parse HEAD)"; sha="$(git rev-parse origin/build)"
on m1; is "T1 from a step's branch whose own file lacks the key" on 0
same "T1 git status and HEAD stay" "$(git status --porcelain; git rev-parse HEAD)" "$before"
log="$(row log)"; started="$(row started)"; until="$(row until)"
same "T1 the reply names the marker" "$(row marker)" "$M"
same "T1 the marker's lines" "$(cat "$M")" "started: $started
until: $until
max_steps: none
log: $log
message: m1"
case $log in "$L"/dark-[0-9]*-[0-9][0-9][0-9][0-9]Z.md) pass "T1 the log's name" ;; *) bad "T1 log $log" ;; esac
same "T1 the log's name is the start" "$log" "$L/dark-$(printf '%s' "$started" | sed 's/^\(....\)-\(..\)-\(..\)T\(..\):\(..\).*/\1\2\3-\4\5/')Z.md"
has "T1 the log's heading" "$(head -n 1 "$log")" "# Dark run, $started to $until"
has "T1 the log has the limits" "$(cat "$log")" "max_steps none"
has "T1 the log names the branch's commit" "$(cat "$log")" "build, at $sha"
has "T1 the log names the message" "$(cat "$log")" "message m1"
printf '1\n' > "$T/rounds"
CLAUDE_PROJECT_DIR="$PWD" bash "$cap" approve 1 "go on" > "$T/out" 2> "$T/err"; status=$?; got
if [ "$status" != 0 ] && [[ $err == *"types /step-loop:dark off first, or sends it where dark_from_stops_to is true"* ]]
then pass "T1 the round cap refuses with the marker"; else bad "T1 round cap (exit $status: $err)"; fi

# ---- T2: refused ----
value() { new; published "$(front "$2")"; on m1; refused "T2 $1" "$3"; }
S='stops_to: op@example.invalid'
value "the key is missing" "$S" "dark_from_stops_to is missing"
value "false" "$S"$'\ndark_from_stops_to: false' "is false, not true"
value "true in quotes" "$S"$'\ndark_from_stops_to: "true"' "is true, in quotes, not true"
value "no stops_to" 'dark_from_stops_to: true' "stops_to is missing"
value "an empty stops_to" $'dark_from_stops_to: true\nstops_to:' "stops_to is missing"
new; published "$(front "$S")"; front "$keys" > STEP-LOOP.md; on m1
refused "T2 an uncommitted edit" "changes that are not committed"
new; published "$(front "$S")"; front "$keys" > STEP-LOOP.md; commit; on m1
refused "T2 a commit that is not pushed" "dark_from_stops_to is missing"
new; published "$(front "$S")"; git checkout -q -b other; front "$keys" > STEP-LOOP.md; commit; push other; on m1
refused "T2 another branch's version" "dark_from_stops_to is missing"
for who in other@example.invalid OP@example.invalid ' op@example.invalid' 'op@example.invalid.x'; do
  new; run on --from "$who" --message m1; refused "T2 from [$who]" "is not the stops_to address"
done
new; rm -rf "$R/origin.git"; on m1; refused "T2 origin is gone" "git fetch:"
same "T2 the refusal is recorded" "$(grep -c '"result": "refused: git fetch' $L/dark.json)" 1

# ---- T3: ends ----
python3 - "$here/scripts" > "$T/ends" 2>&1 <<'PY'
import sys, datetime
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
import dark
D = lambda s: datetime.datetime.strptime(s, "%Y-%m-%d %H:%M:%S")
def case(label, args, want):
    until, zone, sent, start = args
    try:
        got = dark.ends(until, zone, sent and D(sent), D(start))
    except dark.Refused as error:
        got = str(error)
    ok = got == D(want) if want[:1] == "2" else isinstance(got, str) and want in got
    print(("ok   " if ok else "FAIL ") + "T3 " + label + ("" if ok else ": %s" % got))
S = "2026-03-10 23:00:00"
case("the default", (None, None, None, S), "2026-03-11 11:00:00")
case("HH:MM later the same day", ("23:30", "Z", None, S), "2026-03-10 23:30:00")
case("HH:MM on the next", ("07:00", "UTC", None, S), "2026-03-11 07:00:00")
case("the very minute of start", ("23:00", "Z", None, S), "2026-03-11 23:00:00")
case("an offset", ("07:00", "+02:00", None, S), "2026-03-11 05:00:00")
case("a negative offset", ("07:00", "-05:30", None, S), "2026-03-11 12:30:00")
case("sent before and start after the time", ("07:00", "Z", "2026-03-11 06:50:00", "2026-03-11 07:10:00"), "has passed")
case("sent counts", ("07:00", "Z", "2026-03-11 06:50:00", "2026-03-11 06:55:00"), "2026-03-11 07:00:00")
case("no until, sent 13 hours ago", (None, None, "2026-03-10 10:00:00", S), "have passed")
case("no until, sent 11 hours ago", (None, None, "2026-03-10 12:00:00", S), "2026-03-11 11:00:00")
case("sent in the future counts as start", ("23:30", "Z", "2026-03-12 00:00:00", S), "2026-03-10 23:30:00")
case("a full time", ("2026-03-11T07:00Z", None, None, S), "2026-03-11 07:00:00")
case("a full time with seconds and offset", ("2026-03-11T09:00:30+02:00", None, None, S), "2026-03-11 07:00:30")
case("a full time that has passed", ("2026-03-10T22:59Z", None, None, S), "has passed")
case("a full time that is now", ("2026-03-10T23:00Z", None, None, S), "has passed")
case("24 hours away", ("2026-03-11T23:00Z", None, None, S), "2026-03-11 23:00:00")
case("25 hours away", ("2026-03-12T00:00Z", None, None, S), "more than 24 hours")
case("an unknown zone", ("07:00", "Nowhere/Else", None, S), "unknown time zone")
case("a path for a zone", ("07:00", "../../etc/passwd", None, S), "unknown time zone")
try:
    import zoneinfo
    zoneinfo.ZoneInfo("Europe/Stockholm")
except Exception:
    print("ok   T3 (no time zone data: the cases with a zone name are left out)")
else:
    case("a zone name in summer", ("07:00", "Europe/Stockholm", None, "2026-07-01 22:00:00"), "2026-07-02 05:00:00")
    case("across the change to summer time", ("07:00", "Europe/Stockholm", None, "2026-03-28 22:00:00"), "2026-03-29 05:00:00")
    case("across the change back", ("07:00", "Europe/Stockholm", None, "2026-10-24 22:00:00"), "2026-10-25 06:00:00")
    case("the first of an hour shown twice", ("02:30", "Europe/Stockholm", None, "2026-10-24 22:00:00"), "2026-10-25 00:30:00")
    # 00:40 UTC is 02:40 by the wall, and 02:30 comes again at 01:30 UTC.
    case("the second of them, the wall past it", ("02:30", "Europe/Stockholm", None, "2026-10-25 00:40:00"), "2026-10-25 01:30:00")
PY
cat "$T/ends"
[ "$(grep -c '^ok' "$T/ends")" -ge 20 ] && ! grep -q -v '^ok' "$T/ends" || fails=$((fails+1))

# ---- T4: whole runs ----
new; on m1; is "T4 default" on 0
same "T4 the default end is 12 hours after started" "$(python3 -c 'import datetime,sys
f="%Y-%m-%dT%H:%M:%SZ"; a,b=[datetime.datetime.strptime(x,f) for x in sys.argv[1:]]
print(int((b-a).total_seconds()))' "$(row started)" "$(row until)")" 43200
new; on m1 --until "$(at -60 %Y-%m-%dT%H:%M:%SZ)"; refused "T4 a full time that has passed" "has passed"
new; on m1 --until "$(at 3600 %Y-%m-%dT%H:%MZ)" --max-steps 3; is "T4 max_steps 3" on 0
same "T4 ... in the marker" "$(grep -c '^max_steps: 3$' $M)" 1
new; on m1 --until "$(at 7200 %H:%M)" --zone +00:00; is "T4 HH:MM with a zone" on 0
new; on m1 --sent "$(at -46800)"; refused "T4 sent 13 hours ago" "have passed"
for args in "--colour red" "--until" "--until 07:00" "--zone UTC" "--until 24:00 --zone UTC" \
  "--until 7:00 --zone UTC" "--until 2026-02-30T07:00Z" "--until 2026-02-01T07:00" \
  "--until 2026-02-01T07:00Z --zone UTC" "--sent 07:00" "--max-steps 0" "--max-steps x" \
  "--max-steps -1" "--max-steps 1.5" "--turn" "--turn --sent" "--message m2" "positional"; do
  new
  # shellcheck disable=SC2086
  on m1 $args
  if [ "$status" = 2 ] && [ -z "$out" ] && [ -n "$err" ] && [ ! -e $L ]
  then pass "T4 wrong arguments [$args]"; else bad "T4 [$args] (exit $status: $out $err)"; fi
done
# The id, the sender and the words.
wrong() { # wrong <label> <words> <args>
  new; printf '%s' "$2" | python3 "$script" "${@:3}" > "$T/out" 2> "$T/err"; status=$?; got
  if [ "$status" = 2 ] && [ -z "$out" ] && [ -n "$err" ] && [ ! -e $L ]
  then pass "T4 $1"; else bad "T4 $1 (exit $status: $out $err)"; fi
}
wrong "an id with a space" x on --from op@example.invalid --message 'm 1'
wrong "an empty id" x on --from op@example.invalid --message ''
wrong "a turn's id with a newline" x on --from op@example.invalid --message m1 --turn $'t\n1'
wrong "an id with a control character" x off --from op@example.invalid --message $'m\001'
wrong "no --from" x on --message m1
wrong "no --message" x off --from op@example.invalid
wrong "--sent for off" x off --from op@example.invalid --message m1 --sent 2026-02-01T07:00Z
wrong "no words" '' on --from op@example.invalid --message m1
wrong "blank words" '  ' off --from op@example.invalid --message m1
wrong "no command" x up

# ---- T5: a marker there ----
new; marker "$(at 3600)"; cp $M "$T/keep"; on m1
if [ "$status" = 1 ] && [[ $out == *"why: dark mode is on already, until "*Z* ]] && cmp -s $M "$T/keep" && [ -z "$(logs)" ]
then pass "T5 on: refused, the marker as it was"; else bad "T5 on: $out"; fi
new; marker "$(at -3600)"; echo old > $L/dark-old.md; on m1; is "T5 expired: replaced" on 0
same "T5 ... the old log is untouched" "$(cat $L/dark-old.md)" old
same "T5 ... by the new marker" "$(grep -c '^message: m1$' $M)" 1
unreadable() { # unreadable <label>
  on m1
  if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $out == *"marker that cannot be read"* ]] && [ -z "$(logs)" ]
  then pass "T5 $1"; else bad "T5 $1 ($out $err)"; fi
}
new; mkdir $L; echo 'started: x' > $M; unreadable "without until"
same "T5 ... the marker is as it was" "$(cat $M)" 'started: x'
new; mkdir $L; marker tomorrow; unreadable "an until that cannot be read"
new; mkdir $L; ln -s nowhere $M; unreadable "a dangling link"
new; mkdir -p $M; unreadable "a directory"
new; mkdir $L; printf 'until: %s\nuntil: %s\n' "$(at -3600)" "$(at 3600)" > $M; cp $M "$T/keep"
unreadable "two until lines"
cmp -s $M "$T/keep" && pass "T5 ... the marker is as it was" || bad "T5 two until lines: changed"
# A pipe is never opened. The limit is this check's own: macOS has no timeout.
new; mkdir $L; mkfifo $M; echo 'dark please' > "$T/in"
python3 "$script" on --from op@example.invalid --message m1 < "$T/in" > "$T/out" 2> "$T/err" &
bg=$!; i=0
while kill -0 "$bg" 2>/dev/null && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i+1)); done
if kill -0 "$bg" 2>/dev/null; then bad "T5 a pipe as the marker (the script hangs)"; sweep
else
  wait "$bg"; status=$?; bg=""; got
  if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $out == *"marker that cannot be read"* ]] &&
     [ -p $M ] && [ -z "$(logs)" ]
  then pass "T5 a pipe as the marker"; else bad "T5 a pipe ($status: $out $err)"; fi
fi
plain() { new; published "$(front "$keys"$'\nunattended_log: plain')"; printf 'plain/\nplainDARK\n' > .gitignore; commit; push; }
plain; marker "$(at 3600)" plainDARK; on m1
if [[ $out == *"on already"* ]] && [ ! -e plain/DARK ]; then pass "T5 the literal place"; else bad "T5 literal: $out"; fi
plain; marker "$(at -3600)" plainDARK; on m1; is "T5 an expired one at the literal place" on 0
absent "T5 ... is replaced" plainDARK
[ -f plain/DARK ] && pass "T5 ... by plain/DARK" || bad "T5 no plain/DARK"
new; mkdir $L
for offset in 0 60; do echo keep > "$L/dark-$(at $offset %Y%m%d-%H%MZ).md"; done
on m1; is "T5 a log of this minute is there" on 0
case $(row log) in *Z-2.md) pass "T5 ... the new one is -2" ;; *) bad "T5 log $(row log)" ;; esac
same "T5 ... and none is written over" "$(cat $L/dark-*Z.md)" $'keep\nkeep'
off m2; first_log="$(row log)"; cp "$first_log" "$T/keep"; on m3
[ "$(row log)" != "$first_log" ] && cmp -s "$first_log" "$T/keep" && pass "T5 two nights, two logs" || bad "T5 nights: $out"

# ---- T6: off ----
offs() { # offs <label> <was> <log line>
  cp $L/dark-old.md "$T/keep"; off m1
  if [ "$status" = 0 ] && [ "$first" = off ] && [ "$(row was)" = "$2" ] && [ "$(row log)" = "$3" ] &&
     [ ! -e $M ] && [ ! -L $M ] && cmp -s $L/dark-old.md "$T/keep"
  then pass "T6 $1"; else bad "T6 $1 ($status: $out $err)"; fi
}
old() { new; mkdir $L; echo old > $L/dark-old.md; }
old; marker "$(at 3600)"; offs "on" on $L/dark-old.md
old; marker "$(at -3600)"; offs "expired" expired $L/dark-old.md
old; printf 'log: %s\n' $L/dark-old.md > $M; offs "unreadable" unreadable $L/dark-old.md
old; ln -s nowhere $M; offs "a dangling link" unreadable none
old; offs "no marker" off none
plain; mkdir plain; marker "$(at 3600)" plainDARK; marker "$(at -60)" plain/DARK; off m1
if [ "$(row was)" = on ] && [ ! -e plainDARK ] && [ ! -e plain/DARK ]; then pass "T6 both places"; else bad "T6 both: $out"; fi
new; mkdir -p $M; off m1
if [ "$status" = 1 ] && [[ $out == *"is a directory"* ]] && [ -d $M ]; then pass "T6 a directory stays"; else bad "T6 dir: $out"; fi
stays() { # stays <label> <reason>
  if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $out == *"$2"* ]] && cmp -s $M "$T/keep"
  then pass "T6 $1"; else bad "T6 $1 ($out $err)"; fi
}
new; published "$(front "$S")"; marker "$(at 3600)"; cp $M "$T/keep"; off m1
stays "without the key the marker stays" "dark_from_stops_to is missing"
new; marker "$(at 3600)"; cp $M "$T/keep"; run off --from other@example.invalid --message m1
stays "from another sender too" "is not the stops_to address"

# ---- T7: once ----
handled() { # handled <label> <kind> <result> <replied>
  if [ "$status" = 1 ] && [ "$first" = handled ] && [[ $(sed -n 2p "$T/out") == "was: $2, "*Z", $3"* ]] &&
     [ "$(row replied)" = "$4" ]
  then pass "T7 $1"; else bad "T7 $1 ($status: $out $err)"; fi
}
new; on m1 --turn t1; is "T7 first" on 0; cp $L/dark.json "$T/json"; cp $M "$T/keep"
for ids in "m1" "t1" "m9 --turn m1" "m9 --turn t1"; do
  # shellcheck disable=SC2086
  on $ids; handled "$ids again" on "on until " no
  cmp -s $L/dark.json "$T/json" && cmp -s $M "$T/keep" && pass "T7 [$ids] nothing changes" || bad "T7 [$ids] changed"
done
off m1; handled "off by a used id" on "on until " no
cmp -s $M "$T/keep" && pass "T7 and the marker stays" || bad "T7 marker changed"
python3 "$script" status > "$T/out" 2>&1; status=$?; got
same "T7 status: on, exit 0" "$status $first" "0 dark: on"
has "T7 status shows the marker" "$out" $'\nmessage: m1'
has "T7 status lists it" "$out" $'\nno reply yet: m1 (on, '
time='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z'
grep -qE "^no reply yet: m1 \(on, $time, on until $time\)$" <<< "$out" \
  && pass "T7 status shows the result of a finished request" || bad "T7 status result: $out"
python3 "$script" replied nobody > "$T/out" 2> "$T/err"; status=$?; got
if [ "$status" = 1 ] && [[ $err == *"no request by message nobody"* ]] && [ -z "$out" ]
then pass "T7 an unknown id is refused"; else bad "T7 replied nobody ($status $err)"; fi
python3 "$script" replied m1 > "$T/out" 2> "$T/err"; status=$?; got
same "T7 replied: exit 0" "$status" 0
python3 "$script" status > "$T/out" 2>&1; got
case $out in *"no reply yet"*) bad "T7 still listed: $out" ;; *) pass "T7 replied takes it off the list" ;; esac
on m1; handled "after the reply" on "on until " yes
off m2; on m1; handled "after off" on "on until " yes; absent "T7 ... no marker comes back" $M
new; published "$(front "$S")"; on m1; refused "T7 refused first" "dark_from_stops_to is missing"
published "$(front "$keys")"; on m1; handled "a refused one again, the key now there" on "refused: dark_from_stops_to" no
absent "T7 ... no marker" $M
new; mkdir $L; printf '{"v": 1, "requests": [{"kind": "on", "message": "m1", "turn": null, "words": "w", "time": "2026-01-01T00:00:00Z", "result": null, "replied": false}]}\n' > $L/dark.json
on m1; handled "no result" on "not finished" no; absent "T7 ... and nothing is done" $M
python3 "$script" status > "$T/out" 2>&1; got
has "T7 status says not finished" "$out" "no reply yet: m1 (on, 2026-01-01T00:00:00Z, not finished)"
for state in expired unreadable off; do
  new; case $state in expired) marker "$(at -60)" ;; unreadable) mkdir $L; echo x > $M ;; esac
  [ "$state" = off ] || cp $M "$T/keep"
  python3 "$script" status > "$T/out" 2>&1; got; same "T7 status: $state" "$first" "dark: $state"
  if [ "$state" = off ]; then absent "T7 status writes nothing" $L
  elif cmp -s $M "$T/keep"; then pass "T7 status leaves the $state marker byte for byte"
  else bad "T7 status changed the $state marker"; fi
done

# A request is recorded before it is acted on: during the fetch, and after a kill there.
# hang: the script in the background, its fetch waiting for ever in a helper that notes itself.
cat > "$T/hang.sh" <<'SH'
echo "$(ps -o pgid= -p $$ | tr -d ' ') $$" > "$HANG.new" && mv "$HANG.new" "$HANG"
exec sleep 60
SH
hang() {
  local i=0
  git remote set-url origin 'ssh://nobody@example.invalid/x.git'
  rm -f "$T/sign"; echo 'dark please' > "$T/in"
  HANG="$T/sign" GIT_SSH_COMMAND="sh '$T/hang.sh'" GIT_SSH_VARIANT=simple \
    python3 "$script" on --from op@example.invalid --message m1 < "$T/in" > "$T/out" 2> "$T/err" &
  bg=$!
  while [ ! -s "$T/sign" ] && kill -0 "$bg" 2>/dev/null && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i+1)); done
  if [ -s "$T/sign" ]; then read -r fetch_group helper < "$T/sign"; return 0; fi
  bad "$1 (the fetch did not start: $(cat "$T/out" "$T/err"))"; sweep; return 1
}
entry() { python3 -c 'import json
for one in json.load(open(".step-decisions/dark.json"))["requests"]: print(one["message"], one["result"])' 2>&1; }

new
if hang "T7 kill -9"; then
  same "T7 the request is recorded while it is carried out" "$(entry)" "m1 None"
  { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
  bg=""; sweep
  git remote set-url origin "$R/origin.git"
  on m1; handled "the same message after a kill -9" on "not finished" no
  absent "T7 ... does not switch dark mode on" $M
fi

# Ended with SIGTERM, the script takes its fetch and the helper with it.
new
if hang "SIGTERM"; then
  { kill -TERM "$bg"; wait "$bg"; } 2>/dev/null
  bg=""; i=0
  while { kill -0 "$helper" || kill -0 -- "-$fetch_group"; } 2>/dev/null && [ "$i" -lt 50 ]; do
    sleep 0.1; i=$((i+1))
  done
  if { kill -0 "$helper" || kill -0 -- "-$fetch_group"; } 2>/dev/null
  then bad "SIGTERM leaves git fetch or its helper"; else pass "SIGTERM ends git fetch and its helper"; fi
  sweep
fi

# A character that stdout cannot print does not lose the list.
new; mkdir $L; printf '{"v": 1, "requests": [{"kind": "on", "message": "m\\u00e9", "turn": null, "words": "w", "time": "2026-01-01T00:00:00Z", "result": null, "replied": false}]}\n' > $L/dark.json
PYTHONIOENCODING=ascii python3 "$script" status > "$T/out" 2> "$T/err"; status=$?; got
same "status with an ASCII stdout: exit 0" "$status" 0
has "status ... still lists a request with another letter in its id" "$out" 'no reply yet: m\xe9 (on, '

# ---- T8: files ----
new; echo nothing > .gitignore; commit; push; on m1; refused "T8 unattended_log is not ignored" "not ignored"
absent "T8 ... nothing written" $L
same "T8 ... git status is clean" "$(git status --porcelain)" ""
partly() { new; printf '%s\n' "$@" > .gitignore; commit; push; }
partly '.step-decisions/*.json*' '.step-decisions/DARK' '.step-decisions/DARK.tmp'; on m1; refused "T8 the log is not ignored" ".md is not ignored"
partly '.step-decisions/*.json*' '.step-decisions/*.md' '.step-decisions/*.tmp'; on m1
refused "T8 the marker is not ignored" "$M is not ignored"
partly '.step-decisions/*.json*' '.step-decisions/*.md' '.step-decisions/DARK'; on m1
refused "T8 the marker's neighbour is not ignored" "$M.tmp is not ignored"
# Where the request cannot be recorded, nothing is done.
for kind in on off; do
  partly '.step-decisions/*' '!.step-decisions/dark.json'
  [ "$kind" = on ] || marker "$(at 3600)"
  [ ! -e $M ] || cp $M "$T/keep"
  "$kind" m1
  if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $out == *"dark.json is not ignored"* ]] &&
     [ ! -e $L/dark.json ] && [ -z "$(logs)" ] &&
     if [ "$kind" = on ]; then [ ! -e $M ]; else cmp -s $M "$T/keep"; fi
  then pass "T8 $kind that cannot be recorded does nothing"; else bad "T8 $kind unrecorded ($status: $out $err)"; fi
done
for damage in 'not json' '{"v": 1}' '{"v": 2, "requests": []}' '{"v": 1, "requests": [{}]}'; do
  for kind in on off; do
    new; mkdir $L; printf '%s\n' "$damage" > $L/dark.json; marker "$(at -60)"; cp $M "$T/keep"
    "$kind" m1
    if [ "$status" = 1 ] && [ "$first" = refused ] && [[ $out == *"is damaged"* ]] &&
       [ "$(cat $L/dark.json)" = "$damage" ] && cmp -s $M "$T/keep" && [ -z "$(logs)" ]
    then pass "T8 $kind with a damaged file [$damage]"; else bad "T8 $kind [$damage] ($out $err)"; fi
  done
done
new; mkdir -p $M.tmp; on m1; refused "T8 the marker cannot be written" "cannot write the marker"
# The same when the neighbour is written and the move onto the marker fails.
new; echo 'dark please' | python3 -c 'import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
import dark
move = os.replace
def replace(source, target):
    if os.path.basename(target) == "DARK" and os.path.isfile(source):
        raise OSError("the move failed")
    move(source, target)
os.replace = replace
sys.exit(dark.main(sys.argv[2:]))' "$here/scripts" on --from op@example.invalid --message m1 > "$T/out" 2> "$T/err"
status=$?; got
refused "T8 the move onto the marker fails" "cannot write the marker: the move failed"
absent "T8 ... and no DARK.tmp is left" $M.tmp
[ -z "$(find "$here/scripts" -name __pycache__ -newer "$T/tmpl")" ] \
  && pass "the script writes no cache into the plugin" || bad "a __pycache__ was written"

[ "$fails" -eq 0 ] && echo "dark: all checks passed" || { echo "dark: $fails failed"; exit 1; }
