#!/usr/bin/env bash
# Checks the working-tree fingerprint /step-loop:step takes around the verifier.
# The function is read from skills/step/SKILL.md itself, so the test cannot drift
# from the skill. Runs anywhere git and bash run (Linux, macOS); writes only to a
# temp directory, which it removes.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd -P)"
src="$(awk '/^       fp\(\) \( set -o pipefail/{on=1} on{print} on&&/\|\| echo unknown \)$/{exit}' \
        "$here/skills/step/SKILL.md" | sed 's/^       //')"
[ -n "$src" ] || { echo "FAIL: no fp() block found in skills/step/SKILL.md"; exit 1; }
eval "$src"

T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'chmod -R u+rwX "$T" 2>/dev/null; rm -rf "$T"' EXIT
cd "$T"; git init -q
git config user.email t@example.invalid; git config user.name t
echo a > a.txt; printf '\000\001' > b.bin; echo '.out/' > .gitignore
git add .; git commit -qm init

fails=0
pass() { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
expect() { # expect same|changed|unknown <label> <command>
  local want="$1" label="$2"; shift 2
  local before after; before="$(fp)"; eval "$@"; after="$(fp)"
  case "$want" in
    same)    [ "$before" = "$after" ] && [ "$after" != unknown ] && pass "$label" || bad "$label (wanted same; $before -> $after)";;
    changed) [ "$before" != "$after" ] && [ "$after" != unknown ] && [ "$before" != unknown ] && pass "$label" || bad "$label (wanted changed; $before -> $after)";;
    unknown) [ "$after" = unknown ] && pass "$label" || bad "$label (wanted unknown; got $after)";;
  esac
}

expect same    "no change"                       ':'
expect changed "tracked file edited"             'echo b >> a.txt'
expect changed "edit to the same file again"     'echo c >> a.txt'
expect changed "binary file changed"             "printf '\000\002' > b.bin"
expect changed "binary file changed again"       "printf '\000\003' > b.bin"
expect changed "untracked file created"          "echo x > 'new file é.txt'"
expect changed "untracked file content"          "echo y > 'new file é.txt'"
expect changed "name with spaces, content"       "echo z > 'with space.txt'; echo zz > 'with space.txt'"
expect changed "name with a newline"             "printf 'n' > \"\$(printf 'nl\nname')\""
expect changed "dangling untracked symlink made" 'ln -s nowhere aa-dangling'
expect same    "dangling symlink does not stop it" ':'
expect changed "later file after the dangling link" 'echo w >> zz-after.txt'
expect changed "symlink retargeted"              'ln -sfn elsewhere aa-dangling'
expect changed "file deleted"                    'rm a.txt'
expect changed "mode changed"                    'chmod +x b.bin'
expect changed "index changed (git add)"         'git add b.bin'
expect changed "untracked nested repository"     'mkdir sub && git -C sub init -q'
expect same    "ignored file written"            'mkdir -p .out && echo z > .out/log'

# Fail closed.
if [ "$(id -u)" != 0 ]; then
  expect unknown "unreadable untracked file"     'echo u > aa-unread && chmod 000 aa-unread'
  chmod 644 aa-unread
else
  echo "skip unreadable untracked file (running as root)"
fi
# A path that vanishes between the listing and its hash.
echo v > aa-vanish
git() { if [ "${1:-}" = hash-object ] && [ "${3:-}" = aa-vanish ]; then rm -f aa-vanish; fi; command git "$@"; }
r="$(fp)"; unset -f git
[ "$r" = unknown ] && pass "path vanished mid-run gives unknown" || bad "path vanished mid-run gives unknown (got $r)"
# A git failure in any leg.
r="$(cd / && fp 2>/dev/null)"
[ "$r" = unknown ] && pass "outside a repository gives unknown" || bad "outside a repository gives unknown (got $r)"

# Opt-in coverage of ignored paths (fingerprint_ignored_paths).
b="$(fp .out/)"; echo zz > .out/log; a="$(fp .out/)"
[ "$b" != "$a" ] && [ "$a" != unknown ] && pass "ignored path included when listed" || bad "ignored path included when listed"
[ "$(fp)" = "$(fp)" ] && pass "repeatable" || bad "repeatable"

[ "$fails" -eq 0 ] && echo "fingerprint: all checks passed" || { echo "fingerprint: $fails failed"; exit 1; }
