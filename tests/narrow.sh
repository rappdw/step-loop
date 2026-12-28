#!/usr/bin/env bash
# Checks the function /step-loop:step uses to decide whether a recheck may be narrow.
# narrow(), snap() and fp() are read from skills/step/SKILL.md itself, so the test
# cannot drift from the skill. Runs anywhere git and bash run (Linux, macOS); writes
# only to a temp directory, which it removes.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
skill="$here/skills/step/SKILL.md"
block() { # block <first line, regex> <last line, regex>
  awk -v from="$1" -v to="$2" '$0 ~ from{on=1} on{print} on && $0 ~ to{found=1; exit}
    END{exit !found}' "$skill" | sed 's/^       //'
}
for name in narrow snap fp; do
  case $name in
    narrow) from='^       narrow[(][)] [(]'; to='&& echo narrow [|][|] echo [a-z]+ [)]$' ;;
    snap)   from='^       snap[(][)] [(]';   to='echo "[$]t" [)]$' ;;
    fp)     from='^       fp[(][)] [(] set -o pipefail'; to='[|][|] echo unknown [)]$' ;;
  esac
  src="$(block "$from" "$to")" || { echo "FAIL: no $name() block found in skills/step/SKILL.md"; exit 1; }
  eval "$src"
done

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CEILING_DIRECTORIES="$T"
W="$T/a repo"
mkdir "$W" "$T/outside"
cd "$W"; git init -q
git config user.email t@example.invalid; git config user.name t
git config commit.gpgsign false
mkdir -p src tests docs/guide steps lib/deep
echo 'print(1)' > src/a.py; printf 'one\ntwo\nthree\n' > src/b.py
echo t > tests/t.sh; echo old > tests/old.sh
echo readme > README.md; echo guide > docs/guide/g.md; echo plan > steps/01.md
echo x > lib/deep/a_test.py
git add .; git commit -qm init
git branch build
git checkout -qb step-01-x
base="$(git rev-parse HEAD)"

# Round 1 changes source and leaves untracked files, so that "since the last round"
# differs from "since the last commit".
echo 'print(2)' >> src/a.py; echo new > src/new.py; echo new > tests/new.sh
r1="$(snap)"
cp -Rp "$W" "$T/round1"
fresh() { cd "$T"; rm -rf "$W"; cp -Rp "$T/round1" "$W"; cd "$W"; }

fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { # same <label> <wanted> <got>
  if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted '$2'; got '$3')"; fi
}
LISTS=('tests/**' '**/*_test.*' '*.md' 'docs/guide/')
# ask <paths of full_recheck_paths>... : the answer for the trees base, round 1, now
ask() { narrow "$@" -- "${LISTS[@]}" -- "$base" "$r1" "$(snap)"; }
after() { # after <label> <wanted> <change> [full_recheck_paths...]
  local label="$1" want="$2" change="$3"; shift 3
  fresh; eval "$change"
  same "$label" "$want" "$(ask "$@" 2>&1)"
}

after "1a edited test"                  narrow 'echo e >> tests/t.sh'
after "1a deleted tracked test"         narrow 'rm tests/old.sh'
after "1a deleted untracked test"       narrow 'rm tests/new.sh'
after "1a renamed test"                 narrow 'mv tests/t.sh tests/t2.sh'
after "1a renamed test with git mv"     narrow 'git mv tests/t.sh tests/t2.sh'
after "1b new test in a deep directory" narrow 'mkdir -p tests/a/b; echo c > tests/a/b/c'
after "1b top-level **/ match"          narrow 'echo c > top_test.py'
after "1b deep **/ match"               narrow 'echo e >> lib/deep/a_test.py'
after "1c documents"                    narrow 'echo e >> README.md; echo e >> docs/guide/g.md'
after "1c files in steps/"              narrow 'echo e >> steps/01.md; echo n > steps/02.md'
after "1d nothing changed"              narrow ':'
after "1d space and newline in a name"  narrow 'echo c > "$(printf "tests/a b\nc")"'

after "2a tracked source edited"        full 'echo e >> src/b.py'
after "2a untracked source edited"      full 'echo e >> src/new.py'
after "2a source added"                 full 'echo e > src/add.py'
after "2a source deleted"               full 'rm src/b.py'
after "2a source made executable"       full 'chmod +x src/b.py'
after "2a source edited with a test"    full 'echo e >> src/b.py; echo e >> tests/t.sh'
after "2b source into tests, git mv"    full 'git mv src/b.py tests/b.py'
after "2b source into tests, mv"        full 'mv src/b.py tests/b.py'
after "2b test into source"             full 'mv tests/t.sh src/t.sh'
after "2c markdown below the top level" full 'echo e > src/x.md'
after "2c a directory like tests"       full 'mkdir testsx; echo e > testsx/a'
after "2c a directory like steps"       full 'mkdir stepsx; echo e > stepsx/a'
after "2c a file like steps"            full 'echo e > steps.py'

# A submodule that .gitmodules says to ignore. The trees are built by hand, because a
# newer git may leave such a submodule out of "git add -A".
fresh
printf '[submodule "s"]\n\tpath = src/sub\n\turl = ./s\n\tignore = all\n' > .gitmodules
s="$(snap)"
moved() { ( export GIT_INDEX_FILE="$T/index"; rm -f "$GIT_INDEX_FILE"; git read-tree "$s" &&
  git update-index --add --cacheinfo "160000,$1,src/sub" && git write-tree ); }
m1="$(moved 1111111111111111111111111111111111111111)"
m2="$(moved 2222222222222222222222222222222222222222)"
same "2d a moved submodule that is ignored" full "$(narrow -- "${LISTS[@]}" -- "$base" "$m1" "$m2" 2>&1)"

# What it cannot tell. Every one of these follows a change that is otherwise narrow.
fresh; echo e >> tests/t.sh; r2="$(snap)"
no=1234567812345678123456781234567812345678
is_full() { local label="$1"; shift; same "$label" full "$(narrow "$@" 2>/dev/null)"; }
same "3 the change used below is narrow" narrow "$(narrow -- "${LISTS[@]}" -- "$base" "$r1" "$r2")"
for v in unknown "$no"; do
  is_full "3a $v as the base"    'db/**' -- "${LISTS[@]}" -- "$v" "$r1" "$r2"
  is_full "3a $v as round 1"     -- "${LISTS[@]}" -- "$base" "$v" "$r2"
  is_full "3a $v as this round"  -- "${LISTS[@]}" -- "$base" "$r1" "$v"
done
is_full "3a unknown as an older round" -- "${LISTS[@]}" -- "$base" unknown "$r1" "$r2"
is_full "3a an empty base"             -- "${LISTS[@]}" -- "" "$r1" "$r2"
is_full "3b a first round"             -- "${LISTS[@]}" -- "$r1" "$r2"
is_full "3b no arguments"
is_full "3b a list left out"           -- "$base" "$r1" "$r2"
same "3b outside a repository" full "$(cd "$T/outside" &&
  narrow -- "${LISTS[@]}" -- "$base" "$r1" "$r2" 2>/dev/null)"
is_full "3c an empty full_recheck path" "" -- "${LISTS[@]}" -- "$base" "$r1" "$r2"
is_full "3c an empty pattern"           -- "${LISTS[@]}" "" -- "$base" "$r1" "$r2"
is_full "3c a ! pattern"                -- "${LISTS[@]}" '!x' -- "$base" "$r1" "$r2"
is_full "3c a brace list"               'src/*.{py,rb}' -- "${LISTS[@]}" -- "$base" "$r1" "$r2"
for p in /src ./src; do
  is_full "3c $p in full_recheck_paths"  "$p" -- "${LISTS[@]}" -- "$base" "$r1" "$r2"
  is_full "3c $p in the other list"      -- "${LISTS[@]}" "$p" -- "$base" "$r1" "$r2"
done

# Every form an entry can take. Round 1 adds a migration; only a test changes after it.
fresh; mkdir -p svc/db/migrations; echo 'select 1' > svc/db/migrations/1.sql; g1="$(snap)"
echo e >> tests/t.sh; g2="$(snap)"
entry() { # entry <label> <wanted> <full_recheck_paths entry>
  same "$1 '$3'" "$2" "$(narrow "$3" -- "${LISTS[@]}" -- "$base" "$g1" "$g2" 2>&1)"
}
# Entries that name the changed file, or a directory above it.
for p in svc/db/migrations/1.sql 'svc/*/migrations/1.sql' '**/1.sql' 'svc/d?/migrations/1.sql' \
         '**/migrations/*.sql' '*.sql' 's*1.sql'; do
  entry "7a a file" full "$p"
done
for p in svc svc/db/migrations 'svc/*/migrations' 'svc/d?/migrations' 'svc/db/migr*' \
         '**/migrations' '**/svc' '**/db/migrations' 'svc/**/migrations' '*/db' 's?c' 'svc/*tions' \
         'svc/**' '**' '**/migrations/**'; do
  entry "7b a directory" full "$p"
  entry "7b with a slash" full "$p/"
done
# Entries that name something else still give a narrow round.
for p in svc/web/ '**/seeds/' '**/seeds' 'svc/d?/seeds/' 'svc/db/migr' .github/ '**/*.sqlx' ..hidden; do
  entry "7c names nothing changed" narrow "$p"
done
# Forms that cannot be trusted to match what they name. None of these names a changed
# file, so only the refusal of the form gives "full". In either list.
for p in . ./ .. ../web web/. web/.. web/./a web/../a web//a web// / /web ./web \
         'web\a' ' web' 'web ' $'\tweb' $'web\t' 'web/[a]' 'web/{a,b}' '!web'; do
  entry "7d in full_recheck_paths" full "$p"
  is_full "7d in the other list '$p'" -- "${LISTS[@]}" "$p" -- "$base" "$g1" "$g2"
done
# The other lists: a directory with a wildcard is written with its slash.
only() { narrow -- "$1" -- "$base" "$r1" "$r2" 2>&1; }
fresh; echo e >> tests/t.sh; r2="$(snap)"
for p in tests tests/ '**/tests/' 't?sts/' 't*s/' 'tests/**' '**/tests/**'; do
  same "7e a test directory '$p'" narrow "$(only "$p")"
done
for p in '**/tests' 't?sts' 't*s' 'tes' 'sts/'; do
  same "7e not a test directory '$p'" full "$(only "$p")"
done

after "3d in tests/: a source change" full   'echo e >> src/b.py; cd tests'
after "3d in tests/: a test change"   narrow 'echo e >> tests/t.sh; cd tests'
after "3d in tests/: full_recheck"    full   'echo e >> tests/t.sh; cd tests' 'src/**'

# The caller's pathspec settings do not change the answer.
export GIT_LITERAL_PATHSPECS=1
after "3e GIT_LITERAL_PATHSPECS"      full 'echo e >> src/b.py'
unset GIT_LITERAL_PATHSPECS; export GIT_GLOB_PATHSPECS=1
after "3e GIT_GLOB_PATHSPECS"         full 'echo e >> tests/t.sh' '*.py'
unset GIT_GLOB_PATHSPECS; export GIT_NOGLOB_PATHSPECS=1
after "3e GIT_NOGLOB_PATHSPECS"       full 'echo e >> tests/t.sh' '*.py'
unset GIT_NOGLOB_PATHSPECS
# No directory here differs from another only in case, so this holds on macOS too.
LISTS+=('other/**'); export GIT_ICASE_PATHSPECS=1
after "3e GIT_ICASE_PATHSPECS"        full 'mkdir Other; echo e > Other/prod.py'
unset GIT_ICASE_PATHSPECS; unset "LISTS[${#LISTS[@]}-1]"

fresh; echo staged >> src/b.py; git add src/b.py; echo e >> tests/t.sh; echo u > untracked.txt
git status > /dev/null; fp > /dev/null  # let git refresh the index first
idx="$(git hash-object .git/index)"; st="$(git status --porcelain --ignored -uall)"; f="$(fp)"
ask 'src/**' > /dev/null
same "4a the index is untouched"     "$idx" "$(git hash-object .git/index)"
same "4a git status is unchanged"    "$st" "$(git status --porcelain --ignored -uall)"
same "4a the fingerprint is unchanged" "$f" "$(fp)"
[ "$f" != unknown ] && pass "4a the fingerprint is known" || bad "4a the fingerprint is known"

# full_recheck_paths. Round 1 changed src/a.py; only a test changes now.
for p in 'src/**' 'src/' '*.py'; do
  after "5a $p changed in an earlier round" full 'echo e >> tests/t.sh' "$p"
done
after "5b **/ matches the top level"   full 'echo e >> README.md' '**/README.md'
after "5b a test that is listed"       full 'echo e >> tests/t.sh' tests/t.sh
after "5c a listed path never changed" narrow 'echo e >> tests/t.sh' 'db/**'

fresh; mkdir db; echo select > db/m.sql; d2="$(snap)"
rm db/m.sql; d3="$(snap)"
echo e >> tests/t.sh; d4="$(snap)"
same "5d changed and put back" full \
  "$(narrow 'db/**' -- "${LISTS[@]}" -- "$base" "$r1" "$d2" "$d3" "$d4")"
same "5d the same without that round's snapshot" narrow \
  "$(narrow 'db/**' -- "${LISTS[@]}" -- "$base" "$r1" "$d3" "$d4")"

fresh; git add -A; git commit -qm step; echo e >> tests/t.sh
same "5e after a commit, from the merge base" full \
  "$(narrow 'src/**' -- "${LISTS[@]}" -- "$(git merge-base HEAD build)" "$r1" "$(snap)")"

# A step whose only change is a top-level README.md.
fresh; rm src/new.py tests/new.sh; git checkout -q src/a.py
echo one >> README.md; o1="$(snap)"; echo two >> README.md; o2="$(snap)"
same "6 ** rules narrow rounds out" full   "$(narrow '**' -- "${LISTS[@]}" -- "$base" "$o1" "$o2")"
same "6 and without it"             narrow "$(narrow -- "${LISTS[@]}" -- "$base" "$o1" "$o2")"
# A first round that changed only documents is still a full one.
same "3b a first round of documents only" full "$(narrow -- "${LISTS[@]}" -- "$base" "$o1")"

[ "$fails" -eq 0 ] && echo "narrow: all checks passed" || { echo "narrow: $fails failed"; exit 1; }
