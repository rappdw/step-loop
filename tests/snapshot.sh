#!/usr/bin/env bash
# Checks the working-tree snapshot /step-loop:step takes at each verify round.
# snap() and fp() are read from skills/step/SKILL.md itself, so the test cannot
# drift from the skill. Runs anywhere git and bash run (Linux, macOS); writes only
# to a temp directory, which it removes.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
skill="$here/skills/step/SKILL.md"
src="$(awk '/^       snap\(\) \(/{on=1} on{print} on&&/echo "\$t" \)$/{exit}' \
        "$skill" | sed 's/^       //')"
[ -n "$src" ] || { echo "FAIL: no snap() block found in skills/step/SKILL.md"; exit 1; }
eval "$src"
src="$(awk '/^       fp\(\) \( set -o pipefail/{on=1} on{print} on&&/\|\| echo unknown \)$/{exit}' \
        "$skill" | sed 's/^       //')"
[ -n "$src" ] || { echo "FAIL: no fp() block found in skills/step/SKILL.md"; exit 1; }
eval "$src"

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CEILING_DIRECTORIES="$T"
mkdir "$T/a repo" "$T/outside"
cd "$T/a repo"; git init -q
git config user.email t@example.invalid; git config user.name t
git config commit.gpgsign false
mkdir sub
printf '*.log\n' > .gitignore
echo a > a.txt; echo gone > gone.txt; echo inner > sub/inner.txt
echo 'tracked though ignored' > kept.log
git add .; git add -f kept.log; git commit -qm init

fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
same() { # same <label> <wanted> <got>
  if [ "$2" = "$3" ]; then pass "$1"; else bad "$1 (wanted '$2'; got '$3')"; fi
}

same "1 clean tree gives the tree of HEAD" "$(git rev-parse 'HEAD^{tree}')" "$(snap)"

echo staged >> a.txt; git add a.txt
echo unstaged >> sub/inner.txt
printf 'one\ntwo\nthree\n' > untracked.txt
echo noise > ignored.log
git status > /dev/null; fp > /dev/null  # let git refresh the index first
st="$(git status --porcelain --ignored -uall)"; f="$(fp)"
idx="$(git hash-object .git/index)"
first="$(snap)"
same "2 the index is untouched" "$idx" "$(git hash-object .git/index)"
same "2 git status is unchanged" "$st" "$(git status --porcelain --ignored -uall)"
same "2 the fingerprint is unchanged" "$f" "$(fp)"
[ "$f" != unknown ] && [ "$first" != unknown ] && pass "2 both are known" || bad "2 both are known (fp $f, snap $first)"
same "2 a second snapshot gives the same id" "$first" "$(snap)"

same "3 from a subdirectory: the same id" "$first" "$(cd sub && snap)"

echo more >> ignored.log
same "4 an ignored file changes: the same id" "$first" "$(snap)"

A="$(snap)"
printf 'one\nTWO\nthree\n' > untracked.txt
rm gone.txt
echo 'a new file' > added.txt
echo 'edited although ignored' >> kept.log
B="$(snap)"
want="$(printf 'A\tadded.txt\nD\tgone.txt\nM\tkept.log\nM\tuntracked.txt')"
same "5 the diff lists exactly the four changes" "$want" "$(git diff --name-status "$A" "$B" 2>&1)"
same "5 the untracked file shows only the changed line" "$(printf -- '-two\n+TWO')" \
  "$(git diff "$A" "$B" -- untracked.txt 2>&1 | grep '^[-+]' | grep -v -e '^---' -e '^+++' || true)"

git add -A; git commit -qm all
same "6 committing everything: the same id" "$B" "$(snap)"
echo 'after the commit' >> a.txt
C="$(snap)"
same "6 the old id shows one changed file" "$(printf 'M\ta.txt')" "$(git diff --name-status "$B" "$C" 2>&1)"
same "6 and only the new line" '+after the commit' \
  "$(git diff "$B" "$C" 2>&1 | grep '^[-+]' | grep -v -e '^---' -e '^+++' || true)"

if [ "$(id -u)" != 0 ]; then
  echo secret > unread.txt; chmod 000 unread.txt
  same "7 an unreadable untracked file gives unknown" unknown "$(snap 2>/dev/null)"
  chmod 644 unread.txt; rm unread.txt
else
  echo "skip 7 unreadable untracked file (running as root)"
fi
same "7 outside a repository gives unknown" unknown "$(cd "$T/outside" && snap 2>/dev/null)"

git init -q "$T/unborn"; echo new > "$T/unborn/file.txt"
same "10 an unborn branch gives unknown" unknown "$(cd "$T/unborn" && snap 2>/dev/null)"

# BSD mktemp may ignore TMPDIR, so mktemp itself is replaced.
mktemp() { return 1; }
same "8 a failing mktemp gives unknown" unknown "$(snap 2>/dev/null)"
unset -f mktemp

mktemp() { mkdir "$T/known" && echo "$T/known"; }
same "9 the snapshot works in the given directory" "$C" "$(snap)"
unset -f mktemp
[ ! -e "$T/known" ] && pass "9 the temporary directory is gone" || bad "9 the temporary directory is gone"

[ "$fails" -eq 0 ] && echo "snapshot: all checks passed" || { echo "snapshot: $fails failed"; exit 1; }
