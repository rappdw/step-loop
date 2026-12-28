# Step 04: Narrow rechecks

No question for the operator, no change to a Decisions row, no patch file. Three choices
to know about, all in section 8: how a path pattern is read, what happens to a `lite`
step whose fix may not have a narrow round, and one limit of the snapshot.

## 1. Outcome

A new shell function in the skill, `narrow`, compares the snapshots of a step's rounds and
prints `narrow` or `full`. When it prints `narrow`, and the last round failed on `test` or
`doc` findings alone, the next verifier does a short round: the gate, the earlier
findings, and what changed since. A step may merge on its PASS (D2). The optional key
`full_recheck_paths` rules narrow rounds out for a step that changes one of its paths. A
`lite` step that fails on `test` or `doc` findings alone is fixed and rechecked instead of
escalating (D7). The merge command names the commit that CI passed.

## 2. Findings

Checked on Linux, 2026-12-28, git 2.47.3, bash 5.2, gh 2.108.0, in throwaway
repositories, since deleted.

- **`snap` from step 03 is the snapshot this step needs.** Do not write a second one, and
  do not change it.
- The function in section 4 was run as written there, with `snap` from the skill, on every
  case in section 6: all passed. Every mutation in section 7 was tried on it except M16,
  and each made the named case fail.
- **`git diff-tree` takes pathspecs with `top`, `glob` and `exclude`** and, with
  `--quiet`, exits 0 for no difference, 1 for one and 128 for an error. It limits by path
  before it looks for renames, so a source file moved into `tests/` still counts as a
  deleted source file. `git diff --name-only` shows only the new name.
- **One reading of a pattern is not enough for `full_recheck_paths`.** `:(top)**/*.md`
  misses a file at the top level; `:(top,glob)*.sql` misses one in a directory. The
  function asks both ways. `**` alone matches everything in both.
- **An empty pattern is dangerous:** `:(top,exclude,glob)` with nothing after it excludes
  the whole tree, which would always give `narrow`. So is `{a,b}`: git has no brace lists,
  so such a pattern silently matches nothing. The function answers `full` to both, and to
  `!`.
- **`ignore = all` for a submodule hides a moved submodule** from `git diff` and
  `git diff-tree`, unless `--ignore-submodules=none` is given. Newer versions of git may
  also skip such a submodule in `git add -A`, and so in `snap` (from memory, not checked
  here), so build the two trees of case 2d by hand, as it says.
- `docs_that_move` entries may be a directory (`docs/guide/`, which works as it is) or
  carry a remark (`SPECIFICATION.md (and its appendices)`, as in
  `examples/sandy.STEP-LOOP.md`). With the remark it matches nothing, so the answer is
  `full`: safe, but never narrow.
- **bash 3.2:** an array that is empty fails under `set -u`; both arrays here start with
  an entry. A `case` with a lone `)` inside `$( ... )` does not parse, so never define the
  function inside a command substitution. Calling it there is fine.
- `gh pr merge` has `--match-head-commit SHA`, and `gh pr edit` has `--body-file` (`-` reads
  standard input); both take `-R`. A refusal by GitHub was not tried: that needs a real
  pull request.
- `COUNT.md` and `scripts/count.py` already know the kind `recheck`. Neither needs a change.
- The gate passes before the change (`gate: 5 run`). The `macos` run for step 03 is
  queued; the one for step 01a passed.

## 3. Files

| File | Change |
|---|---|
| `skills/step/SKILL.md` | the key's default, what a narrow verifier gets, `narrow` and its rule, item 4, item 5 (pull request body, merge), item 6, tiers |
| `agents/verifier.md` | the narrow round |
| `skills/init/SKILL.md` | the key in the `STEP-LOOP.md` template, nothing else |
| `examples/sandy.STEP-LOOP.md` | the key |
| `README.md` | the key, narrow rechecks, the cap, `lite`, the new test |
| `tests/narrow.sh` | new: runs `narrow` as cut out of the skill |

Nothing to regenerate. Do not touch `fp`, `snap`, an existing test, `STEP-LOOP.md`,
`skills/step/COUNT.md`, `scripts/` or `hooks/`.

## 4. Interfaces

Names used in more than one file: the round is called **narrow** (the word the verifier
gets), its kind in `COUNT.jsonl` is `recheck`, the key is `full_recheck_paths`.

The quoted texts are drafts. Tighten them if you can, but keep every rule, and replace the
old text rather than add beside it.

### `skills/step/SKILL.md`

**Optional keys:** add `full_recheck_paths: []` after `test_paths`.

**"Dispatching the workers".** The list of what the verifier gets becomes:

> - the step number and the plan's path;
> - the kind of round, unless it is `full`: the tier `lite` in the reduced round that
>   "**`lite`**" under "Step tiers" describes, or the word `narrow` in a narrow round
>   (item 3). The round after red CI on a `lite` or `trivial` step is `full` too;
> - the `BLOCKING` list of each earlier round, [as it is];
> - in a narrow round, `git diff <the last round's snap> <this round's snap>`. In any
>   other, if the plan's mutation list is frozen (item 3), [as it is].

The sentence after the list stays.

**Item 3.** Its first paragraph: take the fingerprint and the snapshot, work out whether the
round is narrow (below), then dispatch. After the paragraph "The mutation list.", at the
same indentation:

    **Narrow or full.** A round is `full` unless all of these hold:

    - the round before it failed, on `test` or `doc` findings alone. What you sent back
      yourself after a PASS counts as a finding; a changed fingerprint is a `rule` finding;
    - since that round there was no red CI and no new or revised plan;
    - `narrow` prints `narrow`:

          narrow <full_recheck_paths> -- <test_paths, trivial_paths, docs_that_move> --
            "$(git merge-base HEAD <integration_branch>)" <the snap of every round, this one last>

    Give the paths one by one, each in single quotes, without any remark that stands beside
    it in `STEP-LOOP.md`. Give the snapshots of all the step's rounds in order, with
    `unknown` for one you no longer have. Define the function exactly as written:

        narrow() ( must=(--) may=(-- :/ ':(top,exclude)steps/') n=0 t=0 a='' b='' p=''
          unset GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS
          same() { git diff-tree -r --quiet --ignore-submodules=none "$@"; }
          for x; do case $n:$x in
            [0-9]:--) n=$((n+1)) ;;
            [0-9]:|2:unknown) echo full; exit ;;
            [01]:*[[{!\\]*|[01]:[[:space:]]*|[01]:*[[:space:]]) echo full; exit ;;
            [01]:*) p=${x%/}
              case /$p/ in *//*|*/./*|*/../*) echo full; exit ;; esac
              if [ $n = 0 ]; then
                must+=(":(top)$p" ":(top,glob)$p" ":(top)$p/*" ":(top,glob)$p/**")
              else
                may+=(":(top,exclude,glob)$x")
                [ "$p" = "$x" ] || may+=(":(top,exclude,glob)$p/**")
              fi ;;
            *) a=$b b=$x t=$((t+1))
              [ $t = 1 ] || [ ${#must[@]} = 1 ] || same "$a" "$b" "${must[@]}" ||
                { echo full; exit; } ;;
          esac; done
          [ $t -gt 2 ] && same "$a" "$b" "${may[@]}" && echo narrow || echo full )

    It prints `full` if anything but tests, documents and `steps/` changed since the last
    round, if any round of the step changed a path in `<full_recheck_paths>`, and if it
    cannot tell. A narrow round is a `recheck` in `COUNT.jsonl`, counts towards the four
    of item 4, and freezes no mutation list. A step may merge on its PASS.

(The function was changed in round 2: a directory written with a wildcard matched nothing
in `<full_recheck_paths>`, and so did `.` and other forms. Rounds 1 and 2 also added the
`unset` line and the refused forms.)

The function sits 7 spaces deep, like `fp` and `snap`. Extend the sentence about what `snap`
does not see (an edit inside a nested repository) with: an ignored file forced into the
index.

**Item 4.** "After four failed rounds of any kind" gains "(`full`, `lite` or narrow)". The
rest stays, "Back to the planner" included.

**Item 5.**
- Pull request body, after "what it found": if the last round was narrow, the body also has,
  under a heading of its own, the report of the last `full` round (for a `lite` step
  without one, of its `lite` round), because the narrow round did not check every
  criterion.
- Red CI: "a fresh verifier round" becomes "a fresh `full` verifier round". After the push,
  bring the pull request's body up to date in the same way:
  `gh pr edit -R "$REPO" <number> --body-file -`.
- Merge: `gh pr merge -R "$REPO" <number> --squash --delete-branch --match-head-commit <sha>`,
  where `<sha>` is the full id of the commit whose runs you watched (with `ci: none`, the
  one you pushed). If GitHub refuses because the head has moved, something else was pushed:
  do not merge the new head. Stop, or park the step in dark mode.

**Item 6.** The notes and the unverified, faked and real-probed items are those of the last
round and, if it was narrow, of the last `full` (or `lite`) round too.

**"Step tiers".**
- Table, `full`: "items 1 to 6 above". ("Items 1 to 6 below" before the items is right.)
- Escalation, last bullet: "for `lite`, a verify round failed on anything but `test` and
  `doc` findings."
- **`lite`** paragraph, its end:

> On `PASS`, continue at item 5. If the round failed on `test` or `doc` findings alone, have
> the implementer fix them, run the escalation check again, and verify again as items 3 and
> 4 say: a narrow round, on `models.verifier_lite`, or else a `full` one. The step stays
> `lite`. Any other failure escalates.

**"When to stop" and "What parks a step":** add the refused merge in a few words.

### `agents/verifier.md`

After the "First or later round" paragraph, whose first words become "**First or later
round.** Except in a narrow round, look at ...":

> **Narrow round.** If the orchestrator says `narrow`, the last round failed only on tests or
> documents, and nothing else has changed since. You have been given the `git diff` command
> that shows what did. In place of the full checks below:
>
> - run the gate (check 1);
> - check that each earlier blocking finding is fixed. For a weak or missing check, make the
>   mutation again on a copy and see the check go red;
> - read everything that changed. In tests, look for any that were weakened: removed,
>   skipped, or asserting less than before. Rerun the frozen mutations that a changed
>   test should kill. In documents, check each changed statement against the code;
> - run checks 5 to 7 on those changes.
>
> What blocks is what blocks in a later round, whether or not the plan has a frozen list. If
> a change alters what the product does (code, or instructions in a document), report a
> blocking `rule` finding: this round is too small to judge it, and the next will be full.
> In `CRITERIA`, list the criteria that the findings and changes bear on, and say that the
> others were not rechecked. In `MUTATIONS`, list what you ran, or "none".

The `lite` paragraph stays.

### `skills/init/SKILL.md`, in the template after `test_paths`

    full_recheck_paths: []           # a step that changes one of these never gets a narrow recheck

(Changed in round 1. The draft said "is always verified in full", which is false: a `lite`
step's reduced round and a `trivial` step are not full rounds, and the key does not change
the tiers. It only rules out a narrow recheck.)

### `examples/sandy.STEP-LOOP.md`, before `fingerprint_ignored_paths`

The same line. That file is an example of a real repository, so do not invent paths for it.

### `README.md`

- Key table, after the row with `test_paths`: `full_recheck_paths`: paths that rule out a
  narrow recheck (default `[]`); `["**"]` turns narrow rechecks off.
- "What the loop guarantees", the bullet on what the verifier gets: in a narrow recheck, the
  command shows what changed since the last round.
- "What blocks a step": "Later rounds rerun it" becomes "Later full rounds rerun it".
- New section `### Narrow rechecks`, after "What blocks a step": when a recheck is narrow
  (the last round failed on `test` or `doc` alone, and only `test_paths`, `trivial_paths`,
  `docs_that_move` or `steps/` changed since); what it checks; when a round is full anyway
  (after red CI, a changed fingerprint, a new or revised plan, or when the snapshots cannot
  tell); that a step may merge on it, and its pull request then carries the last full
  round's report too; `full_recheck_paths`, that a step which changes such a path in any
  round never gets a narrow one, and that `["**"]` turns them off; how patterns are read
  (section 5); the snapshot's two limits.
- "The round cap": narrow rechecks and a `lite` step's rounds count like any other.
- "Step tiers": the `lite` row and the list of what escalates: a `lite` FAIL on anything
  but `test` or `doc` findings; on those alone, a fix and a recheck. "The full loop starts
  fresh" stays true of an escalation.
- "Tests": a line for `bash tests/narrow.sh`. "Not yet checked": add it to
  `tests/snapshot.sh` on macOS. Leave the rest of that section to step 05.

## 5. Behaviour and edge cases

- **Patterns** (changed in round 2). In all four lists a path is relative to the root and
  case-sensitive, `*` stops at `/`, `**/` means any depth, the top level included, and a
  directory stands for all in it. So the default `*.md` covers top-level Markdown only. In
  `full_recheck_paths` an entry also counts if it matches with `*` crossing `/`, and each
  entry is asked as a path and as a directory, with or without its slash. Git takes a
  pathspec with a wildcard as a whole file path, so in the other three lists a directory
  with a wildcard needs its trailing slash; without it, what is in it is not covered, which
  gives `full`. An entry in any list that cannot be trusted to match what it names gives
  `full` in every round: one with `[`, `{`, `!` or a backslash, with white space at either
  end, with `.`, `..` or an empty part in it, or with a leading `/`. (The draft read a
  pattern two ways without asking for what is in a matched directory, and said that both
  choices err towards `full`; for a wildcard directory in `full_recheck_paths` it did the
  opposite.)
- **"In this round or an earlier one"** is taken literally. The function compares every pair
  of neighbouring snapshots, from the commit the branch started at. A path in
  `full_recheck_paths` that round 1 changed and round 2 put back still gives `full`.
- **`narrow` compares only the last pair for the other lists.** That is enough: every round
  with other changes was full.
- **A first round** has two trees (the base and its own snapshot) and gives `full`.
- **The base** is the merge base, not `HEAD`: after red CI, `HEAD` holds the first commit.
- **Nothing changed since the last round** (the implementer disputes a finding): `narrow`.
- **After red CI** the first round is full. If that one fails on `test` or `doc` alone, the
  one after it may be narrow.
- **A narrow round that fails** on `behaviour` (a red gate), on `rule`, or never finishes is
  followed by a full one, by the first condition. On a `lite` step it escalates.
- **A PASS that the orchestrator sends back** (item 5) counts as a failed round. The next one
  may be narrow. The verifier is not told what was sent back; it sees the change.
- **A stale generated file** is outside the lists, so its fix gets a full round, unless its
  path is in `docs_that_move`.
- **A `full` round on a `lite` step** gets no tier and runs on `models.verifier`, as the round
  after red CI already does. It finds no frozen list, so it opens one.
- **The escalation check** runs again after each `lite` fix. A test file that the step itself
  added is not an "existing" one.
- **A path that is both** in `full_recheck_paths` and in another list: `full`.

## 6. Tests

`tests/narrow.sh`, in the style of `tests/snapshot.sh`: cut `snap`, `fp` and `narrow` out of
`skills/step/SKILL.md` (from `       narrow() (` to the line ending `|| echo full )`; fail
if one is not found), run them in a throwaway repository whose path has a space, with
`GIT_CEILING_DIRECTORIES` set, `commit.gpgsign` off and a trap that removes everything.
End with `narrow: all checks passed`, exit 1 on any failure. bash 3.2, BSD tools. No fakes:
real git, the real functions. Before round 1's snapshot, change `src/a.py`, add an
untracked `src/new.py` and an untracked `tests/new.sh`, so that "since the last round"
differs from "since the last commit". Use `'tests/**' '**/*_test.*' '*.md' 'docs/guide/'` as
the second list, unless a case says otherwise.

| # | Case | Answer |
|---|---|---|
| 1a | edit; delete (a tracked and an untracked one); rename within tests, plain and with `git mv` | narrow |
| 1b | add `tests/a/b/c`, a top-level `top_test.py`, edit `lib/deep/a_test.py` | narrow |
| 1c | edit `README.md` and a file in `docs/guide/`; edit and add files in `steps/` | narrow |
| 1d | nothing changed; a test file with a space and a newline in its name | narrow |
| 2a | a source file: tracked edited, untracked edited, added, deleted, `chmod +x`, and edited together with a test | full |
| 2b | a source file moved into `tests/`, with `git mv` and with `mv`; a test moved into `src/` | full |
| 2c | `src/x.md`; `testsx/a` | full |
| 2d | a submodule with `ignore = all` in `.gitmodules` whose commit moved; the trees made with `git update-index --add --cacheinfo 160000,<id>,src/sub` in a temporary index (two made-up ids will do) and `git write-tree`, not with `snap` | full |
| 3a | `unknown` or an unknown object id as the base, the last or this round; `unknown` as an older round with an empty first list; an empty base | full |
| 3b | a first round; no arguments; a list left out; outside a repository | full |
| 3c | an empty pattern in either list; `!x` in the second; `src/*.{py,rb}` in the first | full |
| 3d | called in `tests/`: a source change; a test change; a test change with `src/**` in the first list | full; narrow; full |
| 4a | the hash of `.git/index`, `git status --porcelain --ignored -uall` and `fp` before and after `snap` and `narrow` | the same |
| 5a | only a test changed in this round, and `src/**`, `src/`, `*.py` in the first list (round 1 changed `src/a.py`) | full |
| 5b | `**/README.md` and a changed `README.md`; `tests/t.sh` itself in the first list | full |
| 5c | `db/**` in the first list, never changed | narrow |
| 5d | `db/m.sql` changed in round 2, put back in round 3, a test changed in round 4 | full; without round 2's snapshot, narrow |
| 5e | after a commit of everything and one more test edit, `src/**` in the first list, base from `git merge-base` | full |
| 6 | `**` in the first list, a step whose only change is a top-level `README.md`; the same with an empty first list | full; narrow |

| Acceptance criterion | Proof |
|---|---|
| 1. narrow for tests, documents, `steps/` | 1a to 1d, real |
| 2. full for any other path, and when it cannot tell | 2a to 2d, 3a to 3d, real |
| 3. full for `full_recheck_paths`, this round or earlier | 5a to 5e, real |
| 4. index, tree and `fp` unchanged | 4a, real |
| 5. narrow only after `test` or `doc` alone; full after red CI, a changed fingerprint, a revised plan | *(reading)* skill item 3 "Narrow or full", item 5 |
| 6. what a narrow round does and gets | *(reading)* verifier "Narrow round"; skill "Dispatching the workers" |
| 7. D7 and D8 everywhere | *(reading)* skill item 4, escalation bullet, `lite`; README "The round cap", "Step tiers"; `grep -rn "lite\|four failed\|FAIL" skills agents README.md` finds nothing that contradicts them |
| 8. `--match-head-commit` | *(reading)* skill item 5; `gh pr merge --help` |
| 9. the tier table says "above" | *(reading)* |
| 10. `["**"]` turns narrow rounds off; the README says so | 6, real; *(reading)* README |
| 11. the pull request carries the last full report | *(reading)* skill item 5 |
| 12. (added) the call in the skill has the function's argument order, and the names in section 4 agree in all files | *(reading)* |
| 13. (added) `fp` and `snap` are unchanged | `tests/fingerprint.sh`, `tests/snapshot.sh`; `git diff skills/step/SKILL.md` |

Write no test that searches for wording. How the orchestrator and the verifier act on the
text in a live session is unverified (D10).

## 7. Verification

    bash tests/narrow.sh           # focused
    bash tests/snapshot.sh
    bash tests/fingerprint.sh
    bash tests/run.sh              # the gate: 6 run
    git diff skills/step/SKILL.md  # no line of fp or snap changed
    git status --short             # the files in section 3, this plan, and PLAN.md

`PLAN.md`'s change is the operator's: two criteria for this step, on their go.

### Mutations

In the `narrow` block of a copy's `SKILL.md`; each must turn `tests/narrow.sh` red:

- M1. no `--ignore-submodules=none`: 2d
- M2. `exclude,glob` becomes `exclude`: 1b, 2c
- M3. no `":(top)$x"` in `must`: 5a (`*.py`)
- M4. no `":(top,glob)$x"` in `must`: 5b (`**/README.md`)
- M5. `diff-tree` without `-r`: 1a
- M6. `-gt 2` becomes `-gt 1`: 3b, the first round
- M7. no `[0-9]:|`: 3a (empty base), 3c (empty pattern)
- M8. no `[01]:*[{!]*|`: 3c
- M9. no `|2:unknown`: 3a, the older round
- M10. no `':(top,exclude)steps/'`: 1c
- M11. `:/` becomes `.`: 3d
- M12. `top,` removed from `may`'s pattern: 3d
- M13. `top` removed from both of `must`'s patterns: 3d
- M14. `must` tested on the last pair only: 5a, 5d
- M15. the last `echo full` becomes `echo narrow`: 2a to 2c
- M16. `must` tested only from the base to this round, not pair by pair: 5d
- M17. `same` made from `git diff --name-only -M` and a match on the names: 2b

Not verifiable here: macOS (the `macos` workflow, after the merge), a session whose Bash
tool runs zsh (not installed here), GitHub's refusal when the head has moved, and a live
run.

## 8. Deviations and choices

- **How a pattern is read.** Nothing says so today, and the tiers leave it to the
  orchestrator. For this block it is git's `glob` rule, so the default `*.md` does not cover
  `src/x.md`. The other reading would let a Markdown file that is source (a skill, an agent)
  into a narrow round. It costs a full round where nested Markdown is only documentation,
  which `docs/**` or `**/*.md` in the settings avoids. The tiers are not changed.
  Confidence: high. Reversing it: one word in the function, two cases, one README sentence.
- **A `lite` step whose recheck may not be narrow gets a `full` round**, on
  `models.verifier`, and stays `lite`. D7 promises a recheck and does not say what happens
  if the block answers `full`. Escalating instead would throw the work away, and would make
  D7 empty in a repository with `full_recheck_paths: ["**"]`. The `lite` check again would
  go against D2. Confidence: medium. Reversing it: one sentence each in the skill and README.
- **A limit of `snap`, stated and not fixed.** A new file that is ignored and was forced into
  the index (`git add -f`) is not in a snapshot, so a change to it alone does not make a
  round full. No worker is told to stage anything. Closing it means changing `snap`, which
  step 03 fixed and tested. The skill and the README say it. Confidence: medium. Reversing
  it: one line in `snap` and a case in each of two tests.
- **The verifier can refuse a narrow round** (a blocking `rule` finding when a change alters
  what the product does). The brief does not ask for it. It covers a repository whose
  `trivial_paths` include Markdown that is its product.
- **The pull request's body is updated after a fix for red CI.** Without that, a merge on a
  narrow PASS after red CI would leave out the last full report.
- Mutations are in section 7, the form of the installed 0.3.1 that runs this step.

## 9. Out of scope

What init proposes for `full_recheck_paths` and `trivial_paths`, the upgrade notes, the
version, and the rest of "What has been checked" (step 05). `STEP-LOOP.md` of this
repository: the key is optional, and the file is the operator's. A definition of patterns
for the tiers.

## Orchestrator additions

- In the reply form of `agents/verifier.md`: a section with nothing to list says "none" on
  its own line (`BLOCKING`, `NOTES`, `FAKED`, `REAL-PROBED`, `UNVERIFIED`), as `MUTATIONS`
  already does, so that a reader or a script knows which form to expect. Said in one place.
- `narrow` answers "full" for an entry with a leading `/` or `./` in either list, as for
  `{a,b}` and `!`: it would silently match nothing. A case for each; the README's sentence
  on how patterns are read says it.
- `narrow` also unsets `GIT_ICASE_PATHSPECS`, covered in case 3e.
- Case 2c also changes `stepsx/a` and `steps.py`: both answer "full".
- The lines this step edited in `README.md` ("Step tiers", "What blocks a step", "The round
  cap") and in the skill ("What parks a step") are rewrapped, words unchanged.
