#!/usr/bin/env bash
# Tests scripts/whats-new.py, which picks the upgrade notes for /step-loop:whats-new. The script
# and git are real; the plugin (its version and README) and the repository are made up, except in
# W9 and W10, which use this checkout. The line as init writes it, and the skill's command, are
# read from the skills. No model calls. Writes only to a temp directory, which it removes.
# Linux and macOS.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
init="$here/skills/init/SKILL.md"
skill="$here/skills/whats-new/SKILL.md"

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
trap 'exit 1' INT TERM
mkdir "$T/home"
export HOME="$T/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES="$T"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OPTIONAL_LOCKS XDG_CONFIG_HOME
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX
fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted: $3; got: $2)"; fi; }

# ---- a made-up plugin ----
# The sections stand out of order, on purpose.
P="$T/plugin"
mkdir -p "$P/.claude-plugin"
cp -R "$here/scripts" "$P/scripts"
rm -rf "$P/scripts/__pycache__"
plugin_version() { printf '{"name": "step-loop", "version": "%s"}\n' "$1" > "$P/.claude-plugin/plugin.json"; }
plugin_version 0.10.0
cat > "$P/README.md" <<'MD'
# A plugin

## Upgrading and versions

Text before the first notes.

### Upgrading to 0.4.0

Four.

### Upgrading to 0.10.0

Ten.

  ```
## no heading

### Upgrading to 0.9.9
  ```

#### A part of ten

Still ten.

### Upgrading to 0.5.0

Five.

```yaml
# a remark
key: value
```

# A top part

Not five.

### Upgrading to 0.6

No version.

### Upgrading to 0.7.0.1

No version either.

### Upgrading to 0.11.0

Eleven, which is not installed.

### Upgrading to 0.9.0

Nine.

## Another part

Not nine.
MD

note4='### Upgrading to 0.4.0

Four.'
note5='### Upgrading to 0.5.0

Five.

```yaml
# a remark
key: value
```'
note9='### Upgrading to 0.9.0

Nine.'
note10='### Upgrading to 0.10.0

Ten.

  ```
## no heading

### Upgrading to 0.9.9
  ```

#### A part of ten

Still ten.'

# ---- a made-up repository, with a README and a plugin.json of its own ----
R="$T/repo"
mkdir -p "$R/sub" "$R/.claude-plugin"
git init -q "$R"
printf '# Mine\n\n### Upgrading to 0.9.5\n\nMine.\n' > "$R/README.md"
printf '{"version": "9.9.9"}\n' > "$R/.claude-plugin/plugin.json"
echo x > "$R/sub/x"
# settings [lines of the front matter]: a STEP-LOOP.md. The prose has a line that is not one.
settings() {
  { printf -- '---\nstep_loop: 1\n'; [ $# = 0 ] || printf '%s\n' "$1"
    printf -- 'gate: "true"\n---\n\nProse.\nset_up_for: 0.1.0\n'; } > "$R/STEP-LOOP.md"
}
git -C "$R" add -A
git -C "$R" -c user.email=t@example.invalid -c user.name=t -c commit.gpgsign=false commit -qm init

# run [dir] [arguments]: the made-up plugin's script.
run() {
  local dir="$1"; shift
  ( cd "$dir" && python3 "$P/scripts/whats-new.py" "$@" ) > "$T/out" 2> "$T/err"
  status=$?; out="$(cat "$T/out")"; err="$(cat "$T/err")"
}
# join <parts>: the parts with one blank line between them.
join() { local all="$1"; shift; for part in "$@"; do all="$all"$'\n\n'"$part"; done; printf '%s' "$all"; }
# gives <label> <wanted output> [dir] [arguments]
gives() {
  local label="$1" wanted="$2" dir="${3:-$R}"
  if [ $# -gt 3 ]; then shift 3; else set --; fi
  run "$dir" "$@"
  if [ "$status" = 0 ] && [ "$out" = "$wanted" ] && [ -z "$err" ]
  then pass "$label"; else bad "$label (exit $status; err: $err; wanted:
$wanted
got:
$out)"; fi
}
# head_new <from> <notes>: the header of `new`.
head_new() { printf 'new\nfrom: %s\ninstalled: 0.10.0\nnotes: %s\nin: %s' "$1" "$2" "$P/README.md"; }
head_unknown() {
  printf 'unknown\nwhy: %s\ninstalled: 0.10.0\nnotes: 0.10.0, 0.9.0, 0.5.0, 0.4.0\nin: %s' "$1" "$P/README.md"
}

# ---- W1: the versions between ----
settings 'set_up_for: 0.4.0'
all="$(join "$(head_new 0.4.0 '0.10.0, 0.9.0, 0.5.0')" "$note10" "$note9" "$note5")"
gives "W1 from 0.4.0: every version after it, up to the installed one, newest first" "$all"
gives "W1 the same from a subdirectory" "$all" "$R/sub"
mkdir "$T/link"; ln -s "$P/scripts/whats-new.py" "$T/link/whats-new.py"
( cd "$R" && python3 "$T/link/whats-new.py" ) > "$T/out" 2> "$T/err"
same "W1 through a symlink: the plugin is where the script is" "$? $(cat "$T/out")" "0 $all"
settings 'set_up_for: "0.9.0"   # by hand'
gives "W1 from 0.9.0, in quotes and with a remark" "$(join "$(head_new 0.9.0 0.10.0)" "$note10")"
settings 'set_up_for: 0.5.1'
gives "W1 from 0.5.1, which has no notes" "$(join "$(head_new 0.5.1 '0.10.0, 0.9.0')" "$note10" "$note9")"

# ---- W2: the same version ----
settings 'set_up_for: 0.10.0'
gives "W2 the installed version" $'same\ninstalled: 0.10.0'
settings "set_up_for: '0.10.0'"
gives "W2 the installed version, in quotes" $'same\ninstalled: 0.10.0'

# ---- W3: an older plugin than recorded ----
for v in 0.11.0 0.10.1 1.0.0; do
  settings "set_up_for: $v"
  gives "W3 set up for $v" "$(printf 'older\nfrom: %s\ninstalled: 0.10.0' "$v")"
done

# ---- W4: a line that is missing or no version ----
rest="$(join "$note10" "$note9" "$note5" "$note4")"
unknown() { gives "W4 $1" "$(join "$(head_unknown "$2")" "$rest")"; }
settings
unknown "missing, though the prose has one" "set_up_for is missing in STEP-LOOP.md"
settings 'set_up_for:'
unknown "empty" "set_up_for in STEP-LOOP.md is no version: it is empty"
for v in latest 0.10 0.10.0.1 v0.10.0 0.010.0; do
  settings "set_up_for: $v"
  unknown "$v" "set_up_for in STEP-LOOP.md is no version: $v"
done
settings $'set_up_for: 0.4.0\nset_up_for: 0.5.0'
unknown "there twice" "set_up_for is in STEP-LOOP.md twice"

# ---- W5: --since ----
settings 'set_up_for: 0.10.0'
five="$(join "$(head_new 0.5.0 '0.10.0, 0.9.0')" "$note10" "$note9")"
gives "W5 --since goes before the line" "$five" "$R" --since 0.5.0
settings
gives "W5 --since where there is no line" "$five" "$R" --since 0.5.0
settings 'set_up_for: 0.4.0'
gives "W5 --since the installed version" $'same\ninstalled: 0.10.0' "$R" --since 0.10.0
usage() {
  run "$R" "${@:2}"
  if [ "$status" = 2 ] && [ -z "$out" ] && [[ $err == *"whats-new.py [--since X.Y.Z]"* ]]
  then pass "W5 usage: $1"; else bad "W5 usage: $1 (exit $status; out: $out; err: $err)"; fi
}
usage "no version after --since" --since
usage "--since what is no version" --since latest
usage "a version alone" 0.4.0
usage "one argument too many" --since 0.4.0 x
usage "another option" --other 0.4.0

# ---- W6: the installed version has no notes ----
plugin_version 0.10.1
settings 'set_up_for: 0.9.0'
gives "W6 notes of the version before, and word that there are none for the installed one" \
  "$(join "$(printf 'new\nfrom: 0.9.0\ninstalled: 0.10.1\nnotes: 0.10.0\nno notes for: 0.10.1\nin: %s' "$P/README.md")" "$note10")"
settings 'set_up_for: 0.10.0'
gives "W6 no notes at all" \
  "$(printf 'new\nfrom: 0.10.0\ninstalled: 0.10.1\nnotes: none\nno notes for: 0.10.1\nin: %s' "$P/README.md")"
plugin_version 0.10.0

# ---- W7: refusals ----
# refused <label> <reason> <dir>
refused() {
  run "$3"
  if [ "$status" = 1 ] && [ -z "$out" ] && [ "$err" = "step-loop whats-new: $2" ]
  then pass "$1"; else bad "$1 (exit $status; out: $out; err: $err)"; fi
}
mkdir "$T/none"; git init -q "$T/none/bare"
refused "W7 no STEP-LOOP.md" "there is no STEP-LOOP.md here" "$T/none/bare"
run "$T/none"
if [ "$status" = 1 ] && [ -z "$out" ] && [[ $err == "step-loop whats-new: git rev-parse: "*"not a git repository"* ]]
then pass "W7 no repository: git's reason"; else bad "W7 no repository (exit $status; $out $err)"; fi
settings 'set_up_for: 0.4.0'
plugin_version 1.0
refused "W7 the plugin's version is none" "the plugin's version is no X.Y.Z: 1.0" "$R"
plugin_version 0.10.0
mv "$P/README.md" "$T/README.kept"
run "$R"
mv "$T/README.kept" "$P/README.md"
# The words of the error are Python's; one line, the reason's start and the file are ours.
if [ "$status" = 1 ] && [ -z "$out" ] && [ "$(grep -c '' "$T/err")" = 1 ] &&
   [[ $err == "step-loop whats-new: cannot tell: "*"$P/README.md"* ]]
then pass "W7 the plugin has no README.md"; else bad "W7 the plugin has no README.md (exit $status; out: $out; err: $err)"; fi

# ---- W11: a character that the stream's encoding does not have ----
cp "$P/README.md" "$T/README.kept"
printf '### Upgrading to 0.10.0\n\nA \342\206\222 B\n' > "$P/README.md"
settings 'set_up_for: 0.9.0'
( cd "$R" && PYTHONIOENCODING=ascii:strict python3 "$P/scripts/whats-new.py" ) > "$T/out" 2> "$T/err"
same "W11 stdout: such a character in a note is written as an escape" "$? $(cat "$T/out")" \
  "0 $(head_new 0.9.0 0.10.0)"$'\n\n### Upgrading to 0.10.0\n\nA \\u2192 B'
mv "$T/README.kept" "$P/README.md"
# Python itself never makes stderr strict, and the script escapes what it quotes. So here its
# main is called with a strict stderr, which is written to afterwards.
python3 - "$P/scripts/whats-new.py" > "$T/out" 2> "$T/err" <<'PY'
import io, os, runpy, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(sys.argv[1]))
sys.stderr = io.TextIOWrapper(sys.__stderr__.buffer, encoding="ascii", errors="strict")
runpy.run_path(sys.argv[1])["main"](["--bad"])
print("\u2192", file=sys.stderr)
PY
same "W11 stderr: the same" "$? $(tail -n 1 "$T/err")" '0 \u2192'

# ---- W8: it writes nothing ----
# state: every file of the repository (but git's own) and of the plugin, and git's view.
state() { git -C "$R" status --porcelain --ignored
          find "$R" "$P" -name .git -prune -o -print | LC_ALL=C sort
          find "$R" "$P" -name .git -prune -o -type f -print | LC_ALL=C sort | while read -r f; do cksum "$f"; done; }
settings
before="$(state)"
run "$R"; run "$R" --since 0.4.0; run "$R" --since 0.10.0; run "$R" --since 0.11.0; run "$R" --bad
same "W8 the repository and the plugin are as before" "$(state)" "$before"
same "W8 no byte code was written into the plugin, in any case above" \
  "$(find "$P" -name __pycache__ -o -name '*.pyc')" ""

# ---- W9: what init and the example write is what the script reads; the skill's command ----
installed="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$here/.claude-plugin/plugin.json")"
real() { ( cd "$R" && python3 "$here/scripts/whats-new.py" "$@" ) 2> "$T/err"; }
same "W9 init's form has one line set_up_for" "$(grep -c '^set_up_for:' "$init")" 1
line="$(grep '^set_up_for:' "$init")"
case $line in
  *1.2.3*) settings "${line/1.2.3/$installed}"
           same "W9 init's line, with the installed version, is read as that" "$(real)" "same
installed: $installed" ;;
  *) bad "W9 init's line has no example 1.2.3: $line" ;;
esac
cp "$here/examples/sandy.STEP-LOOP.md" "$R/STEP-LOOP.md"
first="$(real | head -1)"
case $first in
  same | new) pass "W9 the example's line is read" ;;
  *) bad "W9 the example's line is read (first line: $first; $(cat "$T/err"))" ;;
esac
same "W9 the skill has one command for the script" "$(grep -c '^ \{4,\}python3 .*whats-new' "$skill")" 1
command="$(sed -n 's/^ \{4,\}\(python3 .*whats-new.*\)$/\1/p' "$skill")"
settings 'set_up_for: 0.4.0'
( cd "$R" && CLAUDE_PLUGIN_ROOT="$here" bash -c "$command" ) > "$T/out" 2> "$T/err"
same "W9 the skill's command runs" "$? $(head -1 "$T/out")" "0 new"

# ---- W10: the real README ----
settings
real --since 0.0.0 > "$T/out"
# From the first "### Upgrading to" to the next "## ", without the blank line before it.
slice="$(sed -n '/^### Upgrading to /,/^## /p' "$here/README.md" | sed '/^## /,$d')"
same "W10 every upgrade note of README.md, as it stands there" "$(sed '1,/^$/d' "$T/out")" "$slice"
same "W10 the newest is the version in plugin.json" \
  "$(sed -n 's/^notes: \([^,]*\).*/\1/p' "$T/out")" "$installed"
same "W10 and none is missing for it" "$(grep -c '^no notes for:' "$T/out")" 0
notes="$(sed -n 's/^notes: //p' "$T/out")"
case $notes in
  *"0.5.0, 0.4.0") pass "W10 and the oldest are those of 0.5.0 and 0.4.0" ;;
  *) bad "W10 and the oldest are those of 0.5.0 and 0.4.0 (notes: $notes)" ;;
esac
real --since 0.4.0 > "$T/out"
same "W10 from 0.4.0: the notes of 0.5.0 and not those of 0.4.0" \
  "$(grep -cx '### Upgrading to 0.5.0' "$T/out") $(grep -cx '### Upgrading to 0.4.0' "$T/out")" "1 0"

[ "$fails" = 0 ] && echo "whats-new: all checks passed" || { echo "whats-new: $fails FAILED"; exit 1; }
