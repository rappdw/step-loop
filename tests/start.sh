#!/usr/bin/env bash
# Tests scripts/start.py: may the session's agent start a run, and can a step start.
# Git, the script and the processes are real; origin is a bare repository here, and the
# commands of step_ready are made up. The command for `allowed` is read from the skill
# agent-start. Writes only to a temp directory, which it removes. Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/scripts/start.py"
skill="$here/skills/agent-start/SKILL.md"

T="$(cd "$(mktemp -d)" && pwd -P)"
# Whatever a case started and left behind goes with the temp directory.
cleanup() {
  local f
  for f in "$T"/*/pid "$T"/*/*/pid; do [ ! -s "$f" ] || kill -KILL "$(cat "$f")" 2>/dev/null; done
  rm -rf "$T"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
mkdir "$T/home"
export HOME="$T/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES="$T"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OPTIONAL_LOCKS XDG_CONFIG_HOME GIT_SSH GIT_SSH_COMMAND
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX http_proxy https_proxy HTTPS_PROXY ALL_PROXY all_proxy
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted: $3; got: $2)"; fi; }
has()  { case $2 in *"$3"*) pass "$1" ;; *) bad "$1 (no '$3' in: $2)" ;; esac; }

# ---- the skill's command ----
[ "$(grep -c '^!`.*`$' "$skill")" = 1 ] || { echo "FAIL: not one command line in $skill"; exit 1; }
command="$(sed -n 's/^!`\(.*\)`$/\1/p' "$skill")"
rules="$(sed -n 's/^  - Bash(\(.*\))$/\1/p' "$skill")"
same "T11 the skill's command is the one that its allowed-tools allows" "$command" "$rules"

# ---- a template: origin, and a clone on build ----
# front <lines>: a STEP-LOOP.md with them in its front matter, under integration_branch: build.
front() { printf -- '---\nintegration_branch: build\n%s\n---\n\nProse.\n' "$1"; }
git init -q --bare "$T/tmpl/origin.git"
git init -q "$T/tmpl/work"; cd "$T/tmpl/work" || exit 1
git config user.email t@example.invalid; git config user.name t; git config commit.gpgsign false
git symbolic-ref HEAD refs/heads/build
front 'agent_start: true' > STEP-LOOP.md
echo code > src.txt; mkdir sub; echo x > sub/x
git add .; git commit -qm init
git remote add origin "$T/tmpl/origin.git"; git push -q origin build:build

n=0
new() { n=$((n+1)); R="$T/$n"; cp -Rp "$T/tmpl" "$R"; cd "$R/work" || exit 1
        git remote set-url origin "$R/origin.git"; }
commit() { git add -A; git commit -qm change; }
push() { git push -q origin "HEAD:${1:-build}"; }
# published <content>: what STEP-LOOP.md is on build, here and on origin.
published() { printf '%s\n' "$1" > STEP-LOOP.md; commit; push; }

# allow <dir of the plugin>: the skill's command, as the skill has it.
allow() { CLAUDE_PLUGIN_ROOT="${1:-$here}" bash -c "$command" > "$T/out" 2> "$T/err" < /dev/null
          status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"; }
allowed() {
  allow
  if [ "$status" = 0 ] && [ "$out" = "allowed: agent_start is true in STEP-LOOP.md on origin/build" ]
  then pass "$1"; else bad "$1 (exit $status; $out $err)"; fi
}
# denied <label> <words of the reason> [dir of the plugin]
denied() {
  allow "${3:-}"
  if [ "$status" = 1 ] && [ -z "$out" ] && [[ $err == "step-loop start: "*"$2"* ]]
  then pass "$1"; else bad "$1 (exit $status; out: $out; err: $err)"; fi
}
# state: all of the checkout, its refs too, but the one ref that the fetch may move.
state() { git status --porcelain; git symbolic-ref HEAD; git rev-parse HEAD
          git for-each-ref | grep -v 'refs/remotes/origin/build$'; }

# ---- T1: allowed ----
new; git tag v1; git push -q origin v1; git tag -d v1 > /dev/null
before="$(state)"; allowed "T1 true, pushed to the integration branch"
same "T1 nothing of the checkout changes" "$(state)" "$before"
new; published "$(front 'agent_start: true   # the operator says so')"; allowed "T1 with a remark"
new; published "$(front 'agent_start: true' | awk '{ printf "%s\r\n", $0 }')"; allowed "T1 with CRLF line ends"
new; cd sub || exit 1; allowed "T1 from a subdirectory"
new; git checkout -q -b step-09-x; front '' > STEP-LOOP.md; commit; before="$(state)"
allowed "T1 from a branch whose own file lacks the key"
same "T1 and that branch stays as it is" "$(state)" "$before"
new; published "$(front '')"
git clone -q -b build "$R/origin.git" "$R/other"
( cd "$R/other" && git config user.email o@example.invalid && git config user.name o &&
  front 'agent_start: true' > STEP-LOOP.md && commit && push )
allowed "T1 the key that only origin has yet"
new; git clone -q -b build "$R/origin.git" "$R/other"
( cd "$R/other" && git config user.email o@example.invalid && git config user.name o &&
  git commit -q --amend -m rewritten && git push -q -f origin build:build )
allowed "T1 origin's branch was rewritten since the last fetch here"

# ---- T2: values ----
value() { new; published "$(front "$2")"; denied "T2 $1" "$3"; }
value "missing" 'gate: "true"' "agent_start is missing"
value "empty" 'agent_start:' "is empty, not true"
value "false" 'agent_start: false' "is false, not true"
value "in double quotes" 'agent_start: "true"' "is true, in quotes, not true"
value "in single quotes" "agent_start: 'true'" "is true, in quotes, not true"
value "True" 'agent_start: True' "is True, not true"
value "yes" 'agent_start: yes' "is yes, not true"
value "true#x" 'agent_start: true#x' "is true#x, not true"
value "two words" 'agent_start: true false' "is true false, not true"
value "an indented line after it" $'agent_start: true\n  and more' "cannot be read"
value "twice" $'agent_start: true\nagent_start: false' "twice"
value "no space after the colon" 'agent_start:true' "cannot be read"
value "a space before the colon" 'agent_start : true' "cannot be read"

# ---- T3: places ----
new; published "$(front ''; echo 'agent_start: true')"; denied "T3 only in the prose" "agent_start is missing"
new; published "$(front $'other:\n  agent_start: true')"; denied "T3 only under another key" "agent_start is missing"
new; published $'integration_branch: build\nagent_start: true'; denied "T3 no front matter" "no front matter"
new; published $'heading\nintegration_branch: build\nagent_start: true\n---'
denied "T3 a first line that is not ---, with one further down" "no front matter"
new; published $'---\nintegration_branch: build\nagent_start: true'
denied "T3 a front matter that never closes" "no front matter"

# ---- T4: not committed there ----
new; published "$(front '')"; front 'agent_start: true' > STEP-LOOP.md
denied "T4 an uncommitted edit" "changes that are not committed"
git add STEP-LOOP.md; denied "T4 a staged edit" "changes that are not committed"
new; front $'agent_start: true\ngate: "x"' > STEP-LOOP.md
denied "T4 any uncommitted change, the key being there" "changes that are not committed"
new; published "$(front '')"; front 'agent_start: true' > STEP-LOOP.md; commit
denied "T4 a commit on build that is not pushed" "agent_start is missing"
new; published "$(front '')"; git checkout -q -b other; front 'agent_start: true' > STEP-LOOP.md; commit; push other
denied "T4 another branch's version, checked out and pushed" "agent_start is missing"
new; git rm -q --cached STEP-LOOP.md; git commit -qm untrack
denied "T4 an untracked file" "is not committed"

# ---- T5: origin ----
new; git fetch -q origin; git clone -q -b build "$R/origin.git" "$R/other"
( cd "$R/other" && git config user.email o@example.invalid && git config user.name o &&
  front '' > STEP-LOOP.md && commit && push )
denied "T5 taken out on origin, not yet here" "agent_start is missing"
# A pushed branch with the key, whose file names build and not itself.
new; git checkout -q -b other; git commit -q --allow-empty -m other; push other; git checkout -q build
published "$(front '')"
printf -- '---\nintegration_branch: other\n---\n' > STEP-LOOP.md
denied "T5 an uncommitted edit that names another branch" "changes that are not committed"
commit; denied "T5 a local commit that names another branch" "does not name other"
new; git remote remove origin; denied "T5 no origin" "git fetch:"
new; printf -- '---\nintegration_branch: nowhere\n---\n' > STEP-LOOP.md; commit
denied "T5 a branch that origin lacks" "git fetch:"
new; printf -- '---\nagent_start: true\n---\n' > STEP-LOOP.md; commit; push
denied "T5 no integration_branch" "names no branch"
new; git remote set-url origin 'https://user:sekrit-password@127.0.0.1:1/x.git'
export no_proxy=127.0.0.1; denied "T5 an origin that cannot be reached" "git fetch:"; unset no_proxy
case $err in *sekrit-password*) bad "T5 the password of origin's address is shown" ;;
             *) pass "T5 the password of origin's address is not shown" ;; esac

# ---- a copy of the script with a short time limit ----
mkdir "$T/short"; cp -R "$here/scripts" "$T/short/scripts"
sed 's/^LIMIT = 60$/LIMIT = 2/' "$here/scripts/start.py" > "$T/short/scripts/start.py"
[ "$(diff "$here/scripts/start.py" "$T/short/scripts/start.py" | grep -c '^>')" = 1 ] \
  || { echo "FAIL: no line 'LIMIT = 60' in scripts/start.py"; exit 1; }

new; git remote set-url origin 'ssh://nobody@example.invalid/x.git'
export GIT_SSH_COMMAND='sleep 8 #'; SECONDS=0
denied "T5 a fetch that does not end" "did not end within 2 seconds" "$T/short"
unset GIT_SSH_COMMAND
[ "$SECONDS" -lt 7 ] && pass "T5 and it is given up at the limit" || bad "T5 the fetch took ${SECONDS}s"

# ---- ready ----
# ready [number]: sets status, out, first and why, and counts the lines that could be first.
ready() { python3 "$script" ready "${1-09}" > "$T/out" 2> "$T/err" < /dev/null; status=$?; read_reply; }
short() { python3 "$T/short/scripts/start.py" ready 09 > "$T/out" 2> "$T/err" < /dev/null; status=$?
          read_reply; }
read_reply() { out="$(cat "$T/out")"; err="$(cat "$T/err")"; first="$(head -n 1 "$T/out")"
               why="$(sed -n 2p "$T/out")"; firsts="$(grep -cE '^(ready|held|stop)$' "$T/out")"; }
# cmd <the line's value>: a repository on a step's branch, whose step_ready is that.
cmd() { new; front "step_ready: $1" > STEP-LOOP.md; }
# is <label> <first> <exit> [why]
is() {
  if [ "$first" = "$2" ] && [ "$status" = "$3" ] && [ "$firsts" = 1 ] &&
     { [ $# -lt 4 ] || [ "$why" = "why: $4" ]; }
  then pass "$1"; else bad "$1 (wanted $2, $3 ${4:-}; exit $status: $out $err)"; fi
}

# T6: outcomes
cmd '"exit 0"'; ready; is "T6 exit 0" ready 0 "step_ready gave exit 0"
cmd '"exit 1"'; ready; is "T6 exit 1" held 1 "step_ready gave exit 1"
same "T6 without output" "$(sed -n 3p "$T/out")" "output: none"
cmd '"exit 2"'; ready; is "T6 exit 2" stop 2 "step_ready gave exit 2"
cmd '"no-such-command-here <NN>"'; ready; is "T6 a missing command" stop 2 "step_ready gave exit 127"
cmd '"kill -TERM $$"'; ready; is "T6 a signal" stop 2 "step_ready was ended by signal 15"
new; front 'gate: "true"' > STEP-LOOP.md; ready; is "T6 no key" ready 0 "step_ready is not set"
for v in '' '""' "''" 'null' '~' '   # none yet'; do
  cmd "$v"; ready; is "T6 the value [$v]" ready 0 "step_ready is not set"
done
cmd '"null"'; ready; is "T6 a quoted null is a command" stop 2 "step_ready gave exit 127"

# T7: the number
cmd "'echo \"<NN> and <NN>\"; exit 1'"; ready 09a; is "T7 the number" held 1
has "T7 every <NN> is replaced" "$out" $'\n  09a and 09a'
cmd '"touch ran <NN>"'
for number in 'x;y' '9;touch ran' '' 'a9' '09 '; do
  ready "$number"; is "T7 the number [$number]" stop 2
done
[ ! -e ran ] && pass "T7 with such a number the command is not run" || bad "T7 the command ran"
cmd '"pwd -P; exit 1"'; cd sub || exit 1; ready; has "T7 it runs at the root" "$out" $'\n  '"$R/work"

# T8: the value
cmd 'echo plain <NN>   # a remark'; ready; is "T8 plain" ready 0; has "T8 plain: the command" "$out" $'\n  plain 09'
cmd '"echo \"b  c\"" # a remark'; ready; is "T8 double quotes" ready 0; has "T8 the escapes" "$out" $'\n  b  c'
cmd "'echo ''d # e'''  # a remark"; ready; is "T8 single quotes" ready 0; has "T8 their quotes and #" "$out" $'\n  d # e'
for v in '[a]' '{a: b}' '>' '|' '[ -d / ]' '! false' '"exit 0' '"exit 0"x' $'exit 0\n  and more' \
         $'\n  - exit 1' $'\n- exit 1'; do
  cmd "$v"; ready
  is "T8 cannot be read: $(printf '%s' "$v" | tr '\n' '/')" stop 2 "step_ready in STEP-LOOP.md cannot be read"
done
cmd $'exit 0\nstep_ready: exit 1'; ready
is "T8 the key twice" stop 2 "step_ready is in STEP-LOOP.md twice"
new; rm STEP-LOOP.md; ready; is "T8 no STEP-LOOP.md" stop 2
mkdir "$T/plain"; cd "$T/plain" || exit 1; ready; is "T8 no repository" stop 2

# T9: time
# gone <label>: the process that the command noted in ./pid is no longer there.
gone() {
  local i=0 pid
  pid="$(cat pid 2>/dev/null)"
  [ -n "$pid" ] || { bad "$1 (no pid was noted)"; return; }
  while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 30 ]; do sleep 0.1; i=$((i+1)); done
  if kill -0 "$pid" 2>/dev/null; then bad "$1 (process $pid is left)"; kill -KILL "$pid"; else pass "$1"; fi
  rm pid
}
soon() { if [ "$SECONDS" -le "$2" ]; then pass "$1"; else bad "$1 (${SECONDS}s)"; fi; }
limit="step_ready did not end within 2 seconds"
cmd "'echo \$\$ > pid; echo waiting; exec sleep 8'"; SECONDS=0; short
is "T9 a command that sleeps" stop 2 "$limit"; soon "T9 ... is given up" 6; gone "T9 ... and is ended"
has "T9 its output until then" "$out" $'\n  waiting'
cmd "\"trap '' TERM; sleep 8 & echo \$! > pid; wait\""; SECONDS=0; short
is "T9 a child that ignores TERM" stop 2 "$limit"; soon "T9 ... is given up" 6; gone "T9 ... and is ended"
# It ends by itself after 8 seconds, so that a lost time limit cannot hang the test.
cmd "'echo \$\$ > pid; while [ \$SECONDS -lt 8 ]; do echo again; done'"; SECONDS=0; short
is "T9 a command that prints for ever" stop 2 "$limit"; soon "T9 ... is given up" 6; gone "T9 ... and is ended"
cmd "'sleep 8 & echo \$! > pid; echo started'"; SECONDS=0; ready
is "T9 a command that leaves a child behind" ready 0; soon "T9 ... does not wait for it" 5
gone "T9 ... and the child is ended"
# A child in a session of its own is out of reach: the reply must not wait for it.
cat > "$T/away.py" <<'PY'
import os, time
os.setsid()
with open("pid", "w") as file:
    file.write(str(os.getpid()))
time.sleep(12)
PY
cmd "'python3 \"$T/away.py\" & while [ ! -s pid ]; do sleep 0.1; done'"; SECONDS=0; ready
is "T9 a child that left the group and keeps the pipe" ready 0; soon "T9 ... does not hold up the reply" 8
kill -KILL "$(cat pid)" 2>/dev/null; rm pid
cmd "'echo \$\$ > pid; exec sleep 8'"
python3 "$script" ready 09 > "$T/out" 2>&1 & asking=$!
i=0; while [ ! -s pid ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i+1)); done
kill -TERM "$asking"; wait "$asking" 2>/dev/null
gone "T9 ending the script ends the command"

# T10: output
cmd "'echo to-stdout; echo to-stderr >&2; exit 1'"; ready; is "T10 both streams" held 1
has "T10 stdout is shown" "$out" $'\n  to-stdout'; has "T10 stderr is shown" "$out" $'\n  to-stderr'
cmd "'echo ready; exit 1'"; ready; is "T10 a command that prints ready" held 1
has "T10 its word is indented" "$out" $'output:\n  ready'
cmd "'printf \"a\\033[31mred\\tx\\r\\n\"; exit 1'"; ready
has "T10 an unprintable character is replaced, a tab is not" "$out" $'\n  a?[31mred\tx'
cmd "'seq 1 30; exit 1'"; ready
same "T10 the last 20 lines" "$(sed -n '4,$p' "$T/out")" "$(seq 11 30 | sed 's/^/  /')"
same "T10 and that it was cut is said" "$(sed -n 3p "$T/out")" "output: (cut, only the end)"
cmd "'seq 1 20; exit 1'"; ready; same "T10 20 lines are not cut" "$(sed -n 3p "$T/out")" "output:"
cmd "\"printf '%09999d\\n' 7; exit 1\""; ready
same "T10 at most 4000 bytes" "$(sed -n '4,$p' "$T/out" | wc -c | tr -d ' ')" 4002
same "T10 ... and that it was cut is said" "$(sed -n 3p "$T/out")" "output: (cut, only the end)"
cmd "'printf \"caf\\303\\251\\n\"; exit 1'"
export LC_ALL=C PYTHONUTF8=0 PYTHONCOERCECLOCALE=0; ready; unset LC_ALL PYTHONUTF8 PYTHONCOERCECLOCALE
is "T10 a letter that the locale lacks" held 1
has "T10 ... is still shown in some form" "$out" $'\n  caf'
cmd '"cat; exit 1"'
echo typed-at-us | python3 "$script" ready 09 > "$T/out" 2> "$T/err"; status=$?; read_reply
is "T10 a command that reads its input" held 1
same "T10 ... gets nothing" "$(sed -n 3p "$T/out")" "output: none"

# ---- usage ----
for args in "" "ready" "ready 09 10" "allowed now" "other"; do
  # shellcheck disable=SC2086
  python3 "$script" $args > "$T/out" 2> "$T/err"; status=$?
  if [ "$status" = 2 ] && [ ! -s "$T/out" ] && grep -q 'start.py ready' "$T/err"
  then pass "usage: [$args]"; else bad "usage: [$args] (exit $status)"; fi
done
[ -z "$(find "$here/scripts" -name __pycache__ -newer "$T/tmpl")" ] \
  && pass "the script writes no cache into the plugin" || bad "a __pycache__ was written"

[ "$fails" -eq 0 ] && echo "start: all checks passed" || { echo "start: $fails failed"; exit 1; }
