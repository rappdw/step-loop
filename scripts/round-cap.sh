#!/usr/bin/env bash
# The round cap of /step-loop:step, enforced outside the model.
#
#   round-cap.sh                        PreToolUse hook: hook input on stdin. Exit 2 refuses the dispatch.
#   round-cap.sh approve <n> <words>    record the operator's go for <n> more rounds
#   round-cap.sh approve <n> <words> --stop <id> --message <id> [--turn <id>]
#                                       the same for a go that came by message; settles the stop
#   round-cap.sh review <commit>        count a failed outside review of the step branch's newest commit
#
# It counts dispatches of step-loop:verifier per step branch, in the git directory, so
# nothing appears in the working tree. The loop commits only after a PASS (or to park a
# step), so a round failed if no commit followed it before the next one. A failed outside
# review follows the commit, so it is noted on its own and each reviewed commit adds one.
# Any other agent, and any branch not named step-*, passes straight through.
#
# If this script cannot be parsed, bash exits 2 and every agent is refused: keep the part
# before the pass-through decision small, and all of it valid for bash 3.2.
CAP=4
LC_ALL=C

die() { echo "step-loop round cap: $*" >&2; exit 2; }

if [ $# -eq 0 ]; then
  # Bash builtins only up to the decision: other agents must pass even with nothing on PATH.
  input=""
  IFS= read -r -d '' input
  # In JSON, a quote inside a string is escaped, so prompt text cannot match this.
  re='"subagent_type"[[:space:]]*:[[:space:]]*"([^"]*)"'
  [[ $input =~ $re ]] || exit 0
  # Claude Code also resolves other spellings (case, spaces, _, -, dashes) to the verifier.
  name=${BASH_REMATCH[1]}
  name=${name//\\t/}
  name=${name//\\n/}
  name=${name//\\r/}
  name=${name//\\f/}
  name=${name//\\u[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]/}  # a vertical tab, for one
  name=${name//[^a-zA-Z0-9:]/}
  shopt -s nocasematch
  [[ $name == steploop:verifier ]] || exit 0
  shopt -u nocasematch
elif [ "$1" = review ] && [ $# -eq 2 ]; then
  :
elif [ "$1" != approve ] || { [ $# -gt 3 ] && [ "$4" != --stop ]; }; then
  die "usage: round-cap.sh (hook input on stdin), or round-cap.sh approve <n> '<the operator's words>'" \
    "[--stop <id> --message <id> [--turn <id>]], or round-cap.sh review <commit>"
fi

# From here on, fail closed.
by_message=""
if [ "${1:-}" = review ]; then
  [[ $2 =~ ^([0-9a-f]{40}|[0-9a-f]{64})$ ]] || die "review needs the full id of the commit, nothing recorded"
fi
if [ $# -gt 3 ]; then
  by_message=yes
  [ "${6:-}" = --message ] && [ $# -ge 7 ] ||
    die "an approval by message needs the message's id (--stop <id> --message <id>), nothing recorded"
  stop=$5 ids=(--message "$7") turn=""
  if [ $# -gt 7 ]; then
    [ "$8" = --turn ] && [ $# -eq 9 ] || die "after --message <id> comes only --turn <id>, nothing recorded"
    turn=$9
    ids+=(--turn "$turn")
  fi
  for id in "$5" "$7" ${8+"${9}"}; do
    [ -n "$id" ] && [[ $id != *[[:space:][:cntrl:]]* ]] ||
      die "an id that is empty or has white space or a control character in it, nothing recorded"
  done
  nn=${stop%-*}
  # Where progress.py is, said before the cd below. Builtins only.
  case $0 in */*) here=${0%/*} ;; *) here=. ;; esac
  case $here in /*) ;; *) here=$PWD/$here ;; esac
fi
top=$(git rev-parse --show-toplevel 2>/dev/null) ||
  top=$(git -C "${CLAUDE_PROJECT_DIR:-/nonexistent}" rev-parse --show-toplevel 2>/dev/null) ||
  die "not in a git repository (or git cannot be run), so the rounds cannot be counted"
cd "$top" || die "cannot enter $top"
# By message the branch is the stop's step's, found below, whatever is checked out.
if [ -z "$by_message" ]; then
  # The full ref: the short name of a branch that shares it with a tag is heads/<name>.
  ref=$(git symbolic-ref --quiet HEAD 2>/dev/null) ||
    die "HEAD is detached, so there is no branch to count on. Check out the step's branch."
  branch=${ref#refs/heads/}
  case $branch in
    step-*) ;;
    *) [ $# -eq 0 ] && exit 0; die "not on a step branch (step-NN-<slug>), nothing recorded" ;;
  esac
fi

if [ "${1:-}" = approve ]; then
  log=""
  if [ -e STEP-LOOP.md ] || [ -L STEP-LOOP.md ]; then
    [ -f STEP-LOOP.md ] && [ -r STEP-LOOP.md ] || die "cannot read STEP-LOOP.md, nothing recorded"
    while IFS= read -r line || [ -n "$line" ]; do
      case $line in
        unattended_log:*)
          log=${line#unattended_log:}
          log=${log//$'\r'/}
          log=${log%%[[:space:]]#*}
          log=${log//[\"\']/}
          log=${log#"${log%%[![:space:]]*}"}
          log=${log%"${log##*[![:space:]]}"}
          break ;;
      esac
    done < STEP-LOOP.md || die "cannot read STEP-LOOP.md, nothing recorded"
  fi
  log=${log:-.step-decisions/}
  # The second form is <unattended_log>DARK taken literally, for a setting without the /.
  for marker in "${log%/}/DARK" "${log}DARK"; do
    [ ! -e "$marker" ] && [ ! -L "$marker" ] ||
      die "the dark-mode marker ($marker) exists, even if it has expired, so no approval is recorded." \
        "An operator who is back types /step-loop:dark off first, or sends it where dark_from_stops_to is true; until then, park the step."
  done
  [[ ${2:-} =~ ^[1-9]$ ]] || die "approve needs a number of rounds from 1 to 9"
  [[ ${3:-} == *[![:space:]]* ]] || die "approve needs the operator's words"
fi

gitdir=$(git rev-parse --absolute-git-dir 2>/dev/null) || die "cannot find the git directory"
dir=$gitdir/step-loop
mkdir -p "$dir" 2>/dev/null || die "cannot write $dir"
rounds=$dir/rounds
approvals=$dir/approvals
reviews=$dir/reviews
for f in "$rounds" "$approvals" "$reviews"; do
  if [ -e "$f" ] || [ -L "$f" ]; then
    [ -f "$f" ] && [ -r "$f" ] || die "$f is not a readable file. The operator has to look at it."
  fi
done

round_row=$'^(step-[^ \t]*)\t([0-9a-f]{40,64})$'
if [ -n "$by_message" ]; then
  # The branch of the newest round counted for the stop's step.
  branch=""
  if [ -e "$rounds" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      [[ $line =~ $round_row ]] || die "$rounds holds a line it should not. The operator has to look at it."
      if [[ ${BASH_REMATCH[1]} == "step-$nn-"* ]]; then branch=${BASH_REMATCH[1]}; fi
    done < "$rounds" || die "cannot read $rounds"
  fi
  [ -n "$branch" ] || die "no verify round was ever counted for step $nn, so there is nothing to approve"
  git rev-parse --verify --quiet "refs/heads/$branch" > /dev/null 2>&1 ||
    die "the branch $branch of step $nn is gone, nothing recorded"
fi

# The newest commit that is not a parking commit: parking a step is not a PASS. First parents
# only, so that a parking merge of the integration branch does not bring in its commits.
now=$(git rev-list -1 --first-parent --basic-regexp --invert-grep --grep='^step [^:]*: parked: ' \
      "refs/heads/$branch" -- 2>/dev/null) &&
  [ -n "$now" ] || die "there is no commit to record on $branch, so the rounds cannot be counted"

# A round failed if the branch's next row holds the same commit, or, for its last row, if
# that is still the newest commit. A last row without a newline is still a row.
approval_row=$'^(step-[^ \t]*)\t([1-9])\t[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\t.+$'
failed=0 prev="" rounds_open=""
if [ -e "$rounds" ]; then
  while IFS= read -r line || { [ -n "$line" ] && rounds_open=$'\n'; }; do
    [[ $line =~ $round_row ]] || die "$rounds holds a line it should not. The operator has to look at it."
    if [ "${BASH_REMATCH[1]}" = "$branch" ]; then
      if [ "${BASH_REMATCH[2]}" = "$prev" ]; then failed=$((failed + 1)); fi
      prev=${BASH_REMATCH[2]}
    fi
  done < "$rounds" || die "cannot read $rounds"
  if [ "$now" = "$prev" ]; then failed=$((failed + 1)); fi
fi
# Failed outside reviews: each commit once, however often it is in the file.
seen=" " reviews_open=""
if [ -e "$reviews" ]; then
  while IFS= read -r line || { [ -n "$line" ] && reviews_open=$'\n'; }; do
    [[ $line =~ $round_row ]] || die "$reviews holds a line it should not. The operator has to look at it."
    if [ "${BASH_REMATCH[1]}" = "$branch" ] && [[ $seen != *" ${BASH_REMATCH[2]} "* ]]; then
      seen="$seen${BASH_REMATCH[2]} " failed=$((failed + 1))
    fi
  done < "$reviews" || die "cannot read $reviews"
fi
limit=$CAP approvals_open=""
if [ -e "$approvals" ]; then
  while IFS= read -r line || { [ -n "$line" ] && approvals_open=$'\n'; }; do
    [[ $line =~ $approval_row ]] || die "$approvals holds a line it should not. The operator has to look at it."
    if [ "${BASH_REMATCH[1]}" = "$branch" ]; then limit=$((limit + BASH_REMATCH[2])); fi
  done < "$approvals" || die "cannot read $approvals"
fi

if [ $# -eq 0 ]; then
  [ "$failed" -lt "$limit" ] || die "$failed failed verify rounds on $branch, and the limit is $limit." \
    "Do not dispatch another verifier. Stop and bring the findings to the operator; in dark mode, park the step." \
    "A round that was started and never finished counts as failed: say so if that happened." \
    "Only the operator can allow more rounds."
  { printf '%s%s\t%s\n' "$rounds_open" "$branch" "$now" >> "$rounds"; } 2>/dev/null ||
    die "cannot write $rounds, so this round cannot be counted"
elif [ "$1" = review ]; then
  before=""
  if [[ $seen == *" $2 "* ]]; then
    before=", counted before"
  else
    [ "$2" = "$now" ] ||
      die "$2 is not the newest commit of $branch (parking commits aside), which is $now: nothing recorded"
    { printf '%s%s\t%s\n' "$reviews_open" "$branch" "$2" >> "$reviews"; } 2>/dev/null ||
      die "cannot write $reviews, nothing recorded"
    failed=$((failed + 1))
  fi
  echo "step-loop round cap: $branch: failed review of $2$before; $failed failed rounds, the limit is $limit"
else
  # Without this a repeated command would add up to more than the operator said.
  [ "$failed" -ge "$limit" ] ||
    die "$branch has $failed failed rounds and the limit is $limit: there is nothing to approve yet"
  words=${3//[$'\n\r\t']/ }
  when=$(date -u +%Y-%m-%dT%H:%M:%SZ) || die "cannot read the time, nothing recorded"
  from="" unwritten="cannot write $approvals, nothing recorded"
  if [ -n "$by_message" ]; then
    # All that can be refused is refused before the stop is settled, so that it stays open.
    if [ -e "$approvals" ]; then { : >> "$approvals"; } 2>/dev/null || die "$unwritten"
    else [ -w "$dir" ] || die "$unwritten"; fi
    command -v python3 > /dev/null 2>&1 || die "an approval by message needs python3, nothing recorded"
    said=$(printf '%s' "$3" | python3 "$here/progress.py" answer "$stop" "${ids[@]}" 2>&1) ||
      die "the stop is not settled and no approval is recorded: $said"
    from=$'\t'"stop $stop, message $7${turn:+, turn $turn}"
    unwritten="the stop $stop is settled, but no approval is recorded: cannot write $approvals"
  fi
  { printf '%s%s\t%s\t%s\t%s%s\n' "$approvals_open" "$branch" "$2" "$when" "$words" "$from" >> "$approvals"; } 2>/dev/null ||
    die "$unwritten"
  echo "step-loop round cap: $branch: $2 more rounds, limit now $((limit + $2))"
fi
exit 0
