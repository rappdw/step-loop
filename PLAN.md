# step-loop 0.4.0: build plan

The plan `/step-loop:step` runs. Each step below is a brief: what must be true when
the step is done. How to build it is the planner's job, written to
`steps/NN-<slug>.md`. The loop's settings are in `STEP-LOOP.md`.

step-loop is a Claude Code plugin that builds a project one step at a time: one agent
plans, a second implements, a third verifies without having seen the second's account.
Version 0.4.0 makes a step need fewer and cheaper verify rounds, without letting a
real fault through, and records enough to show whether it worked.

## Status

| Step | Title | Depends on | Tier | Status |
|---|---|---|---|---|
| 01 | COUNT.jsonl version 2, its checks and token counts | — | | done |
| 01a | Room in COUNT.jsonl for reviews and a repository's own facts | 01 | | done |
| 02 | A hook that enforces the round cap | 01 | | done |
| 03 | Kinds of finding, a frozen mutation list, document claims | 01 | | done |
| 04 | Narrow rechecks | 02, 03 | | done |
| 05 | Init, upgrade notes and version 0.4.0 | 01a, 04 | | done |

Tier is `full` (the default, if empty), `lite` (the implementer plans; a reduced
verifier checks) or `trivial` (documentation only; no verifier). A lighter step
that turns out bigger moves to `full` by itself; only the operator sets a lighter
tier, though the loop may suggest one when they are present.

Status is `todo`, `done`, or `parked` (set in dark mode when a step needs the
operator; the operator sets it back to `todo`). A step inserted later takes a letter
suffix (`07a`) so existing numbers never move. Only the operator adds a row.

## Decisions

The operator's decisions for this plan. No agent changes a row. A row marked
`ASSUMED` was proposed by an agent and is not yet confirmed; no step starts while
one remains. The operator confirms a row by replacing `ASSUMED` with
`DECIDED <date>`. In dark mode (`/step-loop:dark`) the loop may take an `ASSUMED`
row as written and mark it `DARK <date>`; it is in force, but no step starts on it
outside dark mode until the operator reviews it (`/step-loop:dark off`).

| Id | Decision | Status |
|---|---|---|
| D1 | The mutation list freezes after verify round 1. It is the planner's mutations plus those the round 1 verifier adds, saved in the step's plan file; later rounds rerun it. A mutation that first survives in a later round is a note, unless it shows wrong behaviour, a criterion with no check at all, or a gap in source lines changed since round 1. | DECIDED 2026-12-28 |
| D2 | A step may merge on a PASS from a narrow recheck. The optional key `full_recheck_paths` (default `[]`) names paths where the last round must be a full one. | DECIDED 2026-12-28 |
| D3 | A plugin hook refuses a fifth verifier dispatch after four failed rounds, unless the operator approves more. If the refusal does not hold with permission prompts off, that goes back to the operator before release. | DECIDED 2026-12-28 |
| D4 | 0.4.0 has no separate check of the tests before the build. After 20 steps on 0.4.0, build one if more than a quarter failed round 1 on test gaps alone. | DECIDED 2026-12-28 |
| D5 | Every blocking finding has a kind: `behaviour`, `test`, `doc` or `rule`. New `behaviour` findings in two full rounds running send the step back to the planner. | DECIDED 2026-12-28 |
| D6 | The implementer lists the document claims it changed in the step's plan file, so that the verifier checks them all in round 1. | DECIDED 2026-12-28 |
| D7 | A `lite` step that fails only on `test` or `doc` findings gets a fix and a recheck. Any other `lite` FAIL still escalates to `full`. | DECIDED 2026-12-28 |
| D8 | Narrow rechecks count towards the four-round cap. | DECIDED 2026-12-28 |
| D9 | COUNT.jsonl lines carry a version number. Tokens are read from the workers' transcripts, output and cache reads apart, and are `null` when they cannot be read; the runtime's per-worker figure is never used, because it is a final context size and not spend. | DECIDED 2026-12-28 |
| D10 | Instruction text (skill and agent files) is verified by reading, as "Conventions" below says. How agents act on it in a live session is reported as unverified and does not block a step. | DECIDED 2026-12-28 |
| D11 | Before 0.4.0 is released, version 2 of COUNT.jsonl gains a `review` round kind, stop reasons for a question sent while the loop goes on, a reviewer that is unavailable and something that would be published outward, and an optional `ext` object that `check` does not interpret. Nothing in 0.4.0 writes them. | DECIDED 2026-12-28 |
| D12 | A `lite` or `trivial` step that changes a path in `full_recheck_paths` moves up to `full`, like the other reasons a step escalates. So `["**"]` makes every step run in `full`. | DECIDED 2026-12-28 |

## The count

The orchestrator appends one line to `COUNT.jsonl` in each step's commit:

    {"step": "01", "title": "<Title>", "rounds": 1, "verdicts": ["PASS"],
     "stops": [], "human_items": 0, "dark_items": 0, "tier": "full", "escalated": null,
     "started": "<UTC time>", "finished": "<UTC time>",
     "tokens": {"planner": null, "implementer": null, "verifier": null}}

It is written on one line. `rounds` counts verify rounds. `stops` lists each stop
with its reason. `human_items` counts everything that went to the operator for the
step, including stops after the pull request is open (red CI, a host check). A fix
after red CI is a further verify round and updates this line in its own commit.
`tokens` sums each role's dispatches across rounds (two verifier rounds add up).
`dark_items` counts the choices the loop took for the step in dark mode. A token
count the runtime does not report is `null`.

This is version 1 of the format, because the steps below are built by the installed
0.3.1. Step 01 builds version 2 for the plugin's users; this repository moves to it
when it upgrades.

## Conventions for every step

- **The gate is the `gate` in `STEP-LOOP.md`** and it must pass with nothing
  loosened: no skipped, deleted or weakened test, and no existing test edited
  unless the brief names it. One test suite at a time.
- **Every acceptance criterion has a check that would fail if the behaviour were
  removed.** Assert the property, not the presence of a mechanism. A check that
  only exercises a fake proves nothing.
- **Code and instructions are proven differently.** Scripts, hooks and the shell
  blocks inside a skill are code: they get tests that run them. A shell block in a
  skill is tested as `tests/fingerprint.sh` does it, extracted from the skill itself.
  A criterion marked *(reading)* is about instruction text: its check is the
  verifier reading the files, quoting the lines that meet it, and looking for any
  other line in `skills/`, `agents/` or `README.md` that contradicts it. Write no
  test that only searches for wording.
- **Mutation-test the guard, on a copy** in a scratch directory, never in this
  checkout.
- **Faked and real are stated.** Each step's plan says, for each criterion, whether
  its proof is against a fake or the real thing.
- **Scripts run on Linux and macOS:** bash 3.2, BSD tools, Python 3.9, and no
  packages to install. They live in `scripts/`; there is no top-level `bin/`.
- **Keep the instructions short.** Agents read them on every run. Replace text
  rather than add beside it, and say each rule in one place.
- **Leave `fp` in `skills/step/SKILL.md` exactly as it is.**
- **Stay inside the step.** Leave later steps' work alone even when it would be
  easy to do now.
- **Documentation moves with the code.** A change a user can see updates the
  document that describes it.

Steps 01 and 02 have untested drafts in a local git stash, commit `ce62310`. Read them
with `git show ce62310:<path>`; do not apply the stash. They are a starting point
only: where a draft and a brief differ, the brief holds.

---

## Step 01: COUNT.jsonl version 2, its checks and token counts

**Goal.** Each step leaves a line that says how many rounds it took, why they failed
and what the workers used, and a script can check and add up those lines.

**Build.**
- `skills/step/COUNT.md`: the format, in this one place. `skills/step/SKILL.md` and
  the PLAN.md template in `skills/init/SKILL.md` point to it.
- `scripts/count.py`, Python 3 standard library only: `record`, `tokens`, `check`,
  `report`. Drafts: `scripts/count.py`, `hooks/hooks.json`.
- `hooks/hooks.json`: a SubagentStop hook that notes the transcript of each
  step-loop worker, by step branch, inside the git directory.
- `tests/`: a test for the script. `tests/acceptance.sh`: a section for the hook, to
  be run where `claude -p` is logged in (this brief names that edit).

A version 2 line has `v: 2`; `step`, `title`, `tier`, `escalated`, `human_items`,
`dark_items`, `started` and `finished` as before; `rounds`, a list with one entry per
verify round: its kind (`full`, `recheck` or `lite`), its verdict, the number of
blocking findings of each kind in D5, and how many of them repeat an earlier round's;
`stops`, a list of reasons from a fixed set; and `tokens`, for each role either
`output` and `cache_read`, or `null`. A red gate counts as `behaviour`; a changed or
unknown fingerprint counts as `rule`. The verifier reports kinds from step 03 on, and
rechecks begin with step 04; nothing is released in between.

**Acceptance.**
- `check` accepts a correct version 2 line and rejects, naming the line and the
  fault: a missing or unknown key, an unknown version, tier, kind, verdict or stop
  reason, a PASS with blocking findings, a FAIL with none, a last round that is not
  a PASS, no rounds outside `trivial`, a finish before the start, and a repeated step.
- `check` rejects a line with four or more failed rounds and no `round_cap` stop.
- `check` accepts version 1 lines and says how many it did not check.
- `tokens` counts each message once although a transcript repeats it over several
  rows, counts a transcript once although its worker stopped more than once, and adds
  up a role's workers.
- `tokens` gives `null` for a role with no recorded transcript, or with one it cannot
  read or parse, never a partial sum.
- `record` notes only step-loop's own workers on a `step-*` branch, writes nothing in
  the working tree, and never fails the worker, including with malformed input or
  without `python3`.
- `report` gives the share of steps that failed round 1 on `test` findings alone (D4),
  rounds per step, and findings by kind.
- *(reading)* The orchestrator is told to write the line in the version 2 format even
  where a repository's `PLAN.md` still describes version 1, to run `check` before the
  commit, and to write `null` tokens and carry on if the script cannot run.

## Step 01a: Room in COUNT.jsonl for reviews and a repository's own facts

**Goal.** A later version can record an outside review of a step, and a repository can
record a fact of its own, without a version 3 of the format (D11).

**Build.** `skills/step/COUNT.md`, `scripts/count.py`, and `tests/count.sh` (this brief
names that edit: add cases, weaken none).

- Round kind `review`: a review from outside the loop, with its own verdict and
  findings, beside the verifier's rounds and never in place of one.
- Stop reasons `question_sent` (a question sent while the loop goes on),
  `review_unavailable` and `publish` (something that would be published outward).
- `ext`: optional, an object. `check` accepts whatever is in it.

**Acceptance.**
- `check` accepts a line with a verifier PASS, a `review` FAIL, a verifier PASS and a
  `review` PASS, and one with each new stop reason.
- Every rule for a round holds for a `review` round: a PASS with blocking findings, a
  FAIL with none and a last round that is a FAIL are rejected, and a failed one counts
  towards the four that need `round_cap`.
- `check` accepts a line without `ext`, and one with an `ext` object of any content. It
  rejects an `ext` that is not an object, and still rejects every other unknown key.
- `report` counts `review` rounds apart from the verifier's: they change neither the
  share that failed round 1 on `test` findings alone (D4) nor the rounds per step.
- Every line that was valid before is still valid.
- *(reading)* `COUNT.md` says that the loop itself writes none of these yet.

## Step 02: A hook that enforces the round cap

**Goal.** After four failed verify rounds on a step, a fifth verifier cannot be
dispatched until the operator has approved more rounds.

**Build.**
- `scripts/round-cap.sh` and a PreToolUse entry in `hooks/hooks.json`. Draft:
  `scripts/round-cap.sh`.
- `skills/step/SKILL.md`: what to do when the hook refuses, and how to record the
  operator's approval.
- `README.md`: what the hook does, and that it stops drift, not an agent set on
  getting round it, since an agent with a shell could write the approval itself.
- `tests/`: a test for the script. `tests/acceptance.sh`: a section that shows whether
  the refusal holds with permission prompts off (this brief names that edit). It
  cannot run on this machine and must be run before release (D3).

The hook does not see verdicts. The loop commits only after a PASS, so a round failed
if `HEAD` had not moved when the next round began.

**Acceptance.**
- On a step branch, four verifier dispatches at one `HEAD` are allowed and the fifth
  is refused (exit 2), with a message that says to stop, or to park in dark mode.
- A round followed by a commit does not count as failed: the round after red CI is
  allowed after three failed rounds and a pass.
- An approval of `n` rounds allows exactly `n` more. It needs the operator's words,
  and it is refused while the dark-mode marker exists.
- A dispatch of any other agent passes, whatever its prompt says, even when the
  script could not count (no git repository, unreadable state). So does a verifier
  dispatch on a branch not named `step-*`.
- A step-loop verifier dispatch that the script cannot count is refused.
- Counts are kept per branch, in the git directory; the working tree and its
  fingerprint do not change.
- *(reading)* The orchestrator is told never to record an approval the operator did
  not give in this session, and nothing in the skill offers a way past the cap.

## Step 03: Kinds of finding, a frozen mutation list, document claims

**Goal.** Round 1 finds everything it can, and later rounds judge the step against
the same target.

**Build.** `agents/planner.md`, `agents/implementer.md`, `agents/verifier.md`,
`skills/step/SKILL.md`, `README.md`.

**Acceptance.** All *(reading)*:
- The planner numbers the mutations worth trying, under a heading the later agents
  use. The implementer adds a "Document claims" section to the step's plan: each
  statement it changed in a document, with its place.
- The verifier reports every blocking finding it can find in round 1 and does not
  stop at the first. Each has a kind from D5 and says whether it repeats one from an
  earlier round.
- In round 1 the verifier runs the planner's mutations and adds its own. Its reply
  lists every mutation with its result, and the orchestrator saves that list in the
  step's plan before the fix begins.
- In a later full round the verifier reruns the saved list and applies D1. It is told
  which source lines changed since round 1, or how to see them.
- A `doc` finding blocks only if a statement is false, or a behaviour change is not
  described. Wording is a note.
- New `behaviour` findings in two full rounds running send the step to the planner,
  and a revised plan opens the mutation list again.
- The verifier still gets nothing from the implementer's reply or the orchestrator's
  opinion. What it is given is listed in one place.
- D1 weakens no other blocking rule: an unmet criterion, a red gate, a dishonest
  green or a broken rule blocks in every round.

## Step 04: Narrow rechecks

**Goal.** A fix that touches only tests or documents is checked by a short round.

**Build.** `skills/step/SKILL.md`, `agents/verifier.md`, `skills/init/SKILL.md` (the
new key in the STEP-LOOP.md template), `README.md`, `examples/sandy.STEP-LOOP.md`, and
a test in `tests/` for the shell block that decides whether a round may be narrow.

A shell block in the skill takes a snapshot of the working tree at each round, without
touching the index, and later says whether anything outside tests and documents has
changed since the last round. A step that changes a path in `full_recheck_paths` never
gets a narrow round, which meets D2 and keeps the round count simple.

**Acceptance.**
- The block answers "narrow" when only paths in `test_paths`, `trivial_paths`,
  `docs_that_move` or `steps/` changed since the last round, whether they were edited,
  added, deleted or renamed, tracked or not.
- It answers "full" when any other path changed, including a source file renamed into
  a test path, and when it cannot tell (a snapshot missing or a command failed).
- It answers "full" when the step changes a path in `full_recheck_paths`, in this
  round or an earlier one.
- It leaves the index, the working tree and `fp`'s result unchanged.
- *(reading)* A round is narrow only if the block says so and the last round failed on
  `test` or `doc` findings alone. A round after red CI, a changed fingerprint or a
  revised plan is full.
- *(reading)* In a narrow round the verifier runs the gate, checks each earlier
  finding and everything changed since, and looks for weakened tests. It gets the
  earlier findings and the changed files, and nothing from the implementer's reply.
- *(reading)* D7 and D8 hold everywhere the skill, the README and the escalation rules
  describe `lite` steps and the cap.
- *(reading)* The merge command names the commit that CI passed
  (`--match-head-commit`), so that nothing pushed later is merged with it.
- *(reading)* The tier table refers to items "above", where they are.
- `full_recheck_paths: ["**"]` turns narrow rounds off for a repository: the block answers
  "full" whatever changed, a file at the top level included. The README says so.
- *(reading)* When a step merges on a narrow PASS, its pull request carries the last full
  round's report beside the recheck's.

## Step 05: Init, upgrade notes and version 0.4.0

**Goal.** A new repository gets the right settings, an existing one knows what to
change, and `build` is ready for the operator to release.

**Build.** `skills/init/SKILL.md`, `README.md`, `.claude-plugin/plugin.json`, and any
line in `skills/` or `agents/` that steps 01 to 04 left out of date.

**Acceptance.**
- `.claude-plugin/plugin.json` says `0.4.0`, and `claude plugin validate .` passes.
- *(reading)* Init proposes a `trivial_paths` without the Markdown files that are a
  repository's product (agent instructions, a documentation site), and says why. It
  proposes `full_recheck_paths` from what it found, or `[]`.
- *(reading)* The README says what an existing repository should change on upgrade, and
  that it works if nothing is changed.
- *(reading)* The README's "What has been checked" is true. It lists what still has
  to be checked in a logged-in session before release: both new hooks, and D3 with
  permission prompts off.
- *(reading)* D12 holds everywhere the skills, the README and the example describe
  `full_recheck_paths` or what makes a step escalate, and init's template says what the
  key does in every tier.
- *(reading)* The README, the skills and the agents agree with each other and with
  D1 to D9, D11 and D12.
