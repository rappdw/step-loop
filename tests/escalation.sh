#!/usr/bin/env bash
# Checks the call /step-loop:step uses to decide whether a lite or trivial step changed a
# path in full_recheck_paths. The call, and narrow(), snap() and fp(), are read from
# skills/step/SKILL.md itself, so the test cannot drift from the skill. Runs anywhere git
# and bash run (Linux, macOS); writes only to a temp directory, which it removes.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
skill="$here/skills/step/SKILL.md"
block() { # block <indent> <first line, regex> <last line, regex>
  awk -v from="$2" -v to="$3" '$0 ~ from{on=1} on{print} on && $0 ~ to{found=1; exit}
    END{exit !found}' "$skill" | sed "s/^ \{$1\}//"
}
for name in narrow snap fp; do
  case $name in
    narrow) from='^       narrow[(][)] [(]'; to='&& echo narrow [|][|] echo [a-z]+ [)]$' ;;
    snap)   from='^       snap[(][)] [(]';   to='echo "[$]t" [)]$' ;;
    fp)     from='^       fp[(][)] [(] set -o pipefail'; to='[|][|] echo unknown [)]$' ;;
  esac
  src="$(block 7 "$from" "$to")" || { echo "FAIL: no $name() block found in skills/step/SKILL.md"; exit 1; }
  eval "$src"
done
call="$(block 6 '^      s=[$][(]snap[)]; narrow ' '"[$]s"$')" ||
  { echo "FAIL: no escalation call found in skills/step/SKILL.md"; exit 1; }

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CEILING_DIRECTORIES="$T"
W="$T/a repo"
mkdir "$W"
cd "$W"; git init -q
git config user.email t@example.invalid; git config user.name t
git config commit.gpgsign false
mkdir -p db src steps
echo 'select 1' > db/m.sql; echo 'print(1)' > src/a.py; echo plan > steps/00.md
git add .; git commit -qm init
git branch build
git checkout -qb step-01-x
cp -Rp "$W" "$T/start"

fails=0
same() { # same <label> <wanted> <got>
  if [ "$2" = "$3" ]; then echo "ok   $1"
  else echo "FAIL $1 (wanted '$2'; got '$3')"; fails=$((fails+1)); fi
}
# A fresh step, with its plan, as a real one has.
fresh() { cd "$T"; rm -rf "$W"; cp -Rp "$T/start" "$W"; cd "$W"; echo plan > steps/01.md; }
# ask <entry of full_recheck_paths>: the skill's call, with its two placeholders filled in
ask() {
  local c q="'$1'"
  c=$(printf '%s\n' "$call" | sed -e "s|<full_recheck_paths>|$q|" -e 's|<integration_branch>|build|')
  eval "$c"
}
after() { # after <label> <wanted> <entry> <change>
  fresh; eval "$4"
  same "$1" "$2" "$(ask "$3" 2>&1)"
}

after "E1 a listed file edited"        full   'db/**' 'echo e >> db/m.sql'
after "E1 a new untracked one"         full   'db/**' 'echo n > db/n.sql'
after "E1 one deleted"                 full   'db/**' 'rm db/m.sql'
after "E1 one moved out"               full   'db/**' 'mv db/m.sql src/m.sql'
after "E2 only other paths"            narrow 'db/**' 'echo e >> src/a.py; echo e >> steps/00.md'
after "E3 ** with only the plan"       full   '**'    ':'
after "E3 *.md with only the plan"     full   '*.md'  ':'
after "E4 committed, then another edit" full  'db/**' \
  'echo e >> db/m.sql; git add -A; git commit -qm step; echo e >> src/a.py'
after "E5 an entry it cannot read"     full   '[x]'   'echo e >> src/a.py'
fresh; echo e >> src/a.py
same "E5 an unknown snapshot" full "$(snap() { echo unknown; }; ask 'db/**' 2>&1)"
after "E6 a misspelt entry"            narrow 'dbb/**' 'echo e >> db/m.sql'

fresh; echo staged >> src/a.py; git add src/a.py; echo e >> db/m.sql; echo u > untracked.txt
git status > /dev/null; fp > /dev/null  # let git refresh the index first
idx="$(git hash-object .git/index)"; st="$(git status --porcelain --ignored -uall)"; f="$(fp)"
ask 'db/**' > /dev/null
same "E7 the index is untouched"       "$idx" "$(git hash-object .git/index)"
same "E7 git status is unchanged"      "$st" "$(git status --porcelain --ignored -uall)"
same "E7 the fingerprint is unchanged" "$f" "$(fp)"
if [ "$f" = unknown ]; then echo "FAIL E7 the fingerprint is unknown"; fails=$((fails+1)); fi

[ "$fails" -eq 0 ] && echo "escalation: all checks passed" || { echo "escalation: $fails failed"; exit 1; }
