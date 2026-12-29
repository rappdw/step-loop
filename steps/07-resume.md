# Step 07: Picking up a step in progress

No Decisions row changes, no patch file, and no question for the operator.

**Revised before building.** Recorded work that git no longer shows is now `ask` in every
stage (D19: a disagreement stops the loop); the first draft went back to an earlier place. A
leftover branch of a merged step no longer stops the loop. The checks skipped while a step is
picked up are made before the next new step.

## 1. Outcome

`scripts/progress.py` keeps `<unattended_log>progress.json`, a small record of the step in
progress, and `progress.py resume` compares it with git and names one place to go on:
`plan`, `build`, `verify`, `pr`, or `ask` (or `none`, when nothing is in progress).
`/step-loop:step` writes the record as it goes and asks for the place before the first step
of a run, so a session that restarts goes on with the step instead of refusing its tree. If
the record and git disagree, also about work that is gone, the place is `ask`.

## 2. Findings

Checked on Linux, 2026-12-29: git 2.47, Python 3.13, gh logged in. I built the script as a
prototype on a scratch copy (about 200 lines, without `stop`, `sent` and `answer`), and for the
revision built the decision with a record again and ran 43 cases on throwaway repositories: every
place came out as section 5 says. The rows without a record were run for the first draft and
have not changed. The prototypes are deleted.

- **What a restart loses today.** Check 1 of the skill refuses a changed tree, so a restart in
  the middle of a step always stops. Also gone: the tier, the start time, each round's verdict,
  snapshot and `BLOCKING` list (the next verifier must get it, and `COUNT.jsonl` counts it), and
  the text of an open stop. What survives by itself: the round cap's record and the transcript
  list, both in the git directory, and the frozen mutation list, in the plan.
- **A snapshot of the tree is enough to tell whose work it is.** The skill's `snap` recipe
  (`read-tree HEAD`, `add -A`, `write-tree` with an index file of its own) works from Python,
  leaves the real index alone, and includes untracked files. `git diff-tree -r --name-only
  --no-renames --ignore-submodules=none -z <tree> <tree>` lists what differs, and exits 128
  when a tree is gone.
- **What the orchestrator itself changes between two records**, so that a difference is no
  fault: the step's plan (frozen list, answers) at any time, and after a PASS also `PLAN.md`
  and `COUNT.jsonl`.
- **The commit and its record are two acts.** If the session dies between them, `HEAD` has
  moved and the file still says `passed`. That is recognisable: one new commit, whose parent is the
  recorded head and whose tree is the recorded one but for those three files.
- **After a merge the step's local branch may be gone or still there.** `gh pr merge
  --delete-branch` deletes it, but it stays where `.git/config` is read-only, as in this
  checkout. Both have to be handled.
- **The round cap's record goes by branch name** (`refs/heads/` stripped; the first field of `rounds`
  and `approvals`), and so does `count.py`'s list of transcripts. A name used again inherits
  the old failed rounds and tokens, and the README already says so for the cap. A new name starts from nothing. A name that
  `origin` still has could also need a force-push. So a leftover branch is left alone and the new one
  gets another name.
- **`steps/` may hold a plan with the same number from an older `PLAN.md`**, committed long
  ago. A plan file counts as this step's plan only if it differs from the one at the branch's fork point,
  `git merge-base refs/heads/<integration_branch> <tip>`.
- `gh pr list -R <repo> --head <branch> --state all --json number,state,headRefOid,baseRefName`
  still finds a merged pull request after its branch is deleted, with the last head's full id.
  It prints `[]` if there is none. Run against this repository: for each of its eight merged step
  branches that are still here, the merged pull request's head is exactly the branch's tip.
- `git check-ignore -q -- <path>`: 0 if ignored (the directory need not exist), 1 if not, also
  for a tracked file, 128 outside the repository or behind a symlinked directory. So "0, or
  record nothing" covers all of them.
- `git branch -a --list '*step-07-*'` lists local and remote-tracking branches: `*` crosses `/`.
- **Importing `scripts/count.py` writes `scripts/__pycache__/`** into the plugin (here: into the
  checkout, which changes `git status`). `sys.dont_write_bytecode = True` before the import
  prevents it.
- `git log --format=%s` can print a signature check first, if the user's configuration says
  so. Pass `--no-show-signature`.

**Dead ends.** Do not record the step's base commit to tell whether it has commits of its own:
a wrong one makes `pr` come out for a branch with nothing on it. Ask git
(`rev-list -n1 refs/heads/<integration_branch>..<tip>`). Do not match the plan by the
branch's slug: nothing makes the two equal. Match `steps/<NN>-*.md`.

**Not checked from here:** how a session follows the skill's new text (`claude -p` is not
logged in), and macOS.

## 3. Files

| File | Change |
|---|---|
| `scripts/progress.py` | new |
| `tests/progress.sh` | new |
| `skills/step/SKILL.md` | the checks before the first step, a section on keeping the record, one on picking up, small edits (section 4) |
| `README.md` | "What is in it", the key `unattended_log`, a section "Picking up a step", "The count", "Dark mode", "What has been checked", "Tests" |

Nothing to regenerate. Leave `scripts/count.py`, `scripts/round-cap.sh`, `hooks/`, `agents/`,
`skills/init/`, `skills/dark/`, `skills/step/COUNT.md`, `skills/step/MESSAGES.md`, `examples/`,
every existing test and `tests/run.sh` alone, and `fp`, `snap` and `narrow` as they are.

## 4. Interfaces

### `scripts/progress.py`

Python 3.9, standard library only. It works at the top of the repository that holds the
current directory. `unattended_log` (default `.step-decisions/`) and `integration_branch` come
from the `STEP-LOOP.md` there, read as `round-cap.sh` reads `unattended_log`: the first line that
starts with the key, without a trailing comment, quotes, spaces or a carriage return. The
file is `progress.json` in that directory, with or without a `/` at the end of the setting.
Take `STOPS`, `TIERS`, `VERIFIER_KINDS`, `VERDICTS` and `utc` from `count.py`.

| Command | Does |
|---|---|
| `resume` | prints the place (below); writes nothing |
| `start <NN> <tier>` | begins the record of the step on the current branch `step-<NN>-*`, at `plan` (`full`) or `build` (`lite`, `trivial`). Refused while there is a record |
| `at <plan\|build\|verify\|passed\|pr> [full]` | what comes next. With `full` a lighter step moves up: `escalated` becomes its former tier |
| `round <full\|lite\|recheck>` | a verifier is about to go out: adds a round without a verdict, stage `verify` |
| `verdict <PASS\|FAIL>` | the last round's outcome, stage `passed` or `build`. `FAIL` takes the `BLOCKING` list on stdin and needs one. Refused if the last round has a verdict, or there is none |
| `stop <reason>` | adds an open stop, its text (what is needed, the options) from stdin; prints its id |
| `sent <id>` | the stop was sent |
| `answer <id> [--message <id>] [--turn <id>]` | the operator's words from stdin; the stop is settled. `--turn` needs `--message` (D24) |
| `clear` | removes the file, a damaged one too. Exit 0 if there is none |

Exit 0: done. Exit 1: nothing was recorded, the file is byte for byte as it was, and stderr
says why (`step-loop progress: <reason>`). Exit 2: usage, an unknown word included. `resume`
exits 0 whenever it names a place, and any git error on the way there is `ask`.

`start`, `at`, `round` and `verdict` need the step's branch checked out, and record `HEAD` and a
new snapshot each time. The others do not touch those two fields.

A stop's id is the one in `MESSAGES.md`: `<NN>-<UTC time, 20260131T090000Z>`, moved on by a second
while the record already has it. `reason` is one of `count.py`'s `STOPS`. `sent` and `answer` for an
unknown id, or for a stop with an answer, exit 1.

**The file:**

    {"v": 1, "step": "07", "branch": "step-07-export", "tier": "full", "escalated": null,
     "started": "2026-01-31T09:00:00Z", "at": "verify",
     "head": "<commit>", "tree": "<tree of the last record>",
     "rounds": [{"kind": "full", "tree": "<tree>", "verdict": "FAIL", "blocking": "<text>"}],
     "stops": [{"id": "07-20260131T100000Z", "reason": "decision", "text": "<text>", "sent": false,
                "answer": null}]}

`verdict` is `null` in a round that has none yet. An answer is
`{"words": "...", "message": "<id>" or null, "turn": "<id>" or null, "time": "<UTC>"}`.
Every key is required and no other is allowed; check types and formats on reading, and that
`branch` starts with `step-<step>-`. Anything else, a symlink or a directory in its place
included, is a damaged file.

**What `resume` prints:**

    place: verify
    why: <one line>
    open stop: 07-20260131T100000Z (decision), not sent
    record: <the file's object, indented>

One `open stop:` line for each stop without an answer (`sent` or `not sent`). No `record:` if there is
no file or a damaged one.

### `skills/step/SKILL.md`

Reflow and shorten as you like; keep the meaning.

1. **"Optional keys"**: the directory "holds the progress file, the dark-mode marker and decision
   logs".
2. **"Before the first step of a run"**, item 1 becomes:

       1. **Is a step in progress?** Run
          `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume`. Its first line names a place:
          - `none`: no step is in progress and no tracked file is changed. Go on.
          - `ask`: the record and git disagree, or there is work without a record. Unless
            it is one of the two cases in "Picking up a step", stop, and give the operator
            its `why`.
          - any other: a step is in progress. Do checks 2, 4, 6 and 7, then go to "Picking up a
            step".
          If the script cannot run, `git status --porcelain --untracked-files=no` must print
          nothing; if it prints something, stop and ask.

3. **A new section "Keeping the record"** before "For each step":
   - the file says how far the step is, for a session that has to pick it up. It is never proof.
     Only the script writes it: `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" <command>`;
   - the table below;
   - if a command records nothing, tell the operator once and go on: the loop works
     without the file, and a later session then has to ask.

   | When | Command |
   |---|---|
   | the step's branch and tier are settled | `start <NN> <tier>` |
   | the planner has returned, before you put anything to the operator | `at build` |
   | the implementer has returned | `at verify` |
   | a verifier is about to go out, before its fingerprint | `round <kind>`, as in `COUNT.md` |
   | the round's outcome is settled as `COUNT.md` defines it (second fingerprint, mutation list, on a PASS your own read of the diff) | `verdict PASS`, or `verdict FAIL` with the `BLOCKING` list on stdin |
   | the step goes to the planner, or escalates (then after the stash) | `at plan`, or `at plan full` |
   | a red CI run goes to the implementer | `at build` |
   | the checks of a `trivial` step have passed | `at passed` |
   | the step is committed | `at pr` |
   | the loop stops for the operator in the middle of a step | `stop <reason>`, with what is needed on stdin |
   | the operator has answered | `answer <id>`, their words on stdin |
   | the step is merged or parked, or the operator says to drop the record | `clear` |

   Show stdin once, as a here-document with a quoted delimiter: findings hold backticks and `$`.
4. **A new section "Picking up a step"** after it:
   - The run goes on with that step. If `$ARGUMENTS` names another, stop and ask. If another
     `claude` process works in this checkout, stop and ask: it may still be running the loop.
     Say what you pick up and why. `git fetch origin`, and check out the recorded branch if you
     are not on it. Checks 3 and 5 wait: do both before the first new step that follows this one,
     whether this one was merged or parked.
   - The record has the tier, the start time, the rounds and the stops for `COUNT.jsonl`, the
     dispatches and `narrow`. A round without a verdict never finished. Rounds from before the restart
     count, and the hook still has them.
   - An open stop comes first: put it to the operator again and wait. In dark mode, handle it as
     "Dark mode" says.
   - **A merged branch** is one with a pull request into `<integration_branch>` that is merged and has
     exactly the branch's tip as its head (`gh pr list` as in section 2).
   - If the place is `pr`, or the branch has commits that `<integration_branch>` has not, look at
     GitHub first, with the same command:
     - open, its head is the branch's tip: with `pr`, go back to the wait it was in, CI or the
       operator's answer (item 5); with another place, go to that place;
     - with `pr` only: open, with a head the tip descends from: push, then wait for CI. None at
       all: push and open it (item 5). A merged branch: the step is done, so bring
       `<integration_branch>` up to date as item 5 says, `clear`, and go on with the next step;
     - anything else: stop and ask.
   - Two cases of `ask` are no stop, if nothing in the tree is changed or untracked: the record says
     `pr` and its branch is gone, but a merged pull request has the recorded `head`; or there is no
     record, and the branch you are on is a merged one. `clear`, and go on as for `none`.
   - `plan`: item 1; for a `lite` or `trivial` step, its implementer. If there is no record, `start` one.
   - `build`: item 2, with the last round's findings if it failed, or the red CI run if that is
     what the fix was for. Say that the tree may hold an unfinished attempt.
   - `verify`: item 3, with a `full` round whatever the record says of an earlier one. First, for
     a lighter step, the escalation check; a `trivial` step has all its checks again. If the status row
     and the `COUNT.jsonl` line are already written, correct them after the PASS; do not add a second.
5. **"For each step"**, where the branch is created: list what `git branch -a --list '*step-NN-*'`
   shows for this step. If all of them are merged branches ("Picking up a step"), leave them, and give the new
   branch a name that none of them has, local or on `origin`: `step-NN-<slug>-2`, then `-3`.
   Never take the old name, since the round cap and the token count go by it. If one is not merged,
   stop and ask: it may hold work.
6. **"Narrow or full"**: the second condition also has "and no restart" ("Picking up a step").
7. **"What parks a step"**, last bullet: `clear` the record. **"What ends a dark run"**: add "a step in
   progress for which `resume` says `ask`". **"When to stop"**: the same addition.
8. Item 5, last bullet: after the fast-forward, `clear`. Do not repeat the other commands of the
   table in the items.

### `README.md`

- "What is in it": a row for `scripts/progress.py`. The key `unattended_log`: the directory for the progress
  file, the marker and the logs.
- **"Picking up a step"**, a section after "Step tiers": a session that restarts, when you type
  `/step-loop:step` again, goes on with the step in progress; the five places in a line each;
  uncommitted work always gets a full round, whatever the file says; that it stops and asks when the
  file and git or GitHub disagree, also when recorded work is gone (it may be in `git stash list`);
  that the integration branch is brought up to date and its gate run before the next new step;
  that an old branch of a merged step is left alone and one that is not merged stops the loop;
  that failed rounds from before count; what is not kept (a worker's unfinished thinking, a step
  without a record). Its limits: the file needs `python3` and a gitignored
  `unattended_log`, else nothing is recorded and a restart asks, as before; a change made by
  hand while an implementer was due is taken for the implementer's, and is verified with
  the rest, and work lost then is noticed only if none of it is left; do not run two sessions in one checkout. An open stop and an answer's message ids are in
  the file, but nothing sends or reads messages yet.
- "The count", its last paragraph: `progress.py` needs `python3` too. Say there that a session that allows
  only listed commands has to allow `scripts/progress.py` as well as `count.py`. Do not write the
  upgrade notes: step 12 does.
- "What the loop guarantees" (it stops and asks on) and "Dark mode" (ends the run): add a step in
  progress it cannot place.
- "What has been checked": how a session picks up a step has not been tried live.
- "Tests": `bash tests/progress.sh`.

## 5. Behaviour and edge cases

**How `resume` decides.** `tip` is the recorded branch's commit, `tree` a new snapshot, `own` whether
the tip has a commit that `refs/heads/<integration_branch>` has not. "Clean": `tree` is the tip's
tree, so untracked files count. *Plan files* are `steps/<NN>-*.md`. A tree *has a plan* if one of
them is not empty and differs from the fork point's. A tree *has built work* if it differs from the
recorded head's tree in more than plan files, `PLAN.md` and `COUNT.jsonl` (no worker edits those
two). First match wins.

Without a file:

| State | Place |
|---|---|
| on a branch not named `step-*`, or detached: a tracked file is changed | `ask` |
| the same, nothing tracked is changed (untracked files are fine, as in 0.4.0) | `none` |
| on a `step-*` branch: nothing changed, nothing untracked, not `own` | `plan` |
| on a `step-*` branch: anything else | `ask` |

With a file:

| State | Place |
|---|---|
| damaged | `ask` |
| the recorded branch is gone | `ask` |
| another branch is checked out, and anything is changed or untracked | `ask` |
| another branch is checked out, nothing changed: go on with `tree` = the tip's tree | |
| **work is gone**: the recorded tree has built work and `tree` has none, or it has a plan and `tree` has none | `ask` |
| the tip is not the recorded head, but the file says `passed`, the recorded tree has built work, the tip's only parent is that head, the tree is clean, it differs from the recorded one at most in plan files, `PLAN.md` and `COUNT.jsonl`, and the subject is not `step <...>: parked: ` | `pr` |
| the tip is not the recorded head | `ask` |
| `pr`: clean and `own` | `pr`, else `ask` |
| `plan`: the tree differs from the recorded one at most in plan files | `plan`, else `ask` |
| `verify`, `passed`: the tree differs from the recorded one in more than plan files (`passed`: and `PLAN.md`, `COUNT.jsonl`) | `ask` |
| there is built work: the tier is `full` and there is no plan | `ask` |
| there is built work | `build` at `build`, else `verify` |
| nothing built, here or in the record; `verify` or `passed`, clean and `own` | `pr` |
| nothing built: there is a plan, or the tier is not `full` | `build` |
| nothing built, no plan | `plan` |

The last three are where the record and git agree that there is nothing to verify, so git's stage counts.
`why` says in words which row it was. For work that is gone it says that recorded work is no longer in the
tree and names `git stash list`; where trees differ it names up to five of the paths.

- **Any git failure in `resume` is `ask`**: no integration branch, a pruned tree, a file it cannot
  read. It must not fall through to an earlier row.
- **Before writing**, both `progress.json` and its temporary neighbour must pass `git check-ignore -q`, or
  nothing is written. Write the neighbour, then `os.replace`. A failed command must leave neither a changed
  file nor the neighbour.
- **Read stdin as bytes** and decode UTF-8 with replacement; the file is ASCII JSON. Print paths
  and names through `count.py`'s `show`. Text that is only white space is no text: `verdict FAIL`, `stop` and
  `answer` refuse it.
- `fp` with `fingerprint_ignored_paths` naming this directory would see a write between the two
  fingerprints. That is why `round` comes before the first and `verdict` after the second.
- The script never opens `<git dir>/step-loop/`, which is the hook's.
- `build` compares only by the "work is gone" row: the implementer was at work, may have undone a file
  while fixing, and a full round follows.
- `GIT_OPTIONAL_LOCKS=0` for its git calls, so that reading does not write the index.

## 6. Tests

`tests/progress.sh`, bash 3.2, in the style of `tests/round-cap.sh`: a throwaway repository
per group with `build` and `step-07-export`, a `STEP-LOOP.md`, `.gitignore`, `PLAN.md` and
`COUNT.jsonl`, `HOME` and the global git configuration out of the way. `fp` is read from the skill. Git, the script and
`round-cap.sh` are real; the workers' edits are made by the test. No fakes are needed.
Ask `resume` for the whole first line, and compare the file before and after.

| Criterion | Checks (against the real script and git unless said) |
|---|---|
| 1. one place | exactly one `place:` line in every case; a case for each row of both tables in section 5, with each of the five places and `none`. For "nothing built": `verify` with a plan only is `build`, with nothing at all `plan`, clean with a commit of its own `pr`; `build` without a plan is `plan`, also with a plan of the same number from before the branch |
| 2. uncommitted work gets a full round | `verify` at `verify`, with a round open, at `passed`, and at `passed` with the row and line already written; *(reading)* the skill's `verify` place is a `full` round |
| 3. missing, damaged or at odds | missing: with a plan only, an untracked file, a commit, nothing. Damaged: empty, cut short, `[]`, another `v`, a key missing, a key too many, an unknown stage, a wrong branch, a symlink, a directory. At odds: a file touched after `verify`, a source file touched during `plan`, a commit nobody recorded, a commit that is not what passed, a parking commit, `pr` with nothing committed, no integration branch, a recorded tree that is gone. **Work that is gone**, each `ask` with `git stash list` in `why`: `verify` after `git stash -u`, seen from the branch and from `build`; `verify` and `passed` with only the plan (and the written row and line) left; `build` after a failed round, and `plan` after one, with the built work gone; `build` and `plan` with the recorded plan gone, also when an older plan of that number is there. And back to its place once the stash is popped |
| 4. stops and answers | an open stop is listed, `not sent`, then `sent`; two stops in one second have two ids; an answer keeps words, `message` and `turn`; the stop is then not listed as open; a second answer, under new ids too, exits 1 and leaves the file as it was; so does an unknown id; `--turn` alone is refused |
| 5. `git status` and `fp` | `git status --porcelain -uall`, `fp` and the index's hash are the same before and after every command, in a tree with staged, unstaged and untracked changes; with the directory not ignored, `start` exits 1 and creates nothing |
| 6. the round cap | four rounds through both `round-cap.sh` and the script, every other command in between: the hook's `rounds` file has the same hash before and after each `progress.py` command, and the fifth verifier is refused after `resume` |
| 7. *(reading)* an open pull request goes back to its wait | read "Picking up a step"; the script gives `pr` on the branch and from `build` |
| 8. *(reading)* the checks before the first step | read item 1; the script's part is tested: a tree it can place is not `ask`, a changed tree without a record is |
| 8a. (added, *reading*) leftovers and skipped checks | read "For each step": a merged leftover does not stop the loop, the new branch has a new name, nothing is deleted or force-pushed; read "Picking up a step": checks 3 and 5 come before the next new step |
| 9. (added) the record is enough to go on | after a round that failed, `resume` prints its kind, tree and the whole findings text, with backticks, `$`, quotes and a non-ASCII letter |
| 10. (added) escalation | `at plan full` on a `lite` record gives tier `full`, `escalated` `lite`; again, it stays `lite` |
| 11. (added) no `__pycache__` | run a copy of `scripts/` and list it |
| 12. (added) from a subdirectory, and with `unattended_log` without its `/`, quoted and with a comment | the same file is used |

Faked: nothing in the script's tests. GitHub's part and what a session does with the
skill's text are proven by reading only: list them as unverified, with macOS.

## 7. Verification

    bash tests/progress.sh                      # the focused selection
    bash tests/round-cap.sh; bash tests/fingerprint.sh; bash tests/count.sh
    bash tests/run.sh                           # the gate
    git diff --stat build -- scripts/count.py scripts/round-cap.sh hooks agents skills/init \
      skills/dark skills/step/COUNT.md skills/step/MESSAGES.md tests/run.sh   # empty
    grep -rn "unattended_log\|working tree is clean\|progress" skills agents README.md

Read `skills/step/SKILL.md` from "Before the first step" to "When to stop" as a session that has just
restarted, once for each place, and look for a line that sends it elsewhere. Check that every
command in the table exists in the script with those words.

## 8. Mutations

Each in `scripts/progress.py`, on a copy; the check that goes red is in `tests/progress.sh`.

| # | Change | Goes red |
|---|---|---|
| M1 | `passed` with uncommitted work gives `pr` | 2 |
| M2 | `verify` no longer compares the trees | 3, a file touched after `verify` |
| M3 | leave untracked files out of the snapshot | 3, an untracked file added after `verify` |
| M4 | drop the plan files from what may differ | 2, the plan edited after `verify` |
| M5 | drop `PLAN.md` and `COUNT.jsonl` from what may differ at `passed` | 2, row and line written |
| M6 | allow those two at `verify` as well | 3, `PLAN.md` touched at `verify` is `ask` |
| M7 | `plan` accepts any change | 3, a source file touched during `plan` |
| M8 | ignore that the tip is not the recorded head | 3, a commit nobody recorded |
| M9 | at `passed`, accept any new commit | 3, a commit that is not what passed |
| M10 | at `passed`, accept a parking commit | 3, a parking commit with the tree that passed |
| M11 | `pr` without asking for a commit of its own | 3, `pr` with nothing committed (recorded on a clean tree, or the "work is gone" row hides it) |
| M12 | `pr` with a changed tree | 3, a change after the commit is `ask` |
| M13 | drop the "work is gone" row for built work | 3, `build` after a failed round, work gone |
| M13a | drop it for the plan | 3, `build` with the recorded plan gone |
| M13b | `verify` with nothing built in either tree gives `verify` | 1, nothing built |
| M13c | count any `steps/<NN>-*.md` as the plan, an old one too | 1 and 3, an older plan |
| M13d | count `PLAN.md` and `COUNT.jsonl` as built work | 3, `passed` with only the row and line left |
| M13e | `why` does not name `git stash list` | 3, work that is gone |
| M14 | a missing file on a step branch always gives `plan` | 3, missing |
| M15 | a damaged file is treated as missing | 3, a damaged file on a clean `build` is `ask` |
| M16 | drop the check for keys, or for the stage | 3, damaged |
| M17 | without a record, changed tracked files give `none` | 8 |
| M18 | without a record, an untracked file on `build` gives `ask` | 1, `none` |
| M19 | another branch checked out, changes ignored | 1, that row |
| M20 | a git failure in `resume` ends with exit 1 and no place | 3, no integration branch |
| M21 | a second answer replaces the first | 4 |
| M22 | do not keep `turn` | 4 |
| M23 | list a settled stop as open, or leave `sent` out | 4 |
| M24 | drop `check-ignore` | 5 |
| M25 | take the snapshot with the real index | 5 |
| M26 | `start` or `clear` removes the hook's `rounds` | 6 |
| M27 | `verdict` drops the findings | 9 |
| M28 | `verdict` accepts a second verdict for one round | a check of its own: exit 1, file unchanged |
| M29 | `start` overwrites a record | a check of its own: exit 1, file unchanged |
| M30 | give `build` whether there is a plan or not | 1, `build` without a plan |
| M31 | drop `dont_write_bytecode` | 11 |
| M32 | `escalated` is not set | 10 |

The skill's and the README's text cannot be mutated; it is checked by reading.

### Frozen after round 1, tree d1ad34dc7d8cc1ed1474d9a754cd6237953eb855

All are in `scripts/progress.py`, run with `bash tests/progress.sh` on a copy. Generated 59, run 59, killed 48, survived 11, equivalent 0. The plan's list accounts for 40, all killed.
  M1. `with_record`: built, uncommitted work at `passed` returns `pr`: killed by "at passed"
  M2. `with_record`: the tree comparison runs only for `passed`, not `verify`: killed by "at odds: a file touched after verify"
  M3. `snapshot`: `git add -u` in place of `add -A`: killed by "verify with built work" and others
  M4. `beyond`: plan files are no longer exempt: killed by "the plan edited after the verdict"
  M5. `with_record`: `PLAN.md` and `COUNT.jsonl` not exempt at `passed`: killed by "at passed with the row and line written"
  M6. `with_record`: those two exempt at `verify` too: killed by "at odds: PLAN.md touched at verify"
  M7. `with_record`: `plan` accepts any change: killed by "at odds: a source file touched during plan"
  M8. `with_record`: `tip != head` looked at only when `at` is `passed`: killed by "at odds: a commit nobody recorded"
  M9. `with_record`: drop the tree comparison from the row for a commit after `passed`: killed by "at odds: a commit that is not what passed"
  M10. `with_record`: drop the `parked:` subject test: killed by "at odds: a parking commit with the tree that passed"
  M11. `with_record`: `pr` needs only `clean`, not `own`: killed by "at odds: pr with nothing committed"
  M12. `with_record`: `pr` needs only `own`, not `clean`: killed by "at odds: a change after the commit"
  M13. `with_record`: drop `built_then and not built`: killed by "verify with only the plan left"
  M13a. `with_record`: drop the lost-plan half of that condition: killed by "build with the recorded plan gone"
  M13b. `with_record`: nothing built at `verify` or `passed` returns `verify`: killed by "verify with a plan only"
  M13c. `has_plan`: any non-empty plan file counts, also one unchanged since the fork point: killed by "build with only an older plan of that number"
  M13d. `with_record`: `built` computed with `books` False: killed by "passed with only the plan, the row and the line left"
  M13e. `with_record`: `why` drops "look in `git stash list`": killed by the "it names git stash list" checks
  M14. `without_record`: a step branch always gives `plan`: killed by "no record, a step branch with an untracked file"
  M15. `load`: a damaged file returns None: killed by the "damaged is the reason" checks
  M16a. `keys`: no check of the keys: killed by "damaged: a key too many"
  M16b. `validate`: no check of `at`: killed by "damaged: an unknown stage"
  M17. `without_record`: changed tracked files off a step branch are ignored: killed by "no record, on build, a changed tracked file"
  M18. `without_record`: untracked files off a step branch give `ask`: killed by "no record, on build, an untracked file"
  M19. `with_record`: changes are ignored while another branch is checked out: killed by "another branch with an untracked file"
  M20. `resume`: errors are not caught: killed by the "damaged" checks and others
  M21. `open_stop`: accepts a stop that has an answer: killed by "a second answer, under new ids, is refused"
  M22. `answer`: always stores `turn` as None: killed by "an answer keeps the words and both ids"
  M23a. `resume`: lists answered stops as open: killed by "an answered stop is still listed"
  M23b. `resume`: always prints `sent`: killed by "an open stop is listed"
  M24. `save`: the `check-ignore` result is not used: killed by "start where the directory is not ignored"
  M25. `snapshot`: uses the real index: killed by "verify with only the plan left" and others
  M26a. `start`: deletes `.git/step-loop/rounds`: killed by "start 07 full leaves the hook's rounds alone"
  M26b. `clear`: deletes `.git/step-loop/rounds`: killed by "clear leaves the hook's rounds alone"
  M27. `verdict`: stores "x" in place of the findings: killed by "resume prints the failed round"
  M28. `verdict`: accepts a second verdict for one round: killed by "a second verdict for a round"
  M29. `start`: drop the refusal when a record exists: killed by "start over a record"
  M30. `with_record`: the last `return "plan"` returns `build`: killed by "build without a plan"
  M31. Drop `sys.dont_write_bytecode = True`: killed by "no __pycache__ beside the script"
  M32. `at ... full`: does not set `escalated`: killed by "at plan full moves a lite step up"
  M33. `is_plan`: pattern `steps/[^/]*\.md`, so any step's plan is exempt: survived
  M34. `with_record`: drop the only-parent-is-the-recorded-head test (`rev-list --parents`): killed by "at odds: two commits after the pass"
  M35. `with_record`: drop `and clean` from the row for a commit after `passed`: survived
  M36. `with_record`: drop `and built_then` from the same row: survived
  M37. `round_`: drop `record["at"] = "verify"`: survived
  M38. `verdict`: drop `mark(record)`, so no branch check and no new head or tree: survived
  M39. `main`: do not set `GIT_OPTIONAL_LOCKS=0`: survived
  M40. `stdin_text`: strict UTF-8 decoding, no `errors="replace"`: survived
  M41. `validate`: skip the whole loop over `record["stops"]`: survived
  M42. `with_record`, at `plan`: `beyond(..., True)`, so `PLAN.md` and `COUNT.jsonl` may change during planning: survived
  M43. `with_record`: built work without a plan gives `ask` in every tier, not only `full`: survived
  M44. `with_record`: "nothing built, `verify` or `passed`" gives `pr` on `own` alone, without `clean`: survived
  M45. `validate`: skip the loop over `record["rounds"]`: killed by "damaged: a round without its verdict key"
  M46. `with_record`: `pr` with neither `clean` nor `own`: killed by "at odds: pr with nothing committed"
  M47. `mark`: drop the check that the step's branch is checked out: killed by "at build on another branch"
  M48. `with_record`: drop `build` for built work at `build`: killed by "build with built work"
  M49. `save`: run `check-ignore` on the file only, not on its `.tmp` neighbour: killed by "start where the temporary neighbour is not ignored"
  M50. `with_record`: the last `build` row needs a plan in every tier: killed by "start of a lite step"
  M51. `beyond`: exempt only `PLAN.md`, not `COUNT.jsonl`: killed by "at passed with the row and line written"

## 9. Deviations

- **A step whose branch exists already and is not merged stops the loop**, when no record leads to
  it. 0.4.0 says nothing about it. Without this, a parked step set back to `todo`, or a lost file, could
  get a second branch, on which the round cap counts from nothing. A leftover of a merged step is
  passed over, under a new branch name.
- **While a step is picked up, checks 3 and 5 wait** until the first new step: they need another
  checkout, over work that is not committed. The step's own full round and CI run the gate.
- **A `trivial` step has no verifier, so "a full verify round" is all of its own checks again** for
  it. A `lite` step gets the real full round.
- **`resume` is not told what GitHub says.** D19 wants the check against both; the script
  does git's half, tested, and the skill does GitHub's, as it does every other `gh` call.
- In a repository with none of the new keys the loop now writes a gitignored file. D19 has no
  switch for it. `skills/init/SKILL.md` and the comment on `unattended_log` in templates still name only the
  marker and the logs; step 12 owns those files, and nothing there becomes false for an operator.

## 10. Out of scope

- Sending a stop or taking an answer by message, and refusing an approval of rounds for a stop that is not
  open (step 08). It gets `stop`, `sent`, `answer` and the open stops from here. An `ask` without a
  record has no stop id yet; step 08 has to give it one.
- An open stop of a parked step: `clear` removes it with the record. If step 08 needs it to last, it
  changes that.
- Starting without a person (09), dark mode by message (10), the review wait and two commits per step
  (11): the `passed` row allows exactly one new commit, which step 11 has to extend.
- Init, examples, upgrade notes and the version (12).

## Orchestrator additions

Why: the plan's new stops were not in the dark-mode lists, so a dark run had no rule for them.

- In dark mode, a branch of the step that is there already and not merged ("For each step")
  parks the step; that branch is left as it is, with nothing committed on it or cleared.
- A step in progress that cannot be picked up (`resume` says `ask`, GitHub contradicts it,
  `$ARGUMENTS` names another step, or another `claude` process works in the checkout) ends a
  dark run. `README.md`, "Dark mode" and "Picking up a step", say the same.

## Document claims

`README.md`:

- "What is in it": `scripts/progress.py` keeps the record of the step in progress and says where a restarted session goes on.
- "Per-repository settings", row `unattended_log`: the gitignored directory is for the progress file, the dark-mode marker and decision logs.
- "What the loop guarantees": it stops and asks on a step in progress that it cannot pick up.
- "Picking up a step": after a session ends mid-step, `/step-loop:step` goes on with that step.
- "Picking up a step": the record is `<unattended_log>progress.json` (step, branch, tier, each verify round with its findings, stops); `scripts/progress.py resume` compares it with git and names one place.
- "Picking up a step": the meaning of `plan`, `build`, `verify`, `pr`, `ask` and `none`.
- "Picking up a step": uncommitted work that is to be verified always gets a full round, whatever the record says of an earlier one; a `trivial` step, which has no verifier, has all its checks again instead.
- "Picking up a step": the record is never proof; the loop stops and asks when the file and git or GitHub disagree, also when recorded work is gone (it may be in `git stash list`).
- "Picking up a step": the integration branch is brought up to date and its gate run before the next new step.
- "Picking up a step": an old branch of a merged step is left alone and the new one gets another name; one that is not merged stops the loop.
- "Picking up a step": failed rounds from before the restart still count.
- "Picking up a step": not kept are a worker's unfinished thinking and a step without a record.
- "Picking up a step": the loop also stops if another step is named than the one in progress, or another `claude` process works in the checkout.
- "Picking up a step": in dark mode a step in progress that cannot be picked up ends the run; an unmerged branch found when a step is to be started parks the step and is left as it is.
- "Picking up a step", limits: without `python3` and a gitignored `unattended_log` nothing is recorded and a restart asks, as before.
- "Picking up a step", limits: a change made by hand while an implementer was due is taken for the implementer's and verified with the rest; work lost then is noticed only if none of it is left.
- "Picking up a step", limits: do not run two sessions in one checkout.
- "Picking up a step", limits: an open stop and an answer's message ids are in the file, but nothing sends or reads messages yet.
- "The count": `count.py`, the `SubagentStop` hook and `progress.py` need `python3`; without it the loop runs, lines are not checked, tokens are `null` and no progress is recorded.
- "The count": a session that allows only listed commands has to allow `scripts/progress.py` as well as `count.py`.
- "Dark mode": a branch of the step that is there already and not merged parks the step and is left as it is.
- "Dark mode": a step in progress that it cannot pick up ends the run.
- "What has been checked": how a session picks up a step has not been tried live.
- "Tests": `bash tests/progress.sh` tests `scripts/progress.py` on throwaway repositories with `scripts/round-cap.sh` beside it, with no model calls.

`skills/step/SKILL.md`:

- "This repository's settings": `<unattended_log>` also holds the progress file.
- "Before the first step of a run", item 1: the `resume` call, what each place leads to, and the fallback when the script cannot run.
- "Keeping the record": the file is not proof; the table of when to run which command; stdin by quoted here-document; what to do when a command records nothing.
- "Picking up a step": the whole section.
- "For each step": how old branches of the step's number are handled when the branch is created.
- "For each step", "Narrow or full": a round after a restart is not narrow.
- "For each step", item 5: `clear` after the fast-forward.
- "When to stop": a step in progress that cannot be picked up stops the loop.
- "Dark mode", "What parks a step": the record is cleared when a step is parked.
- "Dark mode", "What parks a step": an unmerged branch that is there already parks the step; it is left as it is, with nothing committed on it and nothing cleared.
- "Dark mode", "What ends a dark run": a step in progress that cannot be picked up ends the run.
