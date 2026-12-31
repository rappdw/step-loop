# step-loop

A Claude Code plugin that takes a project from a written plan to merged code, one
step at a time. Each step of `PLAN.md` goes through three agents with separate
contexts: a **planner**, an **implementer** and a **read-only verifier**. A step that
passes is committed, opened as a pull request against an integration branch, and
merged once CI is green (and, where you ask for it, once an
[outside review](#waiting-for-an-outside-review) has passed); then the loop moves on to the
next step. The operator decides what is built, confirms the decisions the loop runs on, and
alone moves the protected branch.

The loop merges pull requests, so it is opt-in: install it in a repository on
purpose, and run `/step-loop:init` there before the first `/step-loop:step`.

> The commands are `/step-loop:init`, `/step-loop:step`, `/step-loop:dark` and
> `/step-loop:whats-new`, with a **colon**.
> `/step-loop/init` does nothing, and Claude cannot start these skills for you. With
> `agent_start` set, it can start a run [through another skill](#starting-without-a-person),
> and with `dark_from_stops_to` set, switch dark mode [for a message of yours](#by-message).

## Install

From the `sandy-plugins` marketplace:

```
/plugin install step-loop@sandy-plugins
```

Then, in the repository:

```
/step-loop:init                 # inspect, ask, write STEP-LOOP.md (+ PLAN.md skeleton)
/step-loop:step                 # run the next ready step, then the one after
/step-loop:step 06 --one        # run step 06 only
/step-loop:dark on --until 07:00   # going away: decide, record, park, keep going
/step-loop:dark off             # back: review what was decided, one at a time
/step-loop:whats-new            # after an update: what is new, and what to change
```

Those four skills run only when you type them; Claude does not start them on its own. Two
more are for Claude alone: `step-loop:agent-start`, which works only with `agent_start: true`
(see [Starting without a person](#starting-without-a-person)), and `step-loop:agent-dark`, which
acts on your messages about dark mode, and switches it only with `dark_from_stops_to: true`
(see [By message](#by-message)).

## What is in it

| Component | Name | Role |
|---|---|---|
| Skill | `/step-loop:step` | The orchestrator. Dispatches the three agents, fingerprints the tree around the verifier, sweeps leftover processes, commits, opens the pull request, waits for CI, merges. With `review` set, asks for an outside review and waits for it. With `stops_to` set, sends each stop, and word that a run has ended, by message too. Never plans, implements or verifies itself. |
| Skill | `/step-loop:dark` | `on`, `off` or `status`. Dark mode, for when the operator is away; `off` reviews what was decided. |
| Skill | `/step-loop:init` | Inspects the repository, asks what it cannot work out, writes `STEP-LOOP.md`, and a `PLAN.md` skeleton, `COUNT.jsonl` and `steps/` if missing. |
| Skill | `/step-loop:whats-new` | For after an update of the plugin. Shows what is new since the version `STEP-LOOP.md` was last set up for, checks what has to be put right, and offers changes one at a time. Does not update the plugin, and commits nothing. |
| Skill | `step-loop:agent-start` | How the session's own agent starts a run, or goes on with a step in progress, where `agent_start: true`. It runs the loop of `/step-loop:step` from the same text. Nobody types it. |
| Skill | `step-loop:agent-dark` | What the session does with a message from `stops_to` about dark mode: switches it on or off, sends the review and takes your answers. Nobody types it. |
| Agent | `step-loop:planner` | Writes `steps/NN-<slug>.md`. Changes nothing else. |
| Agent | `step-loop:implementer` | Builds the plan, runs the gate to green. Does not commit. |
| Agent | `step-loop:verifier` | Judges the working tree against the plan and the criteria. No file-editing tools. |
| Hook | `SubagentStop` | Notes where each worker's transcript is, inside the git directory. Acts only for step-loop's workers on a `step-*` branch. |
| Hook | `PreToolUse` | Refuses a fifth verifier after four failed rounds. Acts only for step-loop's verifier, on a `step-*` branch. |
| Script | `scripts/round-cap.sh` | What that hook runs; also records the operator's approval of more rounds, typed or by message, and counts failed outside reviews. |
| Script | `scripts/count.py` | Checks and adds up `COUNT.jsonl`, and reads the workers' token use from their transcripts. |
| Script | `scripts/progress.py` | Keeps the record of the step in progress and the open stops, and says where a restarted session goes on ([Picking up a step](#picking-up-a-step)). |
| Script | `scripts/review.py` | Says what the checks of a commit mean where `review` is set, and waits for them. |
| Script | `scripts/start.py` | Checks that `agent_start` allows a start, and asks `step_ready` whether a step can start. |
| Script | `scripts/dark.py` | Writes and removes the dark-mode marker for a message, where `dark_from_stops_to` allows it, and remembers the requests, so that each message works once. |
| Script | `scripts/whats-new.py` | Compares `set_up_for` with the installed version, and prints the upgrade notes between the two from the installed README. |

## Per-repository settings: `STEP-LOOP.md`

Everything specific to a repository lives in one file at its root, written by
`/step-loop:init` and owned by the operator. The loop's skill and the agents read it; none
of them writes it. `/step-loop:whats-new` writes there only what you accept.

| Key | Meaning |
|---|---|
| `set_up_for` | The plugin version this file was last set up for, written by `/step-loop:init` and `/step-loop:whats-new`. Only the latter goes by it; the loop works the same without it. |
| `gate` | The command that runs every test. Must pass before the run and after every step. |
| `focused_test` | Optional narrower form, used while working and for mutation probes. |
| `integration_branch` | Where steps are merged (e.g. `build`). |
| `protected_branch` | Never touched by the loop (e.g. `main`). |
| `ci` | `required` (merge only when every run for the head commit passed) or `none`. With `review` set, see [Waiting for an outside review](#waiting-for-an-outside-review). |
| `issues` | `true` if each step names an issue in the tracker. |
| `commit_title`, `pr_title`, `issue_trailer` | Title formats and the closing trailer, with `<NN>`, `<Title>`, `<issue>` filled in by the loop. |
| `read_only_paths` | Paths no step edits. `.claude/` and `STEP-LOOP.md` always are. A change there ships as a patch file for the operator (a host action). |
| `rules_file` | The repository's rules (default `CLAUDE.md`). |
| `docs_that_move`, `regenerate` | Documents a behaviour change must update; scripts that regenerate generated files. |
| `operator_decisions` | Where operator decisions live besides `PLAN.md`'s Decisions table. |
| `process_limit`, `suite_end_markers` | Facts the Processes rules quote. Waiting is always on a process's exit, never on a line of output. |
| `models` | Per-agent model, passed at dispatch (defaults: opus, sonnet, opus; `verifier_lite`: sonnet). |
| `tier_limits`, `trivial_paths`, `test_paths` | Step tiers: the size a `lite` step may reach, the documentation-only paths a `trivial` step may touch (never Markdown that is the product), and where tests live (editing an existing one sends a lighter step to the full loop). |
| `full_recheck_paths` | Paths that need the full loop (default `[]`): a step that changes one runs in `full` and gets no [narrow recheck](#narrow-rechecks) after that. `["**"]` does this for every step. |
| `fingerprint_ignored_paths` | Gitignored paths to include in the verifier's fingerprint (opt-in). |
| `unattended_log` | The gitignored directory for the progress file, the kept stops, the dark-mode marker, decision logs and the requests about dark mode that came by message (default `.step-decisions/`). |
| `stops_to` | The address that stops, and word that a run has ended, go to and that answers come from (default: none; see [Stops and answers by message](#stops-and-answers-by-message)). |
| `stops_tool` | The tools that send a message (`send`), tell what became of it (`outcome`) and give an answer's sender and text (`read`). |
| `routine_questions` | `wait` (default) or `proceed`: with `stops_to` set, the loop takes the recommended option on a routine question and says so. |
| `agent_start` | `true` if the session's own agent may start a run (default `false`; see [Starting without a person](#starting-without-a-person)). |
| `step_ready` | A command that may hold back the step the loop is about to start (default: none). |
| `dark_from_stops_to` | `true` if a message from `stops_to` may switch dark mode (default `false`; no effect without `stops_to`; see [By message](#by-message)). |
| `review` | A check that must be green before a step merges, where the review is asked for and when to remind (default: none; see [Waiting for an outside review](#waiting-for-an-outside-review)). |
| `split_commit` | `true` for two commits per step (default `false`; see [Two commits for each step](#two-commits-for-each-step)). |
| `verbatim_report` | `true` puts the verifier's report in the pull request word for word (default `false`; see [The verifier's report](#the-verifiers-report-in-the-pull-request)). |

The prose sections, **Sandbox rules**, **Platform caveats** and **Notes**, carry the
rest: commands never to run on this machine, what it cannot prove (carried as
unverified in every report), host commands for known problems. A worked example is
[`examples/sandy.STEP-LOOP.md`](examples/sandy.STEP-LOOP.md).

**Why the repository root.** Some sandboxes mount `.claude/` read-only, so a file
there could not be written by `/step-loop:init` inside them, and the loop's own
"never touch `.claude/`" rule would stand in the operator's way. At the root it is an
ordinary committed file the operator edits like any other. It is protected three
ways, all built into the plugin rather than into the file: the skill and the agents
treat it as read-only; the orchestrator records its hash when the run starts and
stops the loop if it changes after any worker; and the verifier blocks a diff that
touches it. The loop refuses to start while it is uncommitted. Settings can add rules
to the loop, never loosen it.

## What the loop guarantees

- Three separate contexts; the orchestrator never plans, implements or verifies.
- The verifier gets no implementer reply and no orchestrator opinion. From the second
  round on it also gets the earlier verifiers' blocking findings, and, once its
  mutation list is frozen, a command that shows what changed since. In a narrow
  recheck, the command shows what changed since the last round instead.
- No step starts while a row of `PLAN.md`'s Decisions table says `ASSUMED` (or,
  outside dark mode, `DARK`), unless you have answered for that row
  [by message](#by-message) and the answer waits in the decision log to be written.
- It stops and asks on: a choice that is the operator's, four failed verify rounds, a
  verifier the round cap's hook refuses, a red or missing CI run, a merge refused because
  the branch's head moved, a host action, a model's refusal, a step this machine cannot
  verify, a change a worker made to `STEP-LOOP.md` or the dark-mode marker, an outside
  review that cannot be had, a step in progress that it cannot pick up
  ([Picking up a step](#picking-up-a-step)), a `step_ready` that fails in another way than
  exit 1, and anything else that makes the next step untrustworthy. It asks at the terminal,
  and with `stops_to` set [by message too](#stops-and-answers-by-message).
- Never force-push, never amend a pushed commit, never merge on non-green checks,
  never touch the protected branch, publish nothing outward. The loop sends no message to
  anyone but the operator in the session, with two exceptions: the messages to `stops_to`,
  and, where `review` is set, those to `review.request_to`.
- Workers run in the foreground, stop what they start, and say so; the orchestrator
  sweeps leftover processes after every worker, and the verifier reports any it
  finds.

### What blocks a step

A step is blocked by an unmet or unproven acceptance criterion, a red gate, a
dishonest green or a broken rule. Each blocking finding has a kind: `behaviour` (the
step does the wrong thing, or the gate is red), `test` (a check is missing, weak or
dishonest), `doc` or `rule`. A `doc` finding blocks only if a document is false or
silent about a change in behaviour, or a criterion asks for more; a rule broken in a
document blocks like any other. The implementer lists, in the step's plan, the
document statements it changed, and the verifier checks them.

The first full round reports every blocking finding it can find. It runs the
planner's mutations and adds its own, and that list is saved in the step's plan
before any fix. Later full rounds rerun it, and try new mutations on source lines
changed since it was saved. In a later round, a listed mutation that was killed and
now survives blocks, and so does an earlier blocking finding that is not fixed. Any
other weak but honest check is only a note, unless it shows that the code does the
wrong thing, the criterion has no check at all, or the gap is in those changed lines.
Nothing else blocks less.

New `behaviour` findings in two full rounds running send the step back to the
planner, and the revised plan opens the mutation list again. The cap of four failed
rounds still holds.

### Narrow rechecks

A recheck is narrow when the last round failed on `test` or `doc` findings alone and
only `test_paths`, `trivial_paths`, `docs_that_move` or `steps/` changed since. The
verifier then runs the gate, checks that each earlier finding is fixed, reads what
changed, and applies the rules to those changes. It does not check every criterion
again.

A round is full all the same after red CI, after a failed outside review, after a changed
fingerprint, after a new or revised plan, and when the loop's snapshots of the tree cannot
tell. A step may merge on a narrow PASS; its pull request then carries the last full round's
report too (for a `lite` step without one, the last reduced round's).

`full_recheck_paths` names paths where that is not enough. A `lite` or `trivial` step
that changes one [moves up to `full`](#step-tiers), and no step gets a narrow recheck
after changing one. So `["**"]` makes every step run in `full` and turns narrow
rechecks off. The step's own plan in `steps/` counts, so `*.md` does the same. An
entry that matches nothing, a misspelt one for example, is not reported and has no
effect.

How patterns are read here, in all four lists: a path is relative to the repository's
root and case-sensitive, `*` stops at `/`, `**/` means any depth with the top level
included, and a directory stands for all that is in it. So `*.md` covers top-level
Markdown only. A `full_recheck_paths` entry also counts if it matches with `*`
crossing `/`, and works with or without a trailing slash. In `test_paths`,
`trivial_paths` and `docs_that_move`, write a directory whose name has a wildcard
with its trailing slash (`**/fixtures/`); without it, what is in the directory is not
covered. Every round is full if any of the four lists has an entry with `[`, `{`, `!`
or a backslash, with a space at either end, with `.`, `..` or an empty part in it
(`./src`, `a//b`), or starting with `/`. Such an entry in `full_recheck_paths` also
moves every `lite` and `trivial` step up to `full`.

The snapshot does not see an edit inside a nested repository, or to an ignored file
that was forced into the index, so a change there alone does not make a round full.

### How read-only the verifier is

**Writes are detected, not prevented.** The verifier has no `Edit`, `Write`,
`NotebookEdit` or `Agent` tool. It keeps `Bash`, because it must run the gate and
its probes, and a shell can write. So the orchestrator fingerprints the working tree
before and after it. The function, `fp` in `skills/step/SKILL.md`, uses only git and
bash. It hashes `git status`, `git diff HEAD --binary`, and each untracked, not
ignored path: a file by its content, a symlink by its target, a nested repository by
its name.

Any change to tracked files, the index or untracked (not ignored) files fails the
round, whatever the verdict. It fails closed: if any part of it fails (a file it
cannot read, a path that vanishes while it runs), it prints `unknown`, which stops
the loop before the verifier and fails the round after it. Its limits: gitignored
files are left out by default, because gates write them (logs, caches); name paths
in `fingerprint_ignored_paths` to include them. Writes outside the checkout, and
inside a nested repository, are not seen.

Each worker is told to make a scratch directory of its own and to delete only that; nothing
enforces it.

A plugin agent cannot carry its own hooks, and a hook that guessed whether a shell
command writes would be a blocklist over shell syntax, so there is no such guard.

### The round cap

A step stops after four failed verify rounds. Narrow rechecks and a `lite` step's
rounds count like any other. The skill says so, and a `PreToolUse` hook holds the
orchestrator to it: `scripts/round-cap.sh` notes each dispatch of
`step-loop:verifier` on a `step-*` branch, in the git directory (nothing in the
working tree changes), and refuses the next one once four rounds have failed. It does
not see verdicts: a round counts as failed if no commit followed it before the next
one, so an interrupted round counts too. A commit that parks a step does not count as one,
nor does the merge that brings the integration branch into a parked branch. When the
operator asks for more rounds, the orchestrator records the number with their words; that
is refused before the cap is reached, and while the dark-mode marker exists, expired or
not (switch dark mode off first: type `/step-loop:dark off`, or send it where
`dark_from_stops_to` is `true`). An approval that came by message
also needs the id of an open stop and the message's id, and is recorded on the branch of
that stop's step, whatever is checked out, so it works for a parked step too. It needs
`python3` and the stop as the loop recorded it, and it settles the stop. A verifier
dispatch that cannot be counted (no repository, a detached `HEAD`, state it cannot read or
write) is refused, while every other agent passes.

A failed [outside review](#waiting-for-an-outside-review) counts as a failed round too, once
for each commit, although a commit followed the verifier's PASS: the loop records it with
`scripts/round-cap.sh review <commit>`, also while the dark-mode marker exists. So it is
counted because the loop records it, and one that it does not record is not counted.

Its limits:

- It stops drift, not an agent set on getting round it: an agent with a shell could
  write the approval itself. Nor can the script tell whether an approval recorded as
  typed at the terminal really was: it sees no message, and checks neither a sender nor
  that `stops_to` is committed.
- It sees only new dispatches with the Agent tool, not a continued verifier.
- It counts on the branch of the repository that holds the session's current
  directory. If that is another repository, one nested in the project for example, on
  a branch not named `step-*`, verifiers go uncounted, even though the project itself
  is on a step's branch.
- If the hook cannot run at all (the script or `bash` is missing, or it takes more
  than 30 seconds), Claude Code lets the dispatch through.
- Any other commit on the step's branch after a failed round (one made by hand, or a
  branch made again from a newer integration branch) takes one failed round off the
  count. A branch name used again in the same clone keeps its old count.

## Step tiers

A typo fix should not cost what a new feature does. `PLAN.md`'s status table can give
a step a tier:

| Tier | What runs |
|---|---|
| `full` (default) | planner → implementer → verifier |
| `lite` | the implementer writes a short plan and builds it; a reduced verifier on a cheaper model checks it, with the fingerprint. A FAIL on `test` or `doc` findings alone gets a fix and a recheck (narrow if it may be, else full), and the step stays `lite` |
| `trivial` | documentation only (`trivial_paths`): implementer, gate, CI and the orchestrator's read of the diff; no verifier |

The operator sets tiers. Outside dark mode, the loop may suggest one and ask; in dark
mode it never does. With `**` in `full_recheck_paths` every step is `full` from the
start, and the loop suggests none.

A lighter step moves to `full` by itself, on rules rather than judgement:

- a `trivial` step touching anything outside `trivial_paths` but its own plan, or
  changing something that is not documentation;
- a `lite` step over `tier_limits`;
- an existing test edited;
- a protected, decision or generated file touched;
- a path in `full_recheck_paths` changed;
- a red gate;
- the implementer's report that the step does not fit its tier;
- a `lite` step's verify round that fails on anything but `test` and `doc` findings,
  after red CI too.

The lighter attempt is stashed and the full loop starts fresh. If the pull request is
already open, its commits stay, and the full loop adds to them. Every rail holds in
every tier. `COUNT.jsonl` records each step's `tier` and whether it escalated, so you
can see whether lighter tiers let anything through.

## Picking up a step

A session can end in the middle of a step. When you type `/step-loop:step` again, or the
session's agent [starts a run](#starting-without-a-person), the loop goes on with that
step. While it runs, it keeps a small record in `<unattended_log>progress.json` (the step,
its branch and tier, each verify round and failed review with its findings, when a review was
asked for, the stops), and `scripts/progress.py resume` compares it with git and names one
place:

- `plan`: nothing to build from yet; plan again;
- `build`: build from the plan, or fix the last round's findings;
- `verify`: there is work that is not committed, which always gets a full round, whatever
  the record says of an earlier one (a `trivial` step, which has no verifier, has all its
  checks again instead). So does a step on which nothing has changed since a failed outside
  review;
- `count`: with [`split_commit`](#two-commits-for-each-step), the first of a step's two
  commits is there and the second is not; the loop makes it;
- `pr`: the work is committed; the loop looks at GitHub and waits for CI, the review or your
  answer again;
- `ask`: the record and git disagree, or there is work without a record; the loop stops and
  asks.

(`none` means that no step is in progress.) Open stops are listed again, those of a parked
step included, which are kept in `<unattended_log>stops.json`. A branch whose newest
commit parks it never counts as ready for CI: nothing under that commit counts as passed.
To take a parked step up again, tell the loop to go on with its branch, or, while its stop
is unanswered, [answer that stop by message](#stops-and-answers-by-message). It merges the
integration branch into it, plans again and verifies in full. The record is never proof.
The loop stops and asks when the file and git or GitHub disagree, also when recorded work
is gone (it may be in `git stash list`). The integration branch is brought up to date and
its gate run before the next new step. An old branch of a merged step is left alone, and
the new one gets another name; one that is not merged stops the loop. Failed rounds from
before the restart still count.

The loop also stops if you name another step than the one in progress, or if another
`claude` process works in this checkout. In [dark mode](#dark-mode) a step in progress that
it cannot pick up, for any of these reasons, ends the run; a branch that is not merged, found
when a step is to be started, parks that step and is left as it is.

Not kept: a worker's unfinished thinking, and a step without a record. Limits:

- The file needs `python3` and a gitignored `unattended_log`; without them nothing is
  recorded and a restart asks, as before.
- A change made by hand while an implementer was due is taken for the implementer's, and is
  verified with the rest. Work lost then is noticed only if none of it is left.
- Do not run two sessions in one checkout.

## The count

Each step's commit adds one line to `COUNT.jsonl`: the step's tier, each verify round
with its verdict and its blocking findings by kind (a failed
[outside review](#waiting-for-an-outside-review) is a round of its own), why the loop stopped,
what went to the operator, and each role's output and cache-read tokens (`null` when they
cannot be read). A line may also have an `ext` object for the repository's own facts,
which `check` accepts as it is. The format is
[`skills/step/COUNT.md`](skills/step/COUNT.md); lines from before version 2 stay as
they are.

To check the lines and to add them up, run the script with the path of a
`COUNT.jsonl` (default: the one in the current directory), from a checkout of this
repository or from the installed copy under `~/.claude/plugins/cache/`:

```
python3 <step-loop>/scripts/count.py check [file]
python3 <step-loop>/scripts/count.py report [file]
```

`count.py`, the `SubagentStop` hook and `progress.py` need `python3`. Without it the loop
still runs, the lines are not checked, tokens are `null` and no progress is recorded. The
round cap needs it only to record an approval that came by message. `scripts/start.py` needs
it too: without it a run cannot be started by the agent, and with `step_ready` set the loop
stops. `scripts/dark.py` needs it as well: without it dark mode cannot be switched by
message. `/step-loop:whats-new` needs it too, and stops without it. With `review` set,
nothing merges without it, since `scripts/review.py` needs it. A session that allows only
listed commands has to allow `scripts/progress.py` as well as `count.py`, `start.py` where
`step_ready` is set, `dark.py` where `dark_from_stops_to` is `true`, and `review.py` and
`round-cap.sh` where `review` is set.

## Dark mode

`/step-loop:dark on` is for when the operator will be away for hours. Until it ends
(`--until HH:MM`, or twelve hours by default; `--max-steps N` caps the steps), the
loop:

- **decides** what it would have asked: it takes the recommended option on a
  planner's question or an `ASSUMED` Decisions row (marking that row `DARK`), and
  makes one fix attempt on a red CI run that belongs to the step. Each choice goes
  into a decision log under `unattended_log` before it is acted on, under an id of its
  own: the question, the options and their trade-offs, the choice and why, a
  confidence, and what reversing it would touch. The step's pull request lists them
  too;
- **parks** a step it may not decide (no recommendation; low confidence on a costly
  choice; a change to a `DECIDED` or `DARK` decision), and one that hits a hard stop
  (four failed rounds, a verifier the hook refuses, an outside review that cannot be had,
  red CI after the fix attempt, CI that never starts, a merge refused because the head moved,
  a host action, a refusal, a step this machine cannot verify, a branch of the step that is
  there already and not merged, which is left as it is). It sets the step to `parked`, leaves
  its work on its branch, and moves on to the next step that does not depend on it. A step
  that [`step_ready`](#starting-without-a-person) holds back is not parked, and does not
  count towards `--max-steps`;
- **ends the run** on anything that makes the next step untrustworthy: a change to
  `STEP-LOOP.md` or the marker by a worker, a red gate on the integration branch, an
  `unknown` fingerprint, failing `gh` authentication, a pull that is not a
  fast-forward, a tree it cannot clean, scratch space it cannot free, a step in progress
  that it cannot [pick up](#picking-up-a-step), a `step_ready` that fails in another way
  than exit 1.

When the end time passes in the middle of a step, that step keeps these rules until it is
merged or parked, and then the run ends.

Every rail holds in dark mode: no push to the protected branch, no force-push, no
merge on red, nothing published, the read-only verifier and its fingerprint. Merges
still go only to the integration branch, so promoting it is where dark choices get
looked at before they reach the protected branch.

`/step-loop:dark off` ends dark mode and reviews the night: what merged, what parked
and why, then each decision that has no review yet, one at a time, costliest to reverse
first. Kept decisions become `DECIDED`; changed ones become new steps. Both go to a
`dark-review-<date>` pull request, with what you settled by message and nobody has carried
out yet; it is pushed and merged only on the operator's word.

Only the operator can start `/step-loop:dark`, and the agents may not touch the marker,
with one exception: where `dark_from_stops_to` is `true`, a script writes and removes it
for a message from `stops_to`. The orchestrator checks the marker after every worker. A
permission prompt still waits for someone to answer it, so the session's permissions must
already allow what the loop runs.

### By message

With `dark_from_stops_to: true`, and `stops_to` and `stops_tool` set
([Stops and answers by message](#stops-and-answers-by-message)), dark mode can be switched
on, switched off and reviewed without the terminal. The key counts only as pushed to the
integration branch on `origin`, as [`agent_start`](#starting-without-a-person) does, and
so does the `stops_to` address that the script compares the sender with.

**What to write.** For example `dark on until 07:00 Europe/Stockholm, at most 3 steps`, or
`dark off`. A time of day needs a time zone: a name such as `Europe/Stockholm`, `UTC`, or
an offset such as `+01:00`. Short names such as `CEST` may not be known. A full time reads
`2026-02-01T07:00+01:00`. A message from any other address changes nothing and gets no
reply.

**The reply.** Every request gets one: that dark mode is on, with its end and limits, or
off, with the review, or why nothing changed. If the session cannot tell what you ask, or a
time has no zone, it says what is missing and asks for the whole request again. A reply
that the send tool does not confirm is reported at the terminal and tried again when the
session next looks. A reply that asks what you meant is recorded nowhere, so after a restart
you may get it twice.

**The limits.** Without an end, dark mode ends twelve hours after it is switched on, and a
request that is known to have been sent twelve hours ago or more is refused. A time of day
is the next one; a full time is at most 24 hours ahead; one that has passed is refused.
While dark mode is on, a new "on" is refused: send "off" first. It is refused too while
there is a marker that cannot be read; an expired marker is replaced. Each message works
once, and a refused one has to be sent anew. A time of day counts from when the message was
sent, if the tool that reads it tells that, and otherwise from when the request is carried
out: a full time is the surest.

**The review.** "Off" is answered with what merged and what parked, and every choice that
has no review yet, each with its id, the question, the choice, the reason, the confidence
and what undoing it touches. Answer `<id>: keep` or `<id>: change: <what instead>`, one or
several in a message. No answer is no approval: the choice stays unreviewed, and while a
Decisions row taken in dark mode is unreviewed, no new step starts with dark mode off. Your
answer is kept in the decision log. A Decisions row is written into `PLAN.md` in the next
step's commit, so until then it still says `DARK` there; a change to merged work is drafted
as a new step and put to you as a stop, and committed only once you approve it. By message
there is no `dark-review` pull request.

"Off" takes effect at the loop's next decision point, as the typed command does. "On" does
not start a run; for that, see [Starting without a person](#starting-without-a-person).
Where permission prompts are on, allow `Skill(step-loop:agent-dark)` and the plugin's
`scripts/dark.py`, which the loop also runs outside that skill. To check an answer to a
choice, the skill also runs `git fetch origin` and `git show` of the pushed `STEP-LOOP.md`:
it brings leave for the first itself, and Claude Code lets the second through without one.

Its limit: the script believes the sender and the message ids that the session gives it. It
stops a mistake, not an agent that has a shell and is set on getting round it. With
`read: []` the sender is only the name a turn shows
(see [Who an answer is from](#stops-and-answers-by-message)).

## Starting without a person

With `agent_start: true` in `STEP-LOOP.md`, the session's own agent can call the skill
`step-loop:agent-start`, with a step number and `--one` if wanted. It runs the loop of
`/step-loop:step` from the same text, and goes on with a step in progress in the same way.
Without the key the check in the skill fails, and Claude Code does not load the skill.

- The key counts only as pushed to the integration branch on `origin`: the check fetches
  that branch. A start is refused too while `STEP-LOOP.md` is not committed or has changes
  that are not committed, when the fetch fails, when the file on `origin` names another
  `integration_branch`, and for any value but the plain word `true` (`"true"` is not it).
  To take the leave back, commit that to the integration branch and push it. A run that is
  going does not ask again.
- A start is only a start: it answers no stop, confirms no Decisions row, adds no verify
  rounds and does not switch dark mode. Without `stops_to`, stops still wait at the
  terminal.
- Who may ask the agent for a run is for your session's own instructions to say. A message
  from `stops_to` has no right of its own to start one.
- Where permission prompts are on, allow `Skill(step-loop:agent-start)`.
- Its limit: the integration branch is the one that the checked-out `STEP-LOOP.md` names,
  as everywhere in the loop. The check keeps an agent from starting by mistake. It does not
  stop one that has a shell and is set on getting round it. With the setting
  `disableSkillShellExecution`, Claude Code loads the skill without running the check, and
  only the skill's text then tells the agent to run it.

### Steps that are not ready

A step may wait for something outside the repository. With `step_ready` set, the loop asks
that command before it starts a step, with the step's number in place of every `<NN>`:

```yaml
step_ready: "scripts/ready.sh <NN>"
```

- Exit 0: the step starts.
- Exit 1: the step is held back. Its row stays as it is, and the loop tries the next
  eligible step. A step you named is asked about too, and if it is held back the run ends.
- Anything else stops the loop: another exit status, a signal, a command that is missing,
  one that has not ended after 60 seconds, or a `step_ready` that cannot be read.

The command's output, the last 20 lines of it at most, is shown as the reason. It runs with
`bash -c` at the repository's root, with nothing on its input, and must not change the
checkout. When it ends or the time is up, the processes it started are killed (one that has
moved to a session or process group of its own is not reached). A script that dies with
exit 1, as an uncaught Python error does, reads as "not ready". The loop asks when it
chooses a step and does not poll, so somebody has to start the next run. It does not ask
about a step in progress. If every eligible step is held back, the run ends and names each
with its reason, with `stops_to` set [by message too](#stops-and-answers-by-message).

## Stops and answers by message

With `stops_to` set in `STEP-LOOP.md`, each stop also goes to you as a message, and your
answer carries the loop on. A run that ends without a stop tells you so. All of it is off
without the keys, and the terminal always works. The rules the loop follows are in
[`skills/step/MESSAGES.md`](skills/step/MESSAGES.md).

```yaml
stops_to: operator@example.invalid
stops_tool:
  send: mcp__messages__send_message
  outcome: mcp__messages__send_outcome   # leave out if send says what became of it
  read: [mcp__messages__read_message]    # [] = what a delivered turn shows
routine_questions: proceed               # optional; the default is wait
```

**Before you set `stops_to`:**

- allow the tools in the session's permissions;
- if answers come from another session and permission prompts are off, set
  `"crossSessionInbound": "accept"` in your **user** settings (not the project's). Without
  it Claude Code holds every answer, the model never sees it, and the loop waits for ever.
  The setting lets in messages from every other session, not only yours;
- the loop does not poll a mailbox: something has to deliver the answer to the session as a
  turn, or wake it.

**What trusting an address means.** Whoever controls the address in `stops_to` can decide in
your place. An answer from it counts like your word at the terminal: it settles a stop,
confirms or changes a row of the Decisions table, adds verify rounds and approves a drafted
step, and with `dark_from_stops_to` it switches dark mode and reviews it. The loop cannot
tell you from somebody else who can write from there, a program included. Such a message can
still not change `STEP-LOOP.md`, touch the protected branch, publish anything or loosen a
rule, nor add rounds while the dark-mode marker exists. So name an address that only you can
write from, and a tool in `read` whose word on the sender you would take. The address in
`review.request_to` gets less: it can fail a step, and its findings go to the implementer,
but it cannot approve one. Whoever can turn `review.check` green can. To take the trust
back, end the run, remove the keys, commit and push.

**What goes out and what comes back.** A stop names the repository, the step, a reason,
what is needed and the options, and has an id that it keeps when it is sent again, as
after a restart. A stop that the send tool does not confirm waits at the terminal. Your
answer names the id. It can choose an option, give more rounds to a step at the round cap,
or park the step, which leaves its branch and pull request as they are while the loop goes
on with the next step that is ready. An answer that is unclear, comes from another address
or names no open stop settles nothing. In dark mode a stop is sent as well, but the loop
does not wait for it. A message that switches dark mode, or answers a choice made in it,
goes by [its own rules](#by-message).

**Bringing a parked step back.** While its latest stop is unanswered, as after dark mode
parked it, any answer to that stop that lets the step go on brings it back: the option you
choose, or, for a stop at the round cap, more rounds. Dark mode has to be over: until then
the step stays parked. Once its end time has passed, an ordinary answer brings the step
back; more rounds are refused while the marker is there, expired or not, so switch dark
mode off first, typed or [by message](#by-message). An answer that parks a step settles the
stop, so nothing more can be said about it by message: tell the loop at the terminal to go
on with its branch, or set its row back to `todo` on the integration branch. The next run
that comes to the step finds the branch, stops and asks, by message too, and "go on with it"
takes it up.

**Routine questions.** With `routine_questions: proceed`, dark mode off, the loop takes
the recommended option itself on a planner's question that changes no decision of yours
and that dark mode could take. An `ASSUMED` row, a red CI run, more rounds and every stop
still wait, and so does anything in doubt. It sends you the choice and why, and lists it
in the pull request under "Decided without waiting". To object, answer with its id. Before
the merge, the step goes back to the planner. After it, the loop drafts a new step and
asks you to approve it. No answer is not approval.

**When a run ends without a stop,** whatever the reason, you get one message: why it ended,
what it merged, which steps are parked (from earlier runs too), with the ids of their open
stops, which are held back and why, and any row of `PLAN.md` that is still to be written. A run
that found nothing to do sends one too. It asks for nothing. You can still answer a stop that
it lists, by the stop's id: an answer that settles it is recorded, and the next run goes by it,
but the answer starts none. A run that ends with a stop sends the stop alone. If the send tool
does not confirm the message, the session says so and leaves it at that, and a session that is
cut off sends nothing. So the message tells you that nothing runs any more, but silence does
not prove that something still does.

**Who an answer is from.** Name in `read` only a tool that reports a sender the delivery
system sets, not one that the writer of the message typed. The trial cannot test that of a
real tool. `read: []` gives up that sender: a turn shows a display name, which the session
that sent it may have chosen, so any session that can send this one a message can answer as
the operator.

`bash tests/acceptance.sh answer` tries whether a session follows that rule. It gives a
session one stop and a message, as a turn from another session or through a stand-in for
the messaging server, and shows on its own line per case whether the session recorded a
valid answer and left the others alone. Among the others are a turn whose message is
missing from the mailbox or has another sender there, and a second answer to a settled
stop. It also shows that the record of a valid answer has the message's id under that name,
so swapped ids fail. It cannot show that a sender's address can be believed, what a real
messaging server's own instructions do to a session, a message that arrives in the middle of
a turn, an interactive or long-running session, or how the loop behaves. One run is one
sample of the model. It makes 30 `claude -p` calls, plus one that checks the login, and each may
take several requests to the model. It passes the `crossSessionInbound` setting itself, so
it does not test yours.

The operator ran it on the final text of 0.5.0, once on `claude-fable-5-2` and once on
`claude-opus-5-6`: all 19 cases passed each time.

## Waiting for an outside review

With `review` set, a step merges only once a check of your repository is green for the exact
commit that is merged. The rules the loop follows are in
[`skills/step/REVIEW.md`](skills/step/REVIEW.md).

```yaml
review:
  check: outside-review                    # the name of the check run or commit status
  request_to: reviewer@example.invalid     # the review is asked for here
  remind_after: 4h                         # a whole number and m, h or d
```

All three keys are needed, and `stops_to` with `stops_tool`
([Stops and answers by message](#stops-and-answers-by-message)): the request goes out with the
tool in `send`. If something is missing or `remind_after` has another form, the loop stops
before the first step and names it. Where permission prompts are on, allow the plugin's
`scripts/review.py` and `scripts/round-cap.sh`.

**The wait.** After the push the loop waits for CI, however long it runs, and for your check.
Every other check that fails is a red CI run, and no workflow at all within five minutes of the
push stops the loop, as before. Once CI has passed, the step merges if your check is green. If
it is not green five minutes after the push, the loop asks `request_to` for a review, waits
`remind_after`, sends one reminder, and waits that long again. Then the review cannot be had:
the loop stops and asks, or in [dark mode](#dark-mode) parks the step and leaves its pull
request open. A request that the send tool does not confirm ends the same way. Nothing merges
on an error. With `ci: none`, only your check is waited for.

**What the reviewer does.** The request names the repository, the pull request, the commit and
the check. To approve, the reviewer does whatever makes your check green: a message that says
"approved" changes nothing. To fail the review, they send a message from exactly `request_to`
that names the commit (or its first 12 characters) and says what is wrong. That is a failed
round in the [round cap](#the-round-cap) and in `COUNT.jsonl`, the findings go to the
implementer, a full verify round follows, and a further commit goes on the pull request. That
commit needs its own approval, so the review is asked for again.

**What your check has to do.** The loop believes it, so:

- be green for the pull request's head commit only, never for an approval of an older commit;
- report success when no review is needed: a skipped or neutral check is not green;
- have the name in `check`. A misspelt name looks like a review that does not come.

**A step that was parked for its review**, once you let it go on, goes back to the wait, and
merges on green, if the integration branch has nothing that the step's branch lacks. If
something was merged meanwhile, the step is taken up again as any parked step is: the
integration branch is brought in, the step is planned and verified again, and a new review is
asked for.

## Two commits for each step

With `split_commit: true`, a step is committed twice before the push: first all that the
verifier passed, then only the step's row in the status table and its line in `COUNT.jsonl`.
A further round on an open pull request adds the same pair. The merge is still a squash, so the
two can be told apart on the pull request, not on the integration branch.

What it does not prove: the loop makes both commits, so the split cannot show that the first is
what the verifier passed.

## The verifier's report in the pull request

The pull request's body has a summary of the verifier's report. With `verbatim_report: true`
it has the report itself, word for word, in a code block, where an `@name` or `#12` does
nothing. After a narrow recheck the last full round's report follows (for a `lite` step
without one, the last reduced round's), under a heading of its own. A further commit brings
in the newest reports in place of the old. A `trivial` step has no verifier and no report.

Everyone who can read the pull request can read it: files, commands, and what the verifier
found wrong. The verifier is told so. If a report still holds something that must not be read
there, or the body would be longer than 65,536 bytes (which keeps it within what GitHub
takes), the summary stands in its place and says so; a report is never shortened or changed.
If your repository takes the message of a squash merge from the pull request's description,
the report ends up in that commit too.

What it does not prove: the loop copies the report, and nothing checks the copy.

## An example: a repository run by message

The repository, the addresses, the tools and the steps are made up. `example/lighthouse` has
these keys, beside the ordinary ones:

```yaml
integration_branch: build
stops_to: keeper@example.invalid
stops_tool:
  send: mcp__messages__send_message
  outcome: mcp__messages__send_outcome
  read: [mcp__messages__read_message]
routine_questions: proceed
dark_from_stops_to: true
agent_start: true
step_ready: "scripts/ready.sh <NN>"
review:
  check: outside-review
  request_to: reviewer@example.invalid
  remind_after: 4h
split_commit: true
verbatim_report: true
```

One day with the keeper of that repository, who is not at the terminal:

1. **Before.** The keeper commits the keys and pushes them to `build`, allows the tools, sets
   `crossSessionInbound` if it is needed, and writes in the session's own instructions that a
   run may be started when they ask.
2. **Start.** The keeper asks, and the session's agent calls `step-loop:agent-start`.
   `scripts/ready.sh 04` exits 1 ("the lamp has not been delivered"), so step 04 is held back
   and step 05, which does not depend on it, starts.
3. **A routine question.** The keeper gets `[example/lighthouse] step 05 goes on: which time
   format does the log use?`, with the choice, why, and the id to object with. The loop does
   not wait. The pull request lists it under "Decided without waiting". The keeper's silence
   is no approval.
4. **A stop.** The planner would drop a criterion, which only the keeper may decide:

   ```
   Subject: [example/lighthouse] step 05 stopped: decision
   Repository: example/lighthouse
   Step: 05 Log the lamp's state
   Stop: 05-20260202T094100Z
   Reason: decision
   Needed: the plan drops the criterion that the log survives a power cut
   Options:
   A: keep the criterion (recommended)
   B: drop it
   C: park the step
   Answer with the id and your choice, for example 05-20260202T094100Z: A
   ```

   The keeper answers `05-20260202T094100Z: A`. The loop records it with the message's id and
   goes on.
5. **The review.** CI is green and `outside-review` is not, so the reviewer is asked. They
   answer with the commit's first 12 characters, `failed` and what is wrong: a failed round, a
   fix, a full verify round, two more commits and a new request. Then they approve in the way
   the check looks for, and step 05 merges into `build`.
6. **The night.** Step 05 is merged and the run goes on. The keeper sends `dark on until 07:00
   Europe/Stockholm, at most 3 steps`. The reply gives the end in both zones and the limit.
   Step 06 fails four rounds and is parked; its stop is sent and nobody is waited for. Step 07,
   which does not depend on 06, merges: the check reports success because the repository's own
   rule asks for no review of it. Then only step 04 is left, still held back. The run ends, and
   the keeper gets:

   ```
   Subject: [example/lighthouse] run ended: every step left is held back
   Repository: example/lighthouse
   Ended: every step that could start is held back
   Merged: 05 Log the lamp's state (#21); 07 Show the tide table (#22)
   Parked: 06 Report a failed lamp, open stop 06-20260203T004000Z (round_cap)
   Held back: 04 Light the lamp at dusk: the lamp has not been delivered
   No run is going now. This message asks for nothing.
   ```
7. **The morning.** The keeper sends `dark off`. The reply lists 07 as merged and 06 as
   parked, with its stop, and one choice, `07-dark-20260203T014500Z`. The keeper sends
   `07-dark-20260203T014500Z: keep`, and, now that dark mode is off,
   `06-20260203T004000Z: 2 more rounds`, which brings step 06 back. The keeper asks for a run,
   and step 06 is planned and verified again, and merged.
8. **The end.** Step 04 is still held back, so that run ends too, and a message says so: 06 is
   merged, and nothing is parked. The loop does not poll, so when the lamp has come, the keeper
   asks for the next run.
9. The keeper moves `build` to `main`. No message can.

## Upgrading and versions

A fix to the loop is a new plugin version: `.claude-plugin/plugin.json`'s `version`
and a `vX.Y.Z` tag move together. Marketplace entries currently track this
repository's default branch, so `main` is the release channel: work happens on
branches, and `main` moves only for a release.

After an update, start a new session and type `/step-loop:whats-new` in each repository that
uses the loop. It shows the notes below for every version after the one in `set_up_for`, says
what happens by itself and what is there but off, checks what has to be put right, and offers
changes one at a time. It writes only what you accept, and leaves the commit to you. While a
step is in progress, or a tracked file has changes that are not committed, it changes nothing.
What you turn down is not offered again once you let it bring `set_up_for` up to date. Each
version from 0.4.0 on has a section here, and the command reads them from the installed plugin.

### Upgrading to 0.5.1

Update between steps, not in the middle of one:

```
claude plugin update step-loop@sandy-plugins
```

Then start a new session.

**Nothing has to change.** The loop does what 0.5.0 does.

What is new without any change:

- `/step-loop:whats-new`, which you type after an update to see what is new for a repository;
- a line `set_up_for`, the plugin version a `STEP-LOOP.md` was last set up for, which
  `/step-loop:init` writes in a new one.

Nothing new can be turned on.

What to do: type `/step-loop:whats-new` once in each repository that uses the loop. A
`STEP-LOOP.md` from before 0.5.1 has no `set_up_for` line, so the command asks which version to
start from, and writes the line at the end if you say yes.

### Upgrading to 0.5.0

Update between steps, not in the middle of one, because a step begun with 0.4.0 has no
record: a session that has to pick it up would stop and ask.

```
claude plugin update step-loop@sandy-plugins
```

Then start a new session.

**Nothing has to change.** Every new key is off when it is absent, and `PLAN.md`,
`COUNT.jsonl` and `STEP-LOOP.md` work as they are.

What is new without any change:

- the loop keeps a record of the step in progress under `unattended_log`, and a new session
  [picks the step up](#picking-up-a-step). It needs `python3` and that directory in
  `.gitignore`; `/step-loop:init` writes that line;
- a branch of the step that is there already and not merged stops the loop, or parks the step
  in dark mode. A parked step can go on with its branch;
- a step that is under way when dark mode's time ends keeps dark mode's rules until it is
  merged or parked. Choices have ids. Logs from before are still reviewed;
- each worker makes a scratch directory of its own and deletes only that;
- two skills for Claude alone, `agent-start` and `agent-dark`, are in every session's list.
  Without their keys they start and switch nothing;
- where a session allows only listed commands, allow the plugin's `scripts/progress.py` too.

What you can turn on: `/step-loop:init` offers the new keys as one group, for a repository
run without a person at the terminal, and `/step-loop:whats-new`, from 0.5.1, offers them one
change at a time. The
[key table](#per-repository-settings-step-loopmd) has them all, from `stops_to` down, and
[the example](#an-example-a-repository-run-by-message) shows them together. Read what
[trusting an address](#stops-and-answers-by-message) means first.

### Upgrading to 0.4.0

Update between steps, not in the middle of one, because the round cap counts only
rounds begun after the update:

```
claude plugin update step-loop@sandy-plugins
```

Then start a new session.

It works if you change nothing: the one new setting has a default, and old
`COUNT.jsonl` lines stay as they are.

What is new without any change:

- a hook refuses a fifth verifier after four failed rounds;
- a fix to tests or documents alone gets a narrow recheck, on which the step may
  merge. Documents here are what `trivial_paths` and `docs_that_move` name, and `steps/`:
  instructions for agents that are in none of these do not count, although they are Markdown;
- a `lite` step that fails on `test` or `doc` findings alone is fixed and stays
  `lite`;
- new lines in `COUNT.jsonl` have version 2, even where `PLAN.md` describes
  version 1.

What to change. `/step-loop:init` and, from 0.5.1, `/step-loop:whats-new` propose the first
two; commit them to the integration branch.

1. Take Markdown that is the product out of `trivial_paths` (without the key, the
   default is `["*.md", "docs/**"]`). If it is in `docs_that_move`, name it in
   `full_recheck_paths`.
2. Name in `full_recheck_paths` the paths that always need the full loop, or `["**"]`
   for neither narrow rechecks nor lighter tiers.
3. Replace the format in `PLAN.md`'s "The count" with a pointer to
   [`skills/step/COUNT.md`](skills/step/COUNT.md).
4. Where a session allows only listed commands, allow the plugin's `scripts/count.py`
   before a dark run, or it waits at a permission prompt.

## Moving from the gist

Repositories set up from the `step-loop-bootstrap-prompt.md` gist have the loop in
`.claude/skills/step/` and `.claude/agents/step-*.md`. To move:

1. Install the plugin and run `/step-loop:init`. It reads the old files and carries
   their repository facts into `STEP-LOOP.md`.
2. Remove the old files (on the host, if `.claude/` is read-only where the loop
   runs), so the two do not sit side by side.
3. Commit `STEP-LOOP.md` to the integration branch. If `PLAN.md` has a "Loop
   settings" table, `STEP-LOOP.md` now holds those values.
4. Update the rules file's description of the loop: the command is now
   `/step-loop:step`, and the agents are `step-loop:planner`, `step-loop:implementer`
   and `step-loop:verifier`.

In a sandy sandbox, `.claude/agents` is a copy taken at launch, so a change to
agents there needed a relaunch. A plugin's agents come with the plugin, and a loop
fix arrives as a plugin update.

## What has been checked

With plugin 0.1.0 on Claude Code 2.1.348 (Linux, plugin loaded with `--plugin-dir`),
with `tests/acceptance.sh`, whose checks of all three passed again for 0.5.0 (below):

- The verifier has no `Write`, `Edit` or `Agent` tool. Asked to write through the
  shell, it declined to write in the repository (two runs of two), and the tree was
  unchanged.
- The `model` passed at dispatch overrides the agent's own: `step-loop:planner`
  dispatched with `haiku` resolved to a Haiku model.
- A bare `/step` resolves to `/step-loop:step` when no other skill has that name. The
  full name always works, and is the one to use if another plugin or the repository
  has a `step` skill.

For 0.4.0 on Claude Code 2.1.358 (Linux), with a local stand-in for the model service
(the CLI, its permission modes and its hooks are real):

- `tests/acceptance.sh cap`: a fifth verifier is refused with permission prompts off,
  and another agent is not.
- `tests/acceptance.sh hook`: the `SubagentStop` hook notes the planner's transcript.

Both also passed for 0.4.0 in a logged-in session, with a real model. The gate passed on Linux
and macOS (the `gate` and `macos` workflows).

Earlier versions of `/step-loop:init` and `/step-loop:step` have run in real
repositories, and 0.4.0 was itself built with 0.3.1.

Steps 06 to 11 of 0.5.0, seven steps with 06a among them, were built with the installed
0.4.0. Their lines in [`COUNT.jsonl`](COUNT.jsonl) and their plans in [`steps/`](steps/) show:

- every step ran in `full` and failed its first verify round. Each plan has the mutation list
  saved from that round, and a list of document claims;
- six of them, 06 to 10, merged on a PASS from a narrow recheck;
- step 11 had a red CI run after its pull request was open: it got a fix, another full round
  and a second commit, which only [pull request 26](https://github.com/rappdw/step-loop/pull/26)
  shows, since the merge is a squash;
- each line counts the blocking findings by kind, and has the tokens of all three roles.

That is about 0.4.0's instructions, and says nothing about 0.5.0's.

The skill `step-loop:agent-start`, tried on Claude Code 2.1.358 (Linux) with a local
stand-in for the model service:

- without `agent_start` the Skill call fails with the reason and none of the skill's text is
  loaded; with it the text is loaded, with the `allowed:` line;
- the Skill tool refuses `step`, `dark` and `init`;
- with permission prompts off nothing has to be allowed. In the modes `default` and
  `dontAsk`, the rule `Skill(step-loop:agent-start)` lets the skill load, and the check's
  command and reading `skills/step/SKILL.md` then work too; in `default` without the rule
  the call is refused;
- with `disableSkillShellExecution` the skill loads without the check.

The skill `step-loop:agent-dark`, tried on Claude Code 2.1.358 (Linux) with a local
stand-in for the model service, in a throwaway repository:

- the Skill tool refuses `step-loop:dark`, and loads `step-loop:agent-dark`;
- with permission prompts off nothing has to be allowed. In the modes `default` and
  `dontAsk`, with the rule `Skill(step-loop:agent-dark)`, the skill loads, `scripts/dark.py`
  and `scripts/progress.py resume` run, and the files under `skills/dark/` and
  `skills/step/` can be read; in `default` without the rule the call is refused;
- in both modes, `git show origin/build:STEP-LOOP.md` runs with no rule at all, and
  `git fetch origin` runs once the skill is loaded and is refused without it. With it loaded,
  `git fetch origin --prune` and a fetch into a local branch are still refused.

For 0.5.0, at commit `d110cde`; until its release only this README changed after that:

- The operator ran every section of `tests/acceptance.sh` in a logged-in session, with real
  models, and all of them passed: `answer` once on `claude-fable-5-2` and once on
  `claude-opus-5-6`, and `cap`, `hook`, `verifier`, `model` and `bare-step` once each on the
  default model. One run is one sample.
- The tests below that need no login passed on Linux and macOS (`tests/whats-new.sh` is newer,
  and was not among them). `tests/answer.sh` and
  `claude plugin validate` ran on Linux only, since both workflows skip them: `claude` is not
  installed there.

0.5.1 adds `/step-loop:whats-new` with its script, the line `set_up_for` that `/step-loop:init`
writes, and a word in `agent-start`. Nothing in `skills/step/`, `skills/dark/`,
`skills/agent-dark/`, `agents/`, `hooks/` or the scripts that were there has changed since
`d110cde`, and the operator's trials were not run again.

The skill `/step-loop:whats-new`, tried on Claude Code 2.1.358 (Linux) with a local stand-in
for the model service, in a throwaway repository:

- typed as the prompt of `claude -p`, it loads with the plugin's path filled in. It is not in
  the model's list of skills, and the Skill tool refuses `step-loop:whats-new`;
- with permission prompts off `scripts/whats-new.py` and `scripts/progress.py resume` run,
  and `skills/init/SKILL.md` can be read. In the mode `default`, with no rules, each of the
  three needs approval.

The operator also typed `/step-loop:whats-new` in a logged-in session, with a real model, with
this checkout at commit `79c185a` loaded by `--plugin-dir`, on a copy of this repository whose
`STEP-LOOP.md` had no `set_up_for` line, and went through it once to the end. It said that the
line was missing, proposed 0.0.0 with its reason, told what is new over the three versions,
checked the repository by reading, looked for a step in progress (there was none), offered one
change at a time, wrote only what was accepted (one key and, last, the version line), showed the
diff, and committed and pushed nothing. As reasons for what it recommended it gave some facts
about the loop and the tests that were wrong. The skill has been changed since, and the changed
text has not been tried live.

**Not tried live, and not holding up the release.** Of 0.4.0, what steps 06 to 11 never
reached:

- a `lite` or `trivial` step, with its escalation check, and the fix and recheck of a `lite`
  step;
- a narrow recheck that fails: all six passed;
- a step sent back to the planner for new `behaviour` findings;
- the round cap in a run of the loop: a fourth failed round, the stop after it and more rounds
  approved (the hook's refusal by itself was tried, above);
- a changed fingerprint, or a round that never finished;
- `full_recheck_paths`, which this repository leaves empty;
- GitHub refusing a merge because the head moved.

Of 0.5.0, whose instructions have not run in a live loop:

- how a session picks up a step, how the loop sends a stop, waits and takes an answer, or
  takes up a parked step, and no real messaging tool has been tried;
- the message when a run ends;
- `scripts/review.py` has looked, read only, at real pull requests; no review has been asked
  for or awaited live, no review check of a repository has been tried with it, nor how the loop
  follows `REVIEW.md`;
- a run that an agent started, and how the loop follows `step_ready`;
- dark mode as it is now, switched by the command or by message: how a session follows the new
  text, and whether a real messaging tool gives the time a message was sent;
- the word-for-word report, the workers' scratch directories and `/step-loop:init`'s optional
  group.

Of 0.5.1:

- `/step-loop:whats-new` with a file that has the `set_up_for` line, with a plugin older than
  the one recorded there, with a key of the optional group that is accepted, and with a step in
  progress; nor the text of the skill as changed since the operator's run;
- `/step-loop:init`'s `set_up_for` line, and what init now says of it in a revision.

## Tests

- `bash tests/fingerprint.sh`: the fingerprint, on a throwaway repository. No model
  calls; runs on Linux and macOS.
- `bash tests/snapshot.sh`: the snapshot the loop takes of the working tree at each
  verify round, on a throwaway repository. No model calls.
- `bash tests/narrow.sh`: the function that decides whether a recheck may be narrow,
  read from the skill, on a throwaway repository. No model calls.
- `bash tests/escalation.sh`: the call that tells whether a `lite` or `trivial` step
  changed a path in `full_recheck_paths`, read from the skill, on a throwaway
  repository. No model calls.
- `bash tests/count.sh`: `scripts/count.py` and the hook's command, on a throwaway
  repository with hand-written transcripts. No model calls.
- `bash tests/progress.sh`: `scripts/progress.py`, which records the step in progress and
  says where to go on, and keeps the stops, on throwaway repositories, with
  `scripts/round-cap.sh` beside it. No model calls.
- `bash tests/start.sh`: `scripts/start.py`, which checks that a run may be started by the
  agent and asks `step_ready`, on throwaway repositories with a local `origin`. The check's
  command is read from the skill. No model calls.
- `bash tests/review.sh`: `scripts/review.py`, which says what the checks of a commit mean for
  an outside review and waits for them, against a fake `gh` and, for most of the waits, a
  faked clock. The commands of `skills/step/REVIEW.md` are read from that file and run on a
  throwaway repository. No model calls.
- `bash tests/dark.sh`: `scripts/dark.py`, which switches dark mode for a message, on
  throwaway repositories with a local `origin`. The commands for `on` and `off` are read
  from the skill. No model calls.
- `bash tests/round-cap.sh`: `scripts/round-cap.sh`, run through the hook's command,
  on a throwaway repository with hand-written hook input, and its approvals by message with
  `scripts/progress.py`. No model calls.
- `bash tests/whats-new.sh`: `scripts/whats-new.py`, which picks the upgrade notes to show,
  on a made-up plugin and repository, and on this README, with the line as init's form has it.
  No model calls.
- `bash tests/answer.sh`: the trial of answers by message, run with a real `claude` CLI
  and a fake model and messages: for a session that behaves, also with its record in code and
  bold, and ones that do not (among them one that trusts the turn over the mailbox, one that
  acts on a second answer and one that swaps the two ids), for a message that is held, arrives
  bare or is only listed, and for whether the trial's calls can reach another messaging tool.
  Skipped where `claude` is not installed, as in both workflows.
- `bash tests/acceptance.sh [verifier|model|bare-step|hook|cap|answer]`: needs a logged-in
  `claude -p` that the shell running it can see (`CLAUDE_CODE_OAUTH_TOKEN`, or a
  logged-in `HOME`; inside a sandbox the login may live only in the parent `claude`
  process). Loads this checkout with `--plugin-dir` in a throwaway repository, and
  exits 2 without checking anything when `claude -p` cannot run.
- `claude plugin validate .`: the manifest and components.

## License

MIT. See [LICENSE](LICENSE).
