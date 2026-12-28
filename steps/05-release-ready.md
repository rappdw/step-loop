# Step 05: Init, upgrade notes and version 0.4.0

No question for the operator, no change to a Decisions row, no patch file. Four choices
to know about are in section 8. The main one is what happens when a `lite` step fails its
verify round after red CI: it escalates, as D7 says.

## 1. Outcome

`plugin.json` says `0.4.0`. A `lite` or `trivial` step that changes a path in
`full_recheck_paths` moves up to `full` (D12), decided by the function `narrow` and not by
eye. Init proposes `trivial_paths` without Markdown that is the product, and
`full_recheck_paths` from what it found. The README has upgrade notes and a true account of
what was checked and what has to be checked before release. The README, the skills, the
agents and the example agree with each other and with D1 to D9, D11 and D12.

## 2. Findings

Checked on Linux, 2026-12-28, with Claude Code 2.1.358, bash 5.2, in scratch copies since
deleted.

**`narrow` already answers D12's question.** Called with an empty second list and this
tree's snapshot twice, it compares only the base with the tree, and only on
`full_recheck_paths`:

    narrow <full_recheck_paths> -- -- "$(git merge-base HEAD <integration_branch>)" "$s" "$s"

Tried with the real `snap` and `narrow`: `full` for a listed path that was edited, added
untracked, moved away or committed; `narrow` if only other paths changed; `full` for `**`,
for an entry it cannot read (`[x]`, `./src`) and for an `unknown` snapshot. So no new
function is needed, and `narrow` does not change. Two things follow from how it reads
patterns:
- The step's own plan in `steps/` counts. `*.md` matches it (in this list `*` also crosses
  `/`), so `*.md` sends every step to `full`, like `**`.
- A misspelt entry matches nothing and is not reported. `git ls-files -- ':(top)<p>'
  ':(top,glob)<p>' ':(top,glob)<p without a trailing slash>/**'` prints the files an entry
  matches, and nothing for a misspelt one: init can check its proposal with that.

**The orchestrator's list, checked:**
- Confirmed by running `scripts/round-cap.sh`: started in a repository nested in the
  project and on `main`, with `CLAUDE_PROJECT_DIR` on a step branch, six verifiers in a row
  passed uncounted. Started outside any repository, it uses `CLAUDE_PROJECT_DIR` and
  refuses the fifth.
- Confirmed: README "It stops and asks on", README "Dark mode" and init Part 4 lack the
  refused verifier and the refused merge. The skill's own "When to stop" and "What parks a
  step" have both.
- Confirmed: the skill's item 5 contradicts the escalation list and the `lite` paragraph.
  Also, "To escalate" assumes that nothing is committed yet, which is false after red CI.
- Confirmed: README "Narrow rechecks" is silent about an entry that matches nothing.
- Confirmed: README prose was at most 85 columns wide before step 01. Lines of 86 to 92 are
  in "What blocks a step", "Narrow rechecks", "The round cap" and "Step tiers".

**Found besides:**
- README "Not yet checked: `/step-loop:init` and a full `/step-loop:step` run" is out of
  date. Earlier versions of both have run in real repositories (commits `b589433`,
  `26736c5`, and this repository's `COUNT.jsonl`). What has not run is 0.4.0's text.
- The three results listed under "What has been checked" come from version 0.1.0 (commit
  `d540890`) and were not repeated since. The agents' `model` and `disallowedTools` lines
  are the same today.
- A `trivial` step's own plan in `steps/` does not match a narrow `trivial_paths`, so read
  literally every `trivial` step escalates. Init's better proposal makes this matter.
- `agents/implementer.md` tells a `lite` or `trivial` implementer when to stop because of
  the tier, and does not name D12's paths.
- README "Dark mode" also lacks, among what parks a step, CI that never starts and a step
  this machine cannot verify; among what ends the run, a pull that is not a fast-forward
  and scratch space that cannot be freed.
- The README's list of what escalates lacks a generated file, the implementer's own report,
  and a change in a `trivial` step that is not documentation.
- `COUNT.md`, `agents/planner.md`, `agents/verifier.md`, `skills/dark/SKILL.md`,
  `hooks/hooks.json` and the scripts agree with the decisions. None needs a change.

**The upgrade changes nothing by force.** Compared with 0.3.1 (commit `2542157`), the
settings template gained one key, `full_recheck_paths`, which is optional, and the four
required keys are the same. `count.py check` accepts version 1 lines. Claude Code's
documentation and `claude plugin update --help`: `claude plugin update
<plugin>@<marketplace>` updates one plugin, and a running session keeps the old version
until it restarts or runs `/reload-plugins`.

**The hooks work in the real CLI with a stand-in for the model.** `tests/acceptance.sh cap`
and `hook` both pass on today's tree against a local stub of the model service, the first
with permission prompts off. The stub is in `stub/` in this session's scratchpad directory
(`steps/02-round-cap-hook.md`, section 2, says how to rebuild it); copy it, and run
`bash stub/run.sh stub/cap.json <port> bash tests/acceptance.sh cap`, and the same with
`hook`. This does not replace the check in a logged-in session.

**macOS.** Only one `macos` run on `build` got a runner: step 01a's, which passed. It ran
the tests for the fingerprint, the count and the round cap. The run for step 04 is queued.
Look again with `gh run list -R rappdw/step-loop --workflow macos` before you write.

`claude plugin validate` passes on a copy with version `0.4.0`. Its warning about a missing
icon is old and does not matter.

## 3. Files

| File | Change |
|---|---|
| `.claude-plugin/plugin.json` | `version`: `0.4.0`, nothing else |
| `skills/step/SKILL.md` | D12; escalation after red CI; small corrections (section 4) |
| `skills/init/SKILL.md` | what it looks for and proposes; the template's comments; the list of stops |
| `agents/implementer.md` | one clause in the `lite` or `trivial` paragraph |
| `examples/sandy.STEP-LOOP.md` | the comment beside `full_recheck_paths` |
| `README.md` | see section 4 |
| `tests/escalation.sh` | new: runs the call from the escalation check, cut out of the skill |

`PLAN.md`'s uncommitted change is the operator's and goes in with the step; do not edit it.
Nothing to regenerate. Do not touch `fp`, `snap`, `narrow`, an existing test, `STEP-LOOP.md`,
`.github/`, `scripts/`, `hooks/` or `COUNT.jsonl`.

## 4. Interfaces

The quoted texts are drafts. Tighten them if you can, but keep every rule, and replace the
old text rather than add beside it.

### `skills/step/SKILL.md`

**Item 5, "If any run fails".** The middle becomes: "the implementer makes the fix, a fresh
`full` verifier round (item 3, with the fingerprint) must PASS before you commit it, and the
commit updates ... A FAIL goes through item 4. On a `lite` or `trivial` step, run the
escalation check before that round too, and escalate where "Step tiers" says so."

**Tier table, `trivial`.** "(by default Markdown and `docs/`)" becomes "(by default `*.md`
and `docs/**`)".

**"Where the tier comes from".** Add: "If `<full_recheck_paths>` has the entry `**`, every
step is `full` from the start, whatever the table says: suggest no tier."

**The escalation check.** The list becomes:

> - a `trivial` step changed a file, other than its plan in `steps/`, that does not match
>   `<trivial_paths>`;
> - [the `lite` size, existing test and protected file bullets, as they are]
> - it changed a path in `<full_recheck_paths>`. Do not judge this by eye: unless the list
>   is empty, run this, with `snap` and `narrow` as item 3 defines them and the paths written
>   as it says. `full` means that it did, or that the function cannot tell:
>
>       s=$(snap); narrow <full_recheck_paths> -- -- \
>         "$(git merge-base HEAD <integration_branch>)" "$s" "$s"
>
> - the implementer reported that the step does not fit its tier (it is bigger, or has to
>   change such a path), or that the plan it wrote needed an operator decision;
> - for `lite`, a verify round failed on anything but `test` and `doc` findings, the `full`
>   round after red CI included.

The command stands on two lines, 6 spaces deep (4 more than the bullet's text), beginning
`s=$(snap); narrow ` and ending `"$s" "$s"`: the test cuts it out by that.

**"To escalate".** After the sentence on the stash, add: "If the step's pull request is
already open, its commits stay: stash only what is uncommitted, let the planner plan from
the branch as it is, and add the result to the same pull request as a further commit
(item 5)."

**"When to stop".** "a change to `STEP-LOOP.md` during the run" becomes "a change to
`STEP-LOOP.md` or the dark-mode marker that a worker made, an `unknown` fingerprint before a
verifier". End the list with "or any other stop this skill names".

### `agents/implementer.md`

"If the step turns out bigger than its tier, has to change a path in `full_recheck_paths` in
`STEP-LOOP.md`, or needs a decision that is the operator's, stop and say so ..."

### `skills/init/SKILL.md`

**Opening rule on an existing `STEP-LOOP.md`:** what it shows the operator includes each key
that the form in Part 3 has and the file lacks.

**Part 1, a new bullet** after "Rules and documents":

> - **What is only documentation, and what needs the most care.** Markdown can be the
>   product: instructions for agents (skills, agents, prompts, `CLAUDE.md`), the pages of a
>   documentation site, templates that are shipped. Keep those out of `trivial_paths`,
>   because a `trivial` step has no verifier and a change to these paths alone may be
>   verified by a narrow recheck. If one of them is in `docs_that_move`, propose it for
>   `full_recheck_paths` too. For `full_recheck_paths`, also look for paths where a mistake
>   costs much and the gate may miss it: database migrations, access rules, encryption,
>   payments, deployment and release scripts. Propose only paths that exist, and few: a step
>   that changes one runs the whole loop. If you found none, propose `[]`. An entry that
>   matches nothing is never reported, so check that each prints something:
>   `git ls-files -- ':(top)<entry>' ':(top,glob)<entry>'
>   ':(top,glob)<entry without a trailing slash>/**'`. Do not propose `*.md` there: it
>   matches every step's own plan.

**Part 2, the bullet on step tiers:** the proposals for `trivial_paths` and
`full_recheck_paths`, each with the reason: which Markdown you left out of the first because
it is the product, and what a step that changes a path in the second costs (`full`, and no
narrow recheck).

**Part 3, the template.** Comments only; no default changes:

    trivial_paths: ["*.md", "docs/**"]   # documentation only, never Markdown that is the product; a trivial step (no verifier) may change only these
    full_recheck_paths: []           # a step that changes one of these, whatever its tier, runs the full loop, with no narrow recheck after that

If a comment is too long beside its key, put it on its own line above it.

**Part 3, the PLAN.md template:** "A lighter step that turns out bigger moves to `full` by
itself" becomes "A lighter step that turns out bigger, or changes a path in
`full_recheck_paths`, moves to `full` by itself".

**Part 4, "It stops and asks on":** the same list as in the README, below.

### `examples/sandy.STEP-LOOP.md`

The template's comment, word for word. The value stays `[]`.

### `README.md`

- **Key table.** `full_recheck_paths`: "Paths that need the full loop (default `[]`): a step
  that changes one runs in `full` and gets no [narrow recheck](#narrow-rechecks) after that.
  `["**"]` does this for every step." The tier row: `trivial_paths` never holds Markdown that
  is the product.
- **"What the loop guarantees".** "It stops and asks on: a choice that is the operator's,
  four failed verify rounds, a verifier the round cap's hook refuses, a red or missing CI
  run, a merge refused because the branch's head moved, a host action, a model's refusal, a
  step this machine cannot verify, a change a worker made to `STEP-LOOP.md` or the dark-mode
  marker, and anything else that makes the next step untrustworthy." Outside dark mode an
  `ASSUMED` row stops it too; the bullet before says so.
- **"Narrow rechecks", the paragraph on the key:**

  > `full_recheck_paths` names paths where that is not enough. A `lite` or `trivial` step
  > that changes one [moves up to `full`](#step-tiers), and no step gets a narrow recheck
  > after changing one. So `["**"]` makes every step run in `full` and turns narrow rechecks
  > off. The step's own plan in `steps/` counts, so `*.md` does the same. An entry that
  > matches nothing, a misspelt one for example, is not reported and has no effect.

  After "Every round is full if any of the four lists has an entry with ...": such an entry
  in `full_recheck_paths` also moves every `lite` and `trivial` step up to `full`.
- **"The round cap", a new limit:** "It counts on the branch of the repository that holds the
  session's current directory. If that is another repository, one nested in the project for
  example, on a branch not named `step-*`, verifiers go uncounted, even though the project
  itself is on a step's branch."
- **"Step tiers".** The list of what escalates, in full: a `trivial` step touching anything
  outside `trivial_paths` but its own plan, or changing something that is not
  documentation; a `lite` step over `tier_limits`; an existing test edited; a protected,
  decision or generated file touched; a path in `full_recheck_paths` changed; a red gate; the
  implementer's report that the step does not fit its tier; or a `lite` step's verify round
  that fails on anything but `test` and `doc` findings, after red CI too.
- **"Dark mode".** The hard stops that park a step: four failed rounds, a verifier the hook
  refuses, red CI after the fix attempt, CI that never starts, a merge refused because the
  head moved, a host action, a refusal, a step this machine cannot verify. What ends the
  run gains: a pull that is not a fast-forward, scratch space it cannot free.
- **"Upgrading and versions", a new part `### Upgrading to 0.4.0`:**
  - Update between steps, not in the middle of one, because the cap counts only rounds begun
    after the update: `claude plugin update step-loop@sandy-plugins`, then a new session.
  - It works if you change nothing: the one new setting has a default, and old `COUNT.jsonl`
    lines stay as they are.
  - What is new without any change: the hook that refuses a fifth verifier; a fix to tests
    or documents alone gets a narrow recheck, on which the step may merge; a `lite` step that
    fails on `test` or `doc` alone is fixed and stays `lite`; new lines in `COUNT.jsonl` have
    version 2, even where `PLAN.md` describes version 1.
  - What to change (`/step-loop:init` proposes the first two; commit them to the integration
    branch): (1) take Markdown that is the product out of `trivial_paths` (without the key,
    the default is `["*.md", "docs/**"]`); if it is in `docs_that_move`, name it in
    `full_recheck_paths`; (2) name in `full_recheck_paths` the paths that always need the
    full loop, or `["**"]` for neither narrow rechecks nor lighter tiers; (3) replace the
    format in `PLAN.md`'s "The count" with a pointer to `skills/step/COUNT.md`; (4) where a
    session allows only listed commands, allow the plugin's `scripts/count.py` before a dark
    run, or it waits at a permission prompt.
- **"What has been checked".** Three parts, each statement with the version it was seen on:
  1. *With plugin 0.1.0 on Claude Code 2.1.348*: the three existing bullets, and that the
     agents' tools and models have not changed since.
  2. *For 0.4.0 on Claude Code 2.1.358, Linux, with a local stand-in for the model*:
     `acceptance.sh cap` (a fifth verifier is refused with permission prompts off, another
     agent is not) and `acceptance.sh hook`. Earlier versions of `/step-loop:init` and
     `/step-loop:step` have run in real repositories; 0.4.0 was itself built by 0.3.1.
  3. *Still to be checked before 0.4.0 is released*: in a logged-in session, both hooks
     (`bash tests/acceptance.sh hook`, `bash tests/acceptance.sh cap`), and that the refusal
     holds there with permission prompts off: if it does not, 0.4.0 waits for the operator's
     decision; the `macos` workflow green on the commit to be released (the last green run,
     on 2026-12-28, was from before `tests/snapshot.sh`, `tests/narrow.sh` and
     `tests/escalation.sh`, unless you find a newer one). *Not checked, and not holding up
     the release*: how the agents follow 0.4.0's new instructions in a live run, and GitHub
     refusing a merge because the head moved.
- **"Tests":** a line for `bash tests/escalation.sh`.
- **Wrapping:** rewrap every paragraph and list item of prose you change, and those in the
  four sections named in section 2 and in "Tests", to at most 85 columns, words otherwise unchanged. Tables
  and the note under the title stay.

## 5. Behaviour and edge cases

- **The check runs where the skill already runs it:** before each verify round and before
  the commit of a `lite` or `trivial` step, after each fix, and now by name after red CI. So
  a step never gets a reduced round after it changed a listed path.
- **The base is the merge base**, so a resumed parked step, or a fix after red CI, still
  counts what is already committed. The step's first commit holds `PLAN.md` and
  `COUNT.jsonl` too, so an entry that matches one of them escalates any fix after red CI.
  That errs towards `full`.
- **Changed and put back before the check:** the step does not change the path, and stays in
  its tier. `narrow` in item 3 stays stricter: it looks at every round.
- **An empty list skips the check.** Otherwise an `unknown` snapshot would escalate every
  lighter step in a repository that never set the key.
- **`**` from the start:** the step never ran in a lighter tier, so `escalated` is `null`, as
  `COUNT.md` defines it. An entry such as `*.md`, which also matches every step, escalates
  after the lighter attempt instead. The result is the same and costs one attempt.
- **Escalation after red CI** never amends or force-pushes. Failed rounds keep adding up
  towards the cap, and `COUNT.jsonl`'s line changes to `tier: full`, `escalated: lite`.
- **A `trivial` step after red CI** whose `full` round fails goes through item 4, unless
  another condition holds: D7 is about `lite` only.
- **No private project is named** in what is added; `sandy` is public and already named.

## 6. Tests

`tests/escalation.sh`, in the style of `tests/narrow.sh`: cut `snap`, `narrow` and `fp` out
of the skill, and the two-line call out of the escalation check; fail if one is not found.
Fill in the two placeholders (bash 3.2: with `${call//.../...}` or `sed`) and `eval` it. A
throwaway repository whose path has a space, `commit.gpgsign` off, a trap that removes
everything; end with `escalation: all checks passed`, exit 1 on a failure. No fakes: real
git and the skill's own text. Each case adds a plan under `steps/`, as a real step does.

| # | Case | Answer |
|---|---|---|
| E1 | with `db/**`: a file in `db/` edited; a new one untracked; one deleted; one moved to `src/` | full |
| E2 | with `db/**`: only `src/` and `steps/` changed | narrow |
| E3 | `**` with only the plan changed; `*.md` with only the plan changed | full |
| E4 | with `db/**`: a file in `db/` committed on the branch, then an uncommitted edit in `src/` | full |
| E5 | with `[x]` and only `src/` changed; `db/**` with `snap` redefined to print `unknown` | full |
| E6 | a misspelt `dbb/**` with `db/` changed | narrow |
| E7 | the index, `git status --porcelain --ignored -uall` and `fp`, before and after | the same |

| Acceptance criterion | Proof |
|---|---|
| 1. version `0.4.0`, and validate passes | `claude plugin validate .` in the gate; `grep '"version": "0.4.0"' .claude-plugin/plugin.json`; real |
| 2. init's `trivial_paths` and `full_recheck_paths` | *(reading)* init Parts 1, 2 and 3 |
| 3. upgrade notes, and that nothing has to change | *(reading)* README "Upgrading to 0.4.0"; `git diff 2542157 -- skills/init/SKILL.md` shows one new key in the settings template, and the skill's optional keys give its default; `python3 scripts/count.py check` accepts this repository's version 1 lines (real) |
| 4. "What has been checked" is true, and lists what is left | *(reading)*; the runs against the stub in section 7; `gh run list --workflow macos` |
| 5. D12 everywhere | E1 to E7 for the call (real); *(reading)* for the text: `grep -rn "full_recheck_paths\|escalat\|moves to" skills agents README.md examples` finds nothing that contradicts it |
| 6. the documents agree with each other and D1 to D9, D11, D12 | *(reading)*, the whole of `README.md`, `skills/` and `agents/` |
| 7. (added) every item of the orchestrator's list and of "Found besides" in section 2 is settled | *(reading)* |
| 8. (added) `fp`, `snap` and `narrow` are unchanged | `tests/fingerprint.sh`, `tests/snapshot.sh`, `tests/narrow.sh`; `git diff skills/step/SKILL.md` |
| 9. (added) the wrapped sections have no prose line over 85 columns | `awk 'length > 85 && !/^\|/ && !/^>/' README.md` (locale UTF-8) prints only the `/step-loop:init` line of the code block under "Install" |

Write no test that searches for wording. How an orchestrator acts on the new text in a live
session is unverified (D10).

## 7. Verification

    bash tests/escalation.sh       # focused
    bash tests/narrow.sh
    bash tests/run.sh              # the gate: 7 run
    git diff skills/step/SKILL.md  # no line of fp, snap or narrow changed
    git status --short             # the files in section 3, this plan, and PLAN.md

If the stub is there, on a copy: `acceptance.sh cap` and `hook` against it (section 2).

### Mutations

On a copy, in the call in `skills/step/SKILL.md`. M1 to M4 were tried
on a prototype and gave the wrong answer named; M5 was not tried:

- M1. `git merge-base HEAD <integration_branch>` becomes `git rev-parse HEAD`: E4 says narrow
- M2. only one `"$s"` at the end: E2 says full
- M3. `<full_recheck_paths>` moved between the second and third `--`: E1 says narrow
- M4. `<full_recheck_paths>` left out: E1, E3 say narrow
- M5. in `narrow`, `*[[{!\\]*` no longer refused: E5, `[x]`

Not verifiable here: macOS (the `macos` workflow, after the merge), a logged-in session, and
GitHub's refusal of a moved head.

## 8. Deviations and choices

- **A `lite` step that fails its round after red CI escalates**, unless only on `test` or
  `doc` findings. The skill said both that and "through item 4". D7 says "any other `lite`
  FAIL still escalates", so item 5 gives way. The other reading, that a step no longer
  escalates once its pull request is open, is simpler, since that round is already `full`,
  but narrows D7, which is the operator's. Confidence: medium. Reversing it: three sentences
  in the skill and one in the README.
- **D12 is decided by `narrow` and not by reading the list.** Step 04 failed a round because
  patterns are easy to misread. It adds a test the brief does not name, since a shell block
  in a skill gets one. Confidence: high. Reversing it: one bullet and one test file.
- **With `**`, steps start in `full`** instead of escalating after a lighter attempt that is
  certain to be thrown away. The result D12 asks for is the same. Confidence: high.
  Reversing it: one sentence.
- **A `trivial` step's own plan does not escalate it.** An old slip, not from steps 01 to 04,
  but init's narrower `trivial_paths` would turn it into an escalation of every `trivial`
  step. Confidence: high. Reversing it: a few words in the skill and the README.
- `examples/sandy.STEP-LOOP.md` and `agents/implementer.md` are not in the brief's build
  list. The first is named by the orchestrator, the second falls under "any line in `agents/`".
- Mutations are in section 7, the form of the installed 0.3.1 that runs this step.

## 9. Out of scope

The release itself: the tag, `main`, and the checks in a logged-in session (the operator's).
This repository's `STEP-LOOP.md` and `PLAN.md`: the operator may want `full_recheck_paths`
there after upgrading, and `PLAN.md`'s sentence on when a lighter step moves to `full` does
not name D12. Reporting an entry that matches nothing. One reading of patterns for
the tiers' `trivial_paths` and `test_paths`, which the orchestrator still matches by eye.
Whether failed reviews should count in the hook (step 01a's note).

## Document claims

`README.md`:

- "Per-repository settings": the tier row says `trivial_paths` never holds Markdown that is
  the product; `full_recheck_paths` names paths that need the full loop, a step that changes
  one runs in `full` and gets no narrow recheck, and `["**"]` does this for every step.
- "What the loop guarantees": the list of what the loop stops and asks on.
- "Narrow rechecks": a `lite` or `trivial` step that changes a listed path moves up to
  `full`; `["**"]` and `*.md` make every step run in `full`; an entry that matches nothing is
  not reported and has no effect; an entry of a refused form moves every `lite` and `trivial`
  step up to `full`.
- "The round cap": verifiers go uncounted when the session's current directory is in another
  repository on a branch not named `step-*`.
- "Step tiers": with `**` every step is `full` from the start and no tier is suggested; the
  list of what escalates; commits of an open pull request stay.
- "Dark mode": what parks a step; a pull that is not a fast-forward and scratch space that
  cannot be freed also end the run.
- "Upgrading and versions", "Upgrading to 0.4.0": the whole part.
- "What has been checked": the whole section.
- "Tests": the line for `bash tests/escalation.sh`.

`skills/step/SKILL.md`:

- Item 5: after red CI the round is followed by item 4 on FAIL, and a `lite` or `trivial`
  step gets the escalation check before it.
- "Step tiers": the `trivial` default paths; `**` makes every step `full` from the start; the
  escalation check's `trivial`, `full_recheck_paths`, implementer and `lite` entries;
  escalation with the pull request open.
- "When to stop": the list.

`skills/init/SKILL.md`:

- Opening rules: a revision also shows each key the file lacks.
- Part 1, "What is only documentation, and what needs the most care".
- Part 2: the step tiers entry.
- Part 3: the comments on `trivial_paths` and `full_recheck_paths`; the PLAN.md template's
  sentence on when a lighter step moves to `full`.
- Part 4: the list of what the loop stops and asks on.

`agents/implementer.md`: the `lite` or `trivial` paragraph names `full_recheck_paths`.

`examples/sandy.STEP-LOOP.md`: the comment on `full_recheck_paths`.
