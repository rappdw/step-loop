# Step 03: Kinds of finding, a frozen mutation list, document claims

No question for the operator, no change to a Decisions row, no patch file. Two choices to
know about, both in section 8: a small shell function with its own test, which the
brief's build list does not name, and how D1's words "first survives" are read.

## 1. Outcome

The planner numbers the mutations. The first full verify round runs them, adds its own,
reports everything it finds, and gives each blocking finding a kind. The orchestrator
freezes that round's mutation list in the step's plan, and later full rounds rerun it and
apply D1, with a command that shows what changed since. The implementer lists the document
statements it changed. New `behaviour` findings in two full rounds running send the step
back to the planner.

## 2. Findings

Checked on Linux, 2026-12-28, git 2.47.3, bash 5.2. Scratch files are deleted.

- **Nothing today can show what changed since round 1.** Rounds are not committed, so
  `git diff HEAD` shows the whole step and leaves out new files. `git stash create` leaves
  out untracked files too. After red CI, `HEAD` has moved as well.
- **`git diff <tree>` against the working tree does not work either:** it showed untracked
  files that exist in both as deleted. Two tree objects are needed.
- **A tree object made through a temporary index works.** The function in section 4 was
  run on a throwaway repository. It left the index, `git status --ignored` and `fp`
  unchanged; gave the same id for the same content, from a subdirectory, and before and
  after a commit of that content; and `git diff <A> <B>` showed edits to tracked and
  untracked files line by line, plus additions, deletions, renames, mode changes and
  symlinks. It prints `unknown` for an unreadable file, outside a repository, when
  `mktemp` fails, and for an untracked nested repository that has no commit.
- `git read-tree HEAD` first is needed: with an empty index, a tracked file that is also
  gitignored is lost.
- `tests/fingerprint.sh`, `tests/round-cap.sh` and `tests/acceptance.sh` cut `fp` out of
  `SKILL.md` from its first line to the line ending `|| echo unknown )`. Put the new
  function after the paragraph that follows `fp`, never before or inside it.
- `skills/step/COUNT.md` already defines the four kinds, says that they come from the
  verifier's report, and defines `repeats`. It needs no edit; the verifier's definitions
  must agree with it.
- `${CLAUDE_...}` and `$ARGUMENTS`, `$0`, `$1` are substituted in a skill's body
  (`steps/01-count-v2.md`). The new function uses none of them.
- The gate passes before the change (`gate: 4 run`). The latest `macos` run on `build`
  (step 01a) is green and ran `count.sh`, `fingerprint.sh` and `round-cap.sh`, so the
  README's "Not yet checked" is out of date about those three.

## 3. Files

| File | Change |
|---|---|
| `agents/planner.md` | a "Mutations" section in the plan; how to revise a plan |
| `agents/implementer.md` | the "Document claims" section; leaves "Mutations" alone |
| `agents/verifier.md` | first and later rounds, mutations, claims, kinds, what blocks, reply form |
| `skills/step/SKILL.md` | what the verifier is given, `snap`, freezing the list, back to the planner |
| `README.md` | what blocks a step; the guarantee about what the verifier gets; the new test |
| `tests/snapshot.sh` | new: runs `snap` as extracted from the skill |

Nothing to regenerate. `tests/run.sh` finds the new test by itself (`gate: 5 run`). Do not
edit `skills/step/COUNT.md`, `skills/init/SKILL.md`, `skills/dark/SKILL.md`, `scripts/`,
`hooks/` or an existing test.

## 4. Interfaces

The names below are used by more than one file and must be identical everywhere:

- the plan's section **"Mutations"**, its entries numbered `M1`, `M2`, ...;
- its last part, `### Frozen after round <N>, tree <id>`;
- the plan's section **"Document claims"**;
- the reply's lists `MUTATIONS:` and `BLOCKING:`.

The quoted texts are drafts. Tighten them if you can, but keep every rule in them, and
replace the old text rather than add beside it.

### `agents/planner.md`

Section 7 loses "and the mutations worth trying". A new section 8; the next two become 9
and 10:

> 8. **Mutations.** Under the heading "Mutations", which the later agents look for: the
>    changes to the code that its tests must catch, numbered `M1`, `M2` and so on, each
>    with the check that should go red. Cover every criterion that a test proves. If
>    nothing can be mutated (instruction text, say), write that.

After the paragraph "The rules file and the conventions ...":

> **Revising a plan.** If you are sent findings on a plan that exists, revise that file,
> and say at its top what changed and why. Keep the sections others added: answers,
> orchestrator additions, document claims. If "Mutations" has a part headed "Frozen after
> round ...", work the mutations that still apply into your own list and delete that
> part: this opens the list again.

### `agents/implementer.md`

After the "Hold to the rules file" list:

> **Document claims.** Before you reply, write a "Document claims" section in the step's
> plan, and bring it up to date after every fix: each statement you added or changed in a
> document (`docs_that_move` or any other), with its file and heading. Give the statement
> and its place only, no reasons and no account of your work. Check each against the code
> first. Write "None" if there are none. A `trivial` step does not need it.

And in the paragraph that starts "Do not edit `PLAN.md`": leave the plan's "Mutations"
section as it is.

### `agents/verifier.md`

**After the `lite` paragraph**, new:

> **First or later round.** Look at the plan's "Mutations" section. Without a part headed
> "Frozen after round ...", this is a first round: the mutation list is open. With one, it
> is a later round: the list is closed, and you have been given a `git diff` command that
> shows what changed since it was frozen. If the command is `unknown` or fails, treat every
> source line as changed. A source line is one outside tests, documents and `steps/`;
> code inside a skill or another Markdown file is source.
>
> Report every blocking finding you can find, above all in a first round: a finding held
> back costs another round. Do not stop at the first one, or at a red gate. If you have
> been given earlier rounds' findings, check whether each is fixed.

**Check 2.** Keep the first sentences (find the check, read it, ask whether it would fail),
the one-off script for trying a behaviour directly, "Confirm that the probe ran", PASS or
FAIL with evidence, and the four separate mutation numbers. Replace the rest ("You choose
the mutation; ..." included) with:

> Show it with mutations, on a copy of the tree in a scratch directory outside the
> repository (with `focused_test` on the copy, if it is set):
> - in a first round, run every mutation in the plan's list, then add your own, numbered
>   on from the plan's, wherever a check could still miss something. Never rely only on
>   mutations that the code's author chose;
> - in a later round, rerun every mutation in the frozen part.
>
> A mutation that survives is a blocking `test` finding if it breaks something that a
> criterion or the plan promises. Call it `equivalent` if nothing observable changes.

The `lite` paragraph keeps its rule (a mutation only where the verifier doubts a check).
It then lists in `MUTATIONS` what it ran, or "none".

**Check 5**, the `docs_that_move` bullet, add:

> Check every statement in the plan's "Document claims" against the code, and any
> changed statement in the diff that the section leaves out (the omission itself is a
> note). In a later round, check those that changed, and those that a change since the
> list was frozen could have made false. The section tells you where to look; it is not
> evidence.

**The paragraph "A finding is blocking if ..."** becomes:

> **What blocks.** A finding is blocking if an acceptance criterion is unmet or unproven,
> the gate fails, the green was obtained dishonestly, or a rule above is broken. Style
> preferences and ideas for improvement are notes. If something could not be checked on
> this machine, list it as unverified; it does not block.
>
> Give each blocking finding one kind, the first that fits:
> - `behaviour`: the step does the wrong thing, or the gate is red;
> - `test`: a check is missing, weak or dishonest;
> - `doc`: a document is false, or does not describe a change in behaviour. Nothing else
>   is a `doc` finding, unless a criterion asks for it: wording is a note. A rule broken
>   in a document is a `rule` finding;
> - `rule`: another rule of the repository or the loop is broken.
>
> Say whether it is new or repeats a finding of an earlier round: the same fault, still
> there or not fully fixed.
>
> **In a later round,** one thing blocks less: a weak check. A mutation on the frozen list
> blocks if it was killed when the list was frozen and survives now, and an earlier
> blocking finding that is not fixed still blocks. Any other weak check, a listed survivor
> that did not block included, is a note, unless it shows that the code does the wrong
> thing, the criterion has no check at all, or the gap is in source lines changed since
> the list was frozen. Everything else blocks as in a first round: an unmet criterion, a
> red gate, a dishonest green, a broken rule.

(Changed after verify round 1. The draft blocked every surviving mutation on the frozen
list, which would block in round 2 a survivor that did not block in round 1.)

(Changed after verify round 2. The draft's "Nothing else about a document blocks"
also exempted a broken rule found in a document.)

**Reply form**, two changes. After `CRITERIA`:

    MUTATIONS:
      M1. <file, and what was changed>: killed by <check> | survived | equivalent | not run, <why>
      ...

and the line under `BLOCKING`:

    1. [<behaviour | test | doc | rule>, <new | repeats round N item M>] <file:line> <what is wrong and what you observed>

Say before the form that `MUTATIONS` lists every mutation, those from the plan included,
each described well enough to be made again from that line alone, because it is saved and
rerun.

### `skills/step/SKILL.md`

**"Dispatching the workers".** The one place that lists what the verifier gets:

> Give the planner and the implementer the step number and what the items below name, and
> the implementer the plan's path. Tell no worker about another's reply except what this
> skill says to pass on.
>
> The verifier gets the following, and nothing else, in every round:
> - the step number, the plan's path, and the tier if it is `lite`;
> - the `BLOCKING` list of each earlier round, as its verifier wrote it, with the round's
>   number, and not a word about what was done since;
> - if the plan's mutation list is frozen (item 3), `git diff <tree in its heading> <this
>   round's snap>`, or `unknown` if either of them is.
>
> So it never gets the implementer's reply, what you found yourself, or your view of the
> work.

**Item 3.** Its first paragraph becomes:

> 3. **Verify.** Record a fingerprint of the working tree (`fp`) and a snapshot (`snap`),
>    then dispatch `step-loop:verifier` with what "Dispatching the workers" lists. When it
>    returns, take the fingerprint again; [the rest as it is]

`fp` and the paragraph after it stay byte for byte. After that paragraph, at the same
indentation as `fp` (7 spaces):

    `snap` prints the id of a git tree with everything in the working tree that is not
    ignored, and changes neither the tree nor the index. `git diff <id> <id>` shows what
    changed between two rounds. An `unknown` snapshot does not stop the loop.

        snap() ( d=$(mktemp -d) && export GIT_INDEX_FILE="$d/index" &&
          t=$(git read-tree HEAD && git add -A && git write-tree) || t=unknown
          rm -rf "$d"; echo "$t" )

    **The mutation list.** After a `full` round, once its second fingerprint is taken, and
    whatever its verdict: if the plan has no frozen list, copy the reply's `MUTATIONS`
    list, word for word, to the end of the plan's "Mutations" section (add the section if
    there is none), under `### Frozen after round <N>, tree <the round's snap>`. Do this
    before any fix begins. A round without such a list freezes nothing. Nobody changes a
    frozen list; only a planner that revises the plan opens it again.

**Item 4.** Keep all of its text about the cap and the hook. At its end, after
the paragraph about the operator asking for more rounds, add:

> **Back to the planner.** If the cap is not reached, and this round and the `full` round
> before it each have a new `behaviour` finding, the plan is in doubt. Count only rounds
> since the plan was written or last revised. Send all blocking findings of both rounds to
> a `step-loop:planner` to revise the plan, instead of to the implementer. Treat its reply
> as item 1 says, see that the plan no longer has a frozen list, then implement and verify
> again (items 2 and 3). Failed rounds keep adding up.

The first sentence of item 4 needs "(or to the planner, below)" or the like, so that the
two do not contradict each other.

**`lite` paragraph.** "with the step number, the plan's path and the tier `lite`, with the
model ..." becomes "with what "Dispatching the workers" lists and the model ...". That a
`lite` FAIL escalates stays: D7 is step 04.

### `README.md`

- "What the loop guarantees": the verifier gets no implementer reply and no orchestrator
  opinion; from the second round on it also gets the earlier verifiers' blocking findings,
  and a command that shows what changed since its mutation list was frozen.
- A short section "### What blocks a step", before "### How read-only the verifier is":
  the four kinds; that the first full round reports all it can find and its mutation list
  is saved in the step's plan; what a later round does with a weak check that is not on the
  list, with the three exceptions, and that nothing else blocks less; that a `doc`
  finding blocks only when a document is false or silent about a change in behaviour, and
  a rule broken in a document blocks as any other (changed after verify round 2); that the implementer
  lists the statements it changed; and that new `behaviour` findings in two full rounds
  running send the step back to the planner.
- "Tests": a line for `bash tests/snapshot.sh`.
- "What has been checked": in "Not yet checked", replace the three tests on macOS with
  `tests/snapshot.sh` on macOS (see section 2). Leave the rest to step 05.

## 5. Behaviour and edge cases

- **The state is in the plan file.** Whether a round is a first or a later one follows from
  the frozen part alone, so it survives a new session and a revised plan. Do not make it
  depend on the round's number: round 3 after a revised plan is a first round again.
- **The list is frozen after a PASS too.** Otherwise a round after red CI, or after the
  orchestrator sends something back, would open a new list.
- **A round after a `lite` or `trivial` step's red CI** is `full` and finds no frozen list,
  so it opens one. The plan may have no "Mutations" section at all.
- **An unfinished round** has no list and freezes nothing.
- **What the orchestrator found itself** (item 5's reading of the diff) goes to the
  implementer and is counted as `COUNT.md` says, but is not passed to the verifier: that
  would be the orchestrator's opinion.
- **A finding that the implementer disputes** is passed on like any other, without the
  dispute. The new verifier judges it afresh.
- **The kind matters beyond the count.** `behaviour` is first in the order because D5 now,
  and D7 in step 04, treat it more strictly. A skipped test is `test`, not `rule`, as in
  `COUNT.md`.
- **"Unproven" and D1.** A criterion with no check blocks in every round. A criterion with
  a check that turns out weak in a later round is what D1 is about. A check that asserts
  nothing, tests only a fake or was weakened is a dishonest green, and blocks.
- **The cap comes first.** After a fourth failed round the loop stops, or parks, and does
  not go back to the planner. The return to the planner is not itself a stop and needs no
  entry in `stops`, in dark mode too.
- `snap` stores objects in the git directory. Git removes them later by itself. If one is
  gone, the `git diff` fails and the verifier treats every source line as changed.
- **`snap` must be `unknown` when `git add` fails**, never a tree without that file.

## 6. Tests

`tests/snapshot.sh`, in the style of `tests/fingerprint.sh`: cut `snap` out of
`skills/step/SKILL.md` (fail if it is not found), `eval` it, and run it in a throwaway
repository whose path has a space, with `GIT_CEILING_DIRECTORIES` set and a trap that
removes everything. No fakes except `mktemp`, replaced by a shell function in cases 8 and
9 (BSD `mktemp` may ignore `TMPDIR`). End with `snapshot: all checks passed`, and exit 1 on
any failure. bash 3.2 and BSD tools.

| # | Case |
|---|---|
| 1 | clean tree, with a tracked file that is also ignored: the id equals `git rev-parse 'HEAD^{tree}'` |
| 2 | with a staged, an unstaged, an untracked and an ignored change present: the hash of `.git/index`, `git status --porcelain --ignored -uall` and `fp` are the same before and after; a second `snap` gives the same id |
| 3 | from a subdirectory: the same id |
| 4 | an ignored file changes: the same id |
| 5 | between two snaps, edit an untracked file, delete a tracked one, add one, edit the tracked and ignored one: `git diff --name-status A B` lists exactly those four; for the untracked file `git diff A B` shows only the line that changed |
| 6 | commit everything: the same id; then one more edit: `git diff` with the old id shows only that edit |
| 7 | an unreadable untracked file (skip as root, saying so); outside a repository: `unknown` |
| 8 | `mktemp` fails: `unknown` |
| 9 | `mktemp` replaced by one with a known path: that directory is gone afterwards |

| Acceptance criterion | Proof |
|---|---|
| 1. mutations numbered under a heading; "Document claims" | *(reading)* planner section 8; implementer's paragraph |
| 2. everything reported in round 1; kind; repeats | *(reading)* verifier: first or later round, what blocks, reply form |
| 3. planner's mutations run, own added, all listed, saved before the fix | *(reading)* verifier check 2 and reply form; skill item 3 |
| 4. a later round reruns the saved list and applies D1; how to see the changed lines | *(reading)* verifier; skill's dispatch list. `snap` itself: cases 1 to 9, the real function with real git |
| 5. when `doc` blocks | *(reading)* verifier's kinds |
| 6. two rounds with new `behaviour`; a revised plan opens the list | *(reading)* skill item 4; planner's "Revising a plan" |
| 7. nothing from the implementer's reply or the orchestrator; listed in one place | *(reading)* "Dispatching the workers"; no second list in item 3, item 5 or `lite` |
| 8. D1 weakens nothing else | *(reading)* the last paragraph of "What blocks" |
| 9. (added) the headings and list names in section 4 are the same in all files | *(reading)* `grep -rn "Mutations\|Frozen after round\|Document claims\|MUTATIONS" agents skills README.md` |
| 10. (added) the verifier's kinds agree with `COUNT.md` | *(reading)* the two lists side by side |
| 11. (added) `snap` changes nothing and fails closed | cases 2, 7, 8, 9, real |
| 12. (added) `fp` is unchanged | `tests/fingerprint.sh`; `git diff skills/step/SKILL.md` |

Write no test that searches for wording. How agents act on the new text in a live session
is unverified (D10).

## 7. Verification

    bash tests/snapshot.sh         # focused
    bash tests/fingerprint.sh
    bash tests/run.sh              # the gate: 5 run
    git diff skills/step/SKILL.md  # no line of fp changed
    git status --short             # the files in section 3 and this plan

For the readings, quote the lines that meet each criterion and look in `skills/`,
`agents/` and `README.md` for any that contradict them.

Mutations, in the `snap` block of a copy's `SKILL.md`. Each must turn `tests/snapshot.sh`
red (all were tried against draft cases like those above, and each was caught):

- M1. `GIT_INDEX_FILE` not set, so the real index is used: case 2
- M2. `git add -u`: case 5
- M3. `git add .`: case 3
- M4. `git add -A -f`: case 4
- M5. no `git read-tree HEAD`: cases 1, 5
- M6. no `git add`: case 5
- M7. no `|| t=unknown`: cases 7, 8
- M8. `git add -A;` in place of `git add -A &&`: case 7, the unreadable file
- M9. no `rm -rf`: case 9

Not verifiable here: macOS (the `macos` workflow, after the merge), a macOS session whose
Bash tool runs zsh (not installed here; the function uses nothing special to bash), and a
live run.

## 8. Deviations and choices

- **`snap` and `tests/snapshot.sh` are not in the brief's build list.** Criterion 4 needs a
  way to see which lines changed since round 1, and section 2 shows that nothing existing
  gives one. Code in a skill needs a test, by the conventions. Step 04 is to build a
  snapshot of the same kind; it can use this one, and still owns the answer "narrow" or
  "full" and `full_recheck_paths`. The alternative, asking the implementer which lines it
  changed, would give the verifier the implementer's account. Confidence: high. Reversing
  it: one function, one test and one bullet, until step 04 builds on them.
- **"First survives" in D1** (changed after verify round 1) is read by what blocked, not
  by the bare result. A listed mutation that was killed when the list was frozen and
  survives later blocks: D1 has the list rerun, and that survivor means that a test was
  weakened or the code changed. So does one whose survival was a blocking finding that is
  not fixed. A listed survivor that did not block then does not block later, unless one of
  D1's three exceptions holds: nobody was told to fix it. Confidence: high. Reversing it:
  one paragraph in `agents/verifier.md` and one in `README.md`.
- **A revised plan also restarts the count of "two rounds running"**, or the next round with
  a new `behaviour` finding would go straight back to the planner. The cap of four does not
  restart.
- **`trivial` steps have no "Document claims".** D6 gives its reason as the verifier, and
  they have none.
- "Mutations" becomes a section of its own in the plan. This plan still has them in section
  7, the form of the installed 0.3.1 that runs this step.

## 9. Out of scope

Narrow rounds, the block that decides them, `full_recheck_paths`, D7 for `lite` steps, D8's
wording and the tier table's "below" (step 04). Init's templates, the version, upgrade
notes and the rest of "What has been checked" (step 05). A separate check of the tests
before the build (D4).

## Orchestrator additions

- A round whose `MUTATIONS` list is "none" (nothing could be mutated) freezes too, as
  "none". Only a round without a `MUTATIONS` section freezes nothing.
- In a later round the verifier also tries new mutations on source lines changed since
  the list was frozen, because D1 lets a gap there block.
- `tests/snapshot.sh` case 10: on an unborn branch (`HEAD` cannot be read) `snap` gives
  `unknown`. It turns red when `git read-tree HEAD &&` becomes `git read-tree HEAD;`.
- `skills/step/SKILL.md` says beside `snap` that an edit inside a nested repository is
  not seen.
- `agents/verifier.md`: the later-round paragraph is rewrapped, with no change of words.
