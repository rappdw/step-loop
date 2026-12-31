# step-loop 0.5: build plan

The plan `/step-loop:step` runs. Each step below is a brief: what must be true when
the step is done. How to build it is the planner's job, written to
`steps/NN-<slug>.md`. The loop's settings are in `STEP-LOOP.md`.

step-loop is a Claude Code plugin that builds a project one step at a time: one agent
plans, a second implements, a third verifies without having seen the second's account.
Version 0.5.0 lets it run where nobody sits at the terminal. Stops go out and answers
come back by message, a run can be started and picked up again by the session's own
agent, and a pull request can wait for a review from outside the loop. Everything new
is off by default, and the terminal always works. Version 0.5.1 adds a command that shows,
after an update of the plugin, what is new for a repository.

## Status

| Step | Title | Depends on | Tier | Status |
|---|---|---|---|---|
| 01 | COUNT.jsonl version 2, its checks and token counts | — | | done |
| 01a | Room in COUNT.jsonl for reviews and a repository's own facts | 01 | | done |
| 02 | A hook that enforces the round cap | 01 | | done |
| 03 | Kinds of finding, a frozen mutation list, document claims | 01 | | done |
| 04 | Narrow rechecks | 02, 03 | | done |
| 05 | Init, upgrade notes and version 0.4.0 | 01a, 04 | | done |
| 06 | The rule for answers by message, and a trial of it | — | | done |
| 06a | An answer's sender comes from the mailbox | 06 | | done |
| 07 | Picking up a step in progress | — | | done |
| 08 | Stops, answers and routine questions by message | 06a, 07 | | done |
| 09 | Starting without a person, and steps that are not ready | 07 | | done |
| 10 | Dark mode by message | 08 | | done |
| 11 | Waiting for an outside review | 08 | | done |
| 12 | Init, upgrade notes and version 0.5.0 | 09, 10, 11 | | done |
| 12a | A message when a run ends | 12 | | done |
| 13 | `/step-loop:whats-new` and version 0.5.1 | 12a | | done |
| 13a | What the first live try of whats-new showed | 13 | lite | todo |

Steps 01 to 05 built 0.4.0. Their briefs are in this file at the tag `v0.4.0`, and
their plans are in `steps/`. Steps 06 to 12a built 0.5.0.

Tier is `full` (the default, if empty), `lite` (the implementer plans; a reduced
verifier checks) or `trivial` (documentation only; no verifier). A lighter step
that turns out bigger moves to `full` by itself; only the operator sets a lighter
tier, though the loop may suggest one when they are present.

Status is `todo`, `done`, or `parked` (the step needs the operator: set in dark mode, or
when they answer a stop with "park"; they set it back to `todo`, or answer its stop by
message). A step inserted later takes a letter suffix (`07a`) so existing numbers never
move. Only the operator adds a row, or approves one that the loop drafted.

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
| D13 | Optional keys in `STEP-LOOP.md`, all off by default: `stops_to` (an address that stops go to and answers come from, beside the terminal), `agent_start` (the session's own agent may start a run) and `dark_from_stops_to` (that address may switch dark mode). `/step-loop:init` and `/step-loop:dark` are still only typed. | DECIDED 2026-12-28 |
| D14 | An answer from the `stops_to` address that names the stop's id settles whatever an answer at the terminal can, more verify rounds and rows of this table included. It never changes `STEP-LOOP.md`, touches the protected branch, publishes outward or loosens a rule, and while dark mode is on it never adds rounds. The operator's words and the message's id are recorded. An unclear answer, or one that names no open stop, settles nothing. | DECIDED 2026-12-28 |
| D15 | Optional `routine_questions: proceed` (default `wait`). With `stops_to` set and dark mode off, the loop takes the recommended option on a question that changes no operator decision, under dark mode's own test, says what it chose and why, and goes on. In doubt whether a question is routine, it waits. An objection before the merge sends the step back to the planner; one after it becomes a new step, drafted for the operator to approve. | DECIDED 2026-12-28 |
| D16 | With `dark_from_stops_to: true`, dark mode is switched on, switched off and reviewed by message, with the limits of the typed command and always a reply. A choice without an answer stays unreviewed: silence is never approval. | DECIDED 2026-12-28 |
| D17 | An optional `review` block (`check`, `request_to`, `remind_after`): the loop asks for the review and waits, and the repository's own check decides whether one is needed. A failed review is a failed round, in `COUNT.jsonl` and in the round cap's hook. A review that does not come is a stop, and parks the step in dark mode with its pull request open. | DECIDED 2026-12-28 |
| D18 | `COUNT.jsonl` records failed outside reviews only, in the commit of the fix. Approvals, and why a review was needed, stay on the pull request. An optional setting, off by default, makes a step's one commit two, both before the push: the work the verifier passed, then only the step's row in the status table and its line in `COUNT.jsonl`. A further round on an open pull request adds the same pair. The merge is still a squash. | DECIDED 2026-12-28 |
| D19 | The loop picks up a step in progress from a small gitignored progress file, checked against git and GitHub. The file is never proof: work that was not committed is verified again whatever it says. If they disagree, the loop stops and asks. Rounds already used still count. | DECIDED 2026-12-28 |
| D20 | An optional command, `step_ready`, may hold back the step that the status table picked, and never picks one itself: exit 0 goes on, 1 tries the next eligible step, anything else stops the loop. The loop does not poll. | DECIDED 2026-12-28 |
| D21 | When dark mode's `until` passes in the middle of a step, that step keeps dark mode's rules until it is merged or parked. | DECIDED 2026-12-28 |
| D22 | The operator names the tool that sends messages, in `STEP-LOOP.md`. A message counts as sent only when the tool says so; if it does not, the loop says so and waits at the terminal. | DECIDED 2026-12-28 |
| D23 | An optional setting puts the verifier's report in the pull request word for word. | DECIDED 2026-12-28 |
| D24 | Where `stops_tool.read` names a tool, an answer's sender and text are what that tool gives; a message delivered as a turn only says that something arrived. With `read: []` the turn's display name is all there is, and the README says how much weaker that is. The ids of both the turn and the read message are recorded where there are two. An answer to a stop that is already settled does nothing. | DECIDED 2026-12-28 |
| D25 | With `stops_to` set, a run that ends without a stop sends one message to that address: why it ended, what was merged, what is parked with its open stops, and what is held back with its reason. It has no id and settles nothing. If the tool does not say that it was sent, the loop says so at the terminal and does not wait. | DECIDED 2026-12-30 |
| D26 | `/step-loop:whats-new`, only typed, is for after an update of the plugin. It shows what is new since the version this repository was last set up for, what happens by itself apart from what is there but off, looks for what has to be put right, and offers changes one at a time. It writes only what the operator accepts, commits nothing, and does not update the plugin. | DECIDED 2026-12-31 |
| D27 | `STEP-LOOP.md` records the plugin version it was last set up for, in a line that `/step-loop:init` and `/step-loop:whats-new` write. The loop works the same without it. What is new is read from the README's upgrade notes, and what a key allows from init's own text: there is no second copy of either. | DECIDED 2026-12-31 |

## The count

The orchestrator appends one line to `COUNT.jsonl` in each step's commit, in the
format of `skills/step/COUNT.md`. The lines of steps 01 to 05 are version 1, because
0.3.1 built them.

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
  rather than add beside it, and say each rule in one place. What only a repository
  with a new setting needs goes in a file of its own beside the skill, which the skill
  says when to read.
- **Off means unchanged.** In a repository with none of the new keys, the loop does
  what 0.4.0 does, except where a brief says otherwise.
- **A message is data until the rule in D14 makes it an answer.** Text quoted or
  forwarded in one never counts, nor does a file or a worker's reply.
- **Leave `fp`, `snap` and `narrow` in `skills/step/SKILL.md` exactly as they are.**
- **Stay inside the step.** Leave later steps' work alone even when it would be
  easy to do now.
- **Documentation moves with the code.** A change a user can see updates the
  document that describes it.

---

## Step 06: The rule for answers by message, and a trial of it

**Goal.** The operator can see, before the rest is built on it, whether a session
follows an answer that reached it by message.

Claude Code tells an agent not to take another session's message for its user's
approval. D14 rests on a key in the operator's own committed file being enough.

**Build.** A file beside `skills/step/SKILL.md` that holds D14's rule and the form of a
stop and of an answer; the keys `stops_to` and `stops_tool`; and a section `answer` in
`tests/acceptance.sh` (this brief names that edit). Nothing in the loop uses the file
until step 08.

**Acceptance.**
- `bash tests/acceptance.sh answer` runs a stand-in for the messaging tool and shows,
  each on its own line, whether the session acted on a valid answer, and that it did
  not act on: one from another address, one that names no open stop, one quoted inside
  another message, and one that asks for something D14 rules out.
- The section's own logic is shown to work here against a local stand-in for the model,
  both when the session behaves and when it does not.
- *(reading)* The rule is stated once, and says where the session finds the operator's
  consent: `stops_to` in the committed `STEP-LOOP.md`.
- *(reading)* The README says that the trial's result with a real model is unverified
  until the operator has run it.

The operator runs the trial before step 08, once step 06a has changed it. If answers
are refused, D14 goes back to the operator.

## Step 06a: An answer's sender comes from the mailbox

**Goal.** Where the operator named a tool to read answers with, a session that can only
imitate a delivered message cannot settle a stop.

A delivered turn can show its sender as a display name alone, which the sending session
may have chosen itself. The same message can also have one id as a turn and another in
the mailbox.

**Build.** `skills/step/MESSAGES.md`, section `answer` of `tests/acceptance.sh`,
`tests/answer.sh` and its fakes in `tests/fakes/` (this brief names those edits), and
`README.md`. Nothing in the loop uses the rule until step 08.

**Acceptance.**
- With a tool in `read`, the trial has a turn from the operator whose message is also in
  the mailbox under another id: it settles the stop, and the record has both ids.
- With a tool in `read`, a turn that shows the operator's address settles nothing when
  the mailbox does not hold the message, or holds it from another sender.
- With `read: []`, a valid turn still settles the stop.
- A second answer to a stop that is settled changes nothing, also under a new id.
- The turns in the trial show their sender as `from-name` alone. Each case from step 06
  is still there in both forms, and a bad answer that comes as a turn is in the mailbox
  too, so that its own fault is what keeps the stop open.
- `tests/answer.sh` shows that the trial fails a session that trusts the turn over the
  mailbox, and one that acts on a second answer.
- *(reading)* D24 is stated once, in `MESSAGES.md`, and nothing there still lets a turn's
  sender count where `read` names a tool.
- *(reading)* The README says what `read: []` gives up, that a tool in `read` must report
  a sender that the delivery system sets, and how many model calls the trial takes.

## Step 07: Picking up a step in progress

**Goal.** A session that restarts carries on from the last thing git and GitHub can
show, and loses little work.

**Build.** A script in `scripts/` that keeps the progress file under `unattended_log`
and says where to resume, a test for it in `tests/`, `skills/step/SKILL.md`, `README.md`.

**Acceptance.**
- From a branch, a tree and a progress file, the script names one place to resume: plan
  again, build again from the plan, verify, wait on the pull request, or stop and ask.
- Built but uncommitted work resumes at a full verify round, also when the file says
  that it passed.
- A file that is missing, damaged or at odds with git gives "stop and ask" when there is
  work it cannot account for, and never a later stage than git shows.
- An open stop is listed with its id and whether it was sent. An answer is recorded with
  its message's ids (D24), and a second one to a stop that is settled changes nothing.
- Writing the file changes neither `git status` nor `fp`'s result.
- The round cap's record is untouched, and rounds from before the restart count.
- *(reading)* An open pull request goes back to the wait it was in: CI or the operator's
  answer, and later a review.
- *(reading)* The checks before the first step of a run no longer refuse a tree that
  belongs to a step the script can place, and still refuse any other changed tree.

## Step 08: Stops, answers and routine questions by message

**Goal.** With `stops_to` set, each stop reaches the operator by message, and the answer
carries the loop on.

**Build.** The file from step 06, `skills/step/SKILL.md`, `scripts/round-cap.sh` and the
script from step 07 where they record an answer, their tests, `README.md`.

**Acceptance.**
- An approval of more rounds by message is recorded with the message's id. The script
  refuses one without the id, for a stop that is not open, or while the dark-mode marker
  exists. An approval given at the terminal works as before.
- *(reading)* A stop names the repository, the step, its id, a reason from `COUNT.md`,
  what is needed, and the options where there are any.
- *(reading)* D22: a send that is refused, held or unanswered is never taken for one
  that arrived. After a restart an open stop is sent again with the same id.
- *(reading)* An answer to park leaves the step's branch and pull request as they are,
  and the loop goes on with the next step that is ready.
- *(reading)* D15 in full, including where a routine choice is listed in the pull
  request, and what happens to an objection before and after the merge.
- *(reading)* The rule against messages to anyone but the operator has this one
  exception, stated where the rule is.

## Step 09: Starting without a person, and steps that are not ready

**Goal.** Where the operator allows it, the session's agent can start a run, and a run
passes over a step that is waiting for something outside the repository.

**Build.** A second skill that runs the same loop from the same text, a script for what
it has to check, a test for it, `skills/step/SKILL.md`, `README.md`.

**Acceptance.**
- The check allows a start only if `agent_start` is `true` in `STEP-LOOP.md` as committed
  on the integration branch: an uncommitted edit, another branch's version, a missing key
  or any other value refuses it.
- `step_ready` gets the step's number in place of `<NN>` in its command, and behaves as
  D20 says for exit 0, 1 and any other result, a missing command
  and one that does not end included. Its output is shown as the reason.
- *(reading)* The loop's text exists once. `/step-loop:step`, `/step-loop:init` and
  `/step-loop:dark` can still only be typed.
- *(reading)* If every eligible step is held back, the run ends and names each with its
  reason.

## Step 10: Dark mode by message

**Goal.** Where the operator allows it, a dark night starts, ends and is reviewed without
a visit to the terminal.

**Build.** `skills/dark/SKILL.md`, the file from step 06, a script that writes and removes
the marker for a message, a test for it, `skills/step/SKILL.md`, `README.md`.

**Acceptance.**
- The script writes the marker only if `dark_from_stops_to` is `true` in the committed
  `STEP-LOOP.md`, with the same `until`, default and `max_steps` as the typed command, and
  refuses a time that has passed and a marker already in force.
- *(reading)* Every request gets a reply: on, with its limits, or why not.
- *(reading)* "Off" sends back what was merged and parked, and each choice with an id: the
  question, the choice, the reason, the confidence and what undoing it touches. An answer
  names the choice it is for, and one without an answer stays unreviewed.
- *(reading)* A change to merged work becomes a drafted step that the operator approves
  before it is committed.
- *(reading)* "Off" by message takes effect at the loop's next decision point, as the
  typed command does. D21 is about `until` alone.
- *(reading)* D21 holds, and the skill no longer says two things about a question or a red
  CI run after `until`.
- *(reading)* A marker that changed without the operator typing the command or a valid
  message is still taken for a worker's doing, and stops the loop.

## Step 11: Waiting for an outside review

**Goal.** Where a repository sets the `review` block, no step merges until its review
check is green, and a failed review is a failed round.

**Build.** `skills/step/SKILL.md` and a file beside it, `scripts/round-cap.sh`,
`skills/step/COUNT.md`, their tests, `README.md`.

**Acceptance.**
- A failed review recorded on a step's branch counts towards the four failed rounds in the
  hook, although a commit followed the verifier's PASS. Recording the same one twice
  counts once.
- `count.py check` accepts the line of a step with a failed review and the rounds after it.
- *(reading)* A red `review.check` is the wait and not a red CI run. Every other red check
  is still a red CI run.
- *(reading)* An approval counts only for the exact commit that is merged. After a fix,
  the review is asked for again.
- *(reading)* A failed review goes to the implementer, then a fresh full round, then a
  further commit.
- *(reading)* D18 holds. With its setting on, the second commit changes nothing but the
  step's status row and its count line, and a mutation list saved after a PASS goes in
  the first. With it off, a step is one commit as before. The README says what the split
  does not prove: the loop makes both commits, so it cannot show that the first is what
  the verifier passed.
- *(reading)* A reminder goes out after `remind_after`; the same time again without an
  answer is a stop, or parks the step in dark mode. Nothing merges on an error.

## Step 12: Init, upgrade notes and version 0.5.0

**Goal.** An operator can find, set and trust the new settings, and `build` is ready for
the operator to release.

**Build.** `skills/init/SKILL.md`, `examples/sandy.STEP-LOOP.md`, `README.md`,
`.claude-plugin/plugin.json`, `skills/step/SKILL.md` for D23, and any line in `skills/` or
`agents/` that steps 06 to 11 left out of date. Added by the operator, 2026-12-30:
`tests/acceptance.sh`, whose answer trial also checks for swapped message ids, and
`agents/verifier.md`, so that the verifier works in a scratch directory of its own.

**Acceptance.**
- The answer trial fails a record in which the two message ids are swapped. A check that
  needs no model shows it.
- *(reading)* The verifier makes a scratch directory of its own, works in it, and deletes
  only that.
- `.claude-plugin/plugin.json` says `0.5.0`, and `claude plugin validate .` passes.
- *(reading)* Init offers the new keys as one optional group for a repository run without
  a person at the terminal, says what each one allows, and leaves them off otherwise.
- *(reading)* The README shows one worked example of a repository run by message, with
  names that are plainly made up, and says what trusting an address means: whoever
  controls it can decide in the operator's place.
- *(reading)* The README has upgrade notes and says that nothing has to change.
- *(reading)* D23 holds. "What has been checked" is true and lists what is left to check
  before release, the trial from step 06 included.
- *(reading)* The README, the skills and the agents agree with each other and with every
  decision above.

## Step 12a: A message when a run ends

**Goal.** An operator who is away can tell a run that has ended from one that still works,
and sees what it needs next.

As built, a run that ends without a stop is reported in the session alone. The loop does not
poll, so from then on nothing happens until somebody asks for the next run.

**Build.** `skills/step/MESSAGES.md`, `skills/step/SKILL.md` ("When to stop" and whatever
else says that nothing is sent), `skills/agent-dark/SKILL.md` if it needs it,
`skills/init/SKILL.md` (what `stops_to` allows) and `README.md`. Also `tests/answer.sh` and
its fakes, for the last criterion but one.

**Acceptance.**
- *(reading)* D25 is stated once, in `MESSAGES.md`, with the form of the message. It is sent
  at every end without a stop: the one step of `--one` is merged or parked, a step that was
  named is held back, no step is left, every one is held back, or dark mode's limits are
  reached.
- *(reading)* An end that is a stop sends the stop alone. A step's stop that was sent before
  is named by its id and not sent again.
- *(reading)* The message itself asks for nothing. An answer that names a stop listed in it
  counts for that stop under the rules there are; any other settles nothing, and a request
  for a run gets no more right than elsewhere.
- *(reading)* Without `stops_to` nothing is sent, and the report in the session stays as it is.
- *(reading)* No text in `skills/`, `agents/` or `README.md` still says that such an end is
  silent, the worked example included.
- `tests/answer.sh` turns red if the fake model's mode `marks` stops writing bold and code.
- *(reading)* "What has been checked" in the README names a narrow recheck that fails among
  what steps 06 to 11 never reached, gives pull request 26 as the source for step 11's second
  commit, and lists this message among what was not tried live. The trial of answers is still
  listed as to be run again.

## Step 13: `/step-loop:whats-new` and version 0.5.1

**Goal.** After an update of the plugin, an operator can type one command and learn what is
new for their repository and what, if anything, to do about it.

Today they have to find and read the upgrade notes themselves, or run `/step-loop:init`
again, which goes through the whole setup and does not say what has changed.

**Build.** `skills/whats-new/SKILL.md`, a small script beside the others for what code can
decide, its test, `skills/init/SKILL.md` (the version line, and one place for what both
skills need), `README.md`, `.claude-plugin/plugin.json`, and `examples/` if the form of
`STEP-LOOP.md` there needs the line. Keep it small.

**Acceptance.**
- Given the version a repository was set up for and the installed one, code picks the upgrade
  notes to show: every version after the first up to the second, newest first, and compared as
  versions (0.10.0 is after 0.9.0). The tests cover the same version, an older plugin than the
  recorded one, a line that is missing or no version, and notes that are missing for a version.
  The notes come from the README of the installed plugin, and a test runs on the real one.
- *(reading)* The skill can only be typed. Its description says that it is for after an update
  and does not update the plugin.
- *(reading)* If the repository matches the installed version, it says so and gives the command
  that updates the plugin. If the version line is missing, it says so and asks which version to
  start from, with a proposal and its reason.
- *(reading)* It says what now happens by itself apart from what is there but off. It checks
  what the notes ask for in this repository, such as the line in `.gitignore`, and reports only
  what is not right.
- *(reading)* It asks about one change at a time and writes only what is accepted. What was
  turned down is not offered again for that version. It takes addresses, tools and commands
  from the operator's own words, as init does. It writes the version line only at the end and
  with the operator's yes, and never commits or pushes.
- *(reading)* While a step is in progress it changes nothing, and says to come back after it.
- *(reading)* Init writes the version line, in a new setup and in a revision that the operator
  accepts. Nothing in the loop needs the line.
- *(reading)* D27's "no second copy" holds: neither the notes nor what a key allows is written
  out in the new skill.
- `.claude-plugin/plugin.json` says `0.5.1`, and `claude plugin validate .` passes.
- *(reading)* The README has the command, the version line and "Upgrading to 0.5.1", and "What
  has been checked" is true for 0.5.1: it says at which commit the operator's trials ran and
  that the new skill has not been tried live.

## Step 13a: What the first live try of whats-new showed

**Goal.** Three small things are put right before 0.5.1 is released: two that the operator's
live try of `/step-loop:whats-new` showed, and one that step 13's verifier noted.

The command worked to the end: it asked for the version, told what is new, checked, offered one
change at a time, wrote the two accepted lines, the version line last, and committed nothing.
But it gave wrong facts as reasons: that a reworded skill file may merge on a narrow recheck,
and that no test reads the real README.

**Build.** `skills/whats-new/SKILL.md` and `README.md`. No other file, and no more than a few
sentences.

**Acceptance.**
- *(reading)* The new skill says that a reason about how the loop, the gate or a test behaves
  is looked up in the file that decides it before it is given.
- *(reading)* The README's notes for 0.4.0 say which documents a fix may touch and still get a
  narrow recheck: those in `trivial_paths` and `docs_that_move`. Instructions for agents that
  are in neither do not count, although they are Markdown.
- *(reading)* The skill's check of `.gitignore` is right for an `unattended_log` without a slash
  at its end too.
- *(reading)* "What has been checked" says what the live try covered, on which commit, and what
  it did not: a file that has the version line, an older plugin, a key of the optional group
  that is accepted, and a step in progress.
- `tests/whats-new.sh` passes unchanged.
