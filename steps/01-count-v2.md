# Step 01: COUNT.jsonl version 2, its checks and token counts

No question for the operator, no change to a Decisions row, no patch file. Choices the
brief left to the plan are under "Deviations and choices".

## 1. Outcome

`skills/step/COUNT.md` defines version 2 of a `COUNT.jsonl` line. `scripts/count.py`
checks the lines, adds them up, and reads the workers' token use from their
transcripts, which a SubagentStop hook notes in the git directory. The orchestrator is
told to write and check version 2 lines. This repository's own `COUNT.jsonl` and
`PLAN.md` stay on version 1 (the installed 0.3.1 builds it) and are not edited.

## 2. Findings

Checked on Linux, Claude Code 2.1.358, git 2.47, Python 3.13, on 2026-12-28.

**Hook interface** (read in code.claude.com/docs/en/hooks.md and
plugins-reference.md; not run, because `claude -p` is not logged in here):

- SubagentStop input has `cwd`, `agent_id`, `agent_type`, `agent_transcript_path`,
  `stop_hook_active` and others. `transcript_path` is the *main session's* transcript:
  never use it. The documented example path starts with `~`, so expand it.
- A matcher with a `:` in it is an unanchored JavaScript regular expression. Anchor it.
- **Exit 2 from a SubagentStop hook stops the worker from finishing**, and so may JSON
  on stdout. `python3 <missing file>` itself exits 2 (tried). So the hook command ends
  in `|| true`, and `record` prints nothing on stdout.
- Hook commands get `${CLAUDE_PLUGIN_ROOT}` both substituted and in the environment, so
  a test can run the command from `hooks.json` with that variable set.
- `${CLAUDE_PLUGIN_ROOT}` and `${CLAUDE_SKILL_DIR}` are substituted in a skill's
  Markdown body, but are **not** in the environment of the Bash tool. A file the
  orchestrator reads later, such as `COUNT.md`, is not substituted. So the commands to
  run go in `SKILL.md`; `COUNT.md` must not contain `${CLAUDE_...}`.
- In a skill body `$0`, `$1` and so on are replaced by arguments. Do not write them in
  `SKILL.md`.
- Transcripts are written asynchronously. `record` therefore notes only the path;
  `tokens` reads the file later.

**Transcripts** (real ones on this machine, structure only): one JSON object a row, of
many `type`s. Rows of type `assistant` have `message.id` and `message.usage` with
`output_tokens` and `cache_read_input_tokens`. In 250 messages, 171 were spread over
several rows with identical usage, and no assistant row lacked `usage`. A worker's
transcript is `<session>/subagents/agent-<id>.jsonl`, its type `step-loop:planner`.

**The draft** (`git show ce62310:scripts/count.py` and `:hooks/hooks.json`) is a good
base. Its hooks file without the PreToolUse entry passes `claude plugin validate`. I ran
it in a throwaway repository. These are its faults; do not carry them over:

1. `record` accepts `other:planner` and plain `verifier` (it splits on `:`).
2. `record` drops a worker that has no `agent_transcript_path`, which later makes a
   partial sum.
3. `tokens` counts a missing `output_tokens` as 0, and skips assistant rows without
   usage: partial sums.
4. `tokens` ends in a traceback on a row that is JSON but not an object, and on a
   corrupt `workers.jsonl`.
5. `check` takes any line without `v` for version 1, so a version 2 line that lost its
   `v` passes unchecked. It also accepts `"v": 2.0`.
6. It has a fifth kind, `gate`. D5 has four; a red gate is `behaviour`.
7. `stops` is a list of objects; the brief says a list of reasons.
8. `report` silently leaves out faulty lines.

**Version 1 lines** (from git history): three key sets exist (0.1, 0.2 with
`dark_items`, 0.3 with `tier` and `escalated`). None has `v`, and in all of them
`rounds` is an integer. In version 2 it is a list. That is how to tell them apart.

**Dead ends.** Importing `count.py` from a test writes `scripts/__pycache__` into the
checkout, which is not ignored and would change the verifier's fingerprint: run the
script as a command. `focused_test` is `bash tests/<name>.sh`, so the test is a `.sh`.

The gate passes on this branch before any change (`gate: 2 run`).

## 3. Files

| File | Change |
|---|---|
| `skills/step/COUNT.md` | new: the format, the only place that defines it |
| `scripts/count.py` | new: `record`, `tokens`, `check`, `report` |
| `hooks/hooks.json` | new: the SubagentStop entry only (PreToolUse is step 02) |
| `tests/count.sh` | new: tests the script and the hook's command |
| `tests/acceptance.sh` | add section 4, `hook`, and its name in the usage comment (the brief names this edit) |
| `skills/step/SKILL.md` | point to `COUNT.md`; run `tokens` and `check` (section 4) |
| `skills/init/SKILL.md` | the template's "The count" points to `COUNT.md` |
| `README.md` | the hook, the script, the tests, what is unchecked |

Nothing to regenerate. Do not edit `.claude-plugin/plugin.json` (step 05),
`tests/run.sh`, `PLAN.md`, `COUNT.jsonl`, or `fp` in `skills/step/SKILL.md`.

## 4. Interfaces

### A version 2 line

    {"v": 2, "step": "07", "title": "Export", "tier": "full", "escalated": null,
     "rounds": [
       {"kind": "full", "verdict": "FAIL",
        "blocking": {"behaviour": 1, "test": 2, "doc": 0, "rule": 0}, "repeats": 0},
       {"kind": "full", "verdict": "PASS",
        "blocking": {"behaviour": 0, "test": 0, "doc": 0, "rule": 0}, "repeats": 0}],
     "stops": ["ci_red"], "human_items": 1, "dark_items": 0,
     "started": "2026-01-31T09:00:00Z", "finished": "2026-01-31T11:30:00Z",
     "tokens": {"planner": {"output": 16818, "cache_read": 372862},
                "implementer": null, "verifier": null}}

All 12 top-level keys, the four keys of a round, the four kinds in `blocking` and the
three roles in `tokens` are required, and no others are allowed. A count is an integer
of 0 or more; `true` is not a count. Times are exactly `%Y-%m-%dT%H:%M:%SZ`.

`stops` holds strings from this set; the same reason may appear twice:

| Reason | The loop stopped for |
|---|---|
| `decision` | a choice that was the operator's: a planner's question, a changed decision |
| `round_cap` | four failed verify rounds |
| `ci_red` | a failed CI run |
| `ci_absent` | no CI run for the commit |
| `host_action` | something only the operator can apply |
| `refusal` | a model's refusal |
| `settings_changed` | a worker changed `STEP-LOOP.md` or the dark-mode marker |
| `unverifiable` | a step this machine cannot verify and the plan does not cover |
| `operator` | the operator asked to stop |
| `other` | any other stop |

### `skills/step/COUNT.md`

Aim for under 70 lines. The example above, the stops table, and these meanings:

- One line per step, written on one line of the file. `step` is the number in the
  status table, as a string.
- `tier`: the tier the step finished in. `escalated`: the tier it started in if it
  moved to `full`, otherwise `null`.
- `rounds`: every verify round in order, including a lighter attempt that escalated and
  rounds after red CI. Empty only for a `trivial` step.
- `kind`: `full`; `lite` (the reduced verifier); `recheck` (a narrow recheck).
- `verdict`: the outcome of the round, not the verifier's word: a PASS with a changed or
  unknown fingerprint is a `FAIL` with one `rule` finding.
- `blocking`: the number of blocking findings of each kind. `behaviour`: the step does
  the wrong thing, or the gate is red. `test`: a check is missing, weak or dishonest.
  `doc`: a document is false or silent about a change. `rule`: a rule of the repository
  or the loop is broken, or the fingerprint changed or is unknown. Take the kind from
  the verifier's report; where it gives none, sort the finding by this list. What the
  orchestrator sends back after a PASS (item 5 of the skill) makes that round a `FAIL`
  too, with its findings counted.
- `repeats`: how many of the round's blocking findings repeat one from an earlier round.
- `human_items`, `dark_items`, `started`, `finished`: carry over the meanings in the
  current init template, which this file replaces.
- `tokens`: each role's output and cache-read tokens, summed over its workers and rounds,
  from `count.py tokens`; `null` when they cannot be read. Never the figure the runtime
  shows for a worker: that is a final context size, not spend (D9). Tokens used by
  agents that a worker started itself are not included.
- Version 1 lines have no `v`, and `rounds` is a number. They stay as they are.

### `scripts/count.py`

Python 3.9 syntax, standard library only, run as `python3 scripts/count.py <verb>`.

| Command | stdout | Exit |
|---|---|---|
| `record` (hook input on stdin) | nothing, ever | always 0; a reason goes to stderr |
| `tokens [branch]` (default: current branch) | one line: the `tokens` object | 0; 1 if git or the branch cannot be read |
| `check [file]` (default `COUNT.jsonl`) | one row per fault, then the summary | 0 clean; 1 a fault, or file unreadable |
| `report [file]` | the totals | 0; 1 file unreadable |
| anything else | nothing; usage on stderr | 2 |

No traceback for any input: a failure is one `step-loop: <reason>` line on stderr.

**Workers file:** `<git rev-parse --absolute-git-dir>/step-loop/workers.jsonl`, appended,
one object a line: `{"branch": "step-07-export", "role": "planner", "transcript": "<path>"}`,
where `transcript` is `null` if the hook input had no usable path. Step 02 will use the
same `step-loop/` directory.

**`check` output:** `COUNT.jsonl:3: <fault>`, then
`2 good, 1 bad, 4 from version 1 (not checked)`. Each fault names the key or round at
fault (`round 2: a PASS with blocking findings`; `missing key tokens`;
`step 07 is also on line 2`).

**`report` output**, for version 2 lines without faults:

    steps counted: 12 (left out: 4 from version 1, 1 with faults)
    passed round 1: 7 of 11 (63.6%)
    failed round 1 on test findings alone: 3 of 11 (27.3%)
    verify rounds per step: 1.55
    rounds: full 14, recheck 2, lite 1
    blocking findings: behaviour 4, test 9, doc 3, rule 1; repeats 2
    planner tokens: output 201816, cache reads 4474344 (known for 10 of 12 steps)
    (the same for implementer and verifier)

Shares and rounds per step are over steps with at least one round. With none, print
`none` in place of the figure; never divide by zero.

### `hooks/hooks.json`

One `SubagentStop` entry: matcher `^step-loop:(planner|implementer|verifier)$`,
`timeout` 30, and the shell-form command
`python3 "${CLAUDE_PLUGIN_ROOT}/scripts/count.py" record || true`.

### `skills/step/SKILL.md`

- Item 5, replace the whole "Append one line to `COUNT.jsonl`" bullet with:

      - Append one line to `COUNT.jsonl` for the step, in the version 2 format of
        `${CLAUDE_SKILL_DIR}/COUNT.md`, even where `PLAN.md` still describes version 1.
        Its `tokens` value is what this prints, run on the step's branch:
        `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/count.py" tokens`. Then run
        `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/count.py" check`. Correct a fault in this
        step's line to what happened, never to what passes; report a fault in another
        line and leave it. If the script cannot run, write `null` for each role's tokens,
        carry on, and say so in the step's report.

- Item 5, red CI: replace the parenthesis "(rounds, verdicts, stops, `human_items`,
  tokens, finish time)" with "and checks it again, as above".
- "Step tiers": delete the last paragraph ("In `COUNT.jsonl`, record `tier` ...");
  `COUNT.md` says it now.

### `skills/init/SKILL.md`

The template's "The count" becomes two sentences: the orchestrator appends one line to
`COUNT.jsonl` in each step's commit; the format is in the step-loop plugin,
`skills/step/COUNT.md`. Keep the heading, which Part 1 and Part 3 name.

### `README.md`

- "What is in it": rows for the hook (notes where each worker's transcript is, inside
  the git directory; acts only for step-loop's workers on a `step-*` branch) and for
  `scripts/count.py`.
- A short "The count" section after "Step tiers": what a line records, a pointer to
  `skills/step/COUNT.md`, and how a user runs `check` and `report` (from a checkout of
  this repository, or the installed copy under `~/.claude/plugins/cache/`). It needs
  `python3`; without it the loop still runs and tokens are `null`.
- "What has been checked": add the hook in a live session to "Not yet checked".
- "Tests": `bash tests/count.sh`, and `hook` in the acceptance usage.

## 5. Behaviour and edge cases

**`record`**
- Accept only `agent_type` equal to `step-loop:` plus one of the three roles. The script
  checks this itself and does not rely on the matcher.
- Use the input's `cwd` to find the repository; without one, the process's directory.
  Read the branch with `git symbolic-ref --short HEAD`. Not `step-*`, detached, or not a
  repository: write nothing.
- Once branch and role are known, always write a line, with `transcript: null` if the
  path is missing, empty or not a string.
- Catch every exception, including input that is JSON but not an object.

**`tokens`**
- Same transcript on several lines for a role (a worker that was continued stops more
  than once): count it once.
- Within a transcript, count each `message.id` once. If its rows differ, take the
  largest value of each field.
- A role is `null` if it has no line, or if any of its transcripts is `null`, missing,
  has a row that is not a JSON object (a cut-off last row included), has an assistant
  row without an id or usage, has an `output_tokens` that is not a count, or has no
  assistant message. `cache_read_input_tokens` must be present; `null` there means 0,
  any other non-count makes the role `null`. One role's failure leaves the others alone.
- A line in the workers file that cannot be read could belong to any role: all three are
  `null`. No workers file: all three are `null`. Both exit 0.

**`check`**
- No `v` and an integer `rounds`: version 1, not checked. No `v` otherwise: `missing key
  v`. `v` other than the integer 2 (`1`, `"2"`, `2.0`, `true`): unknown version.
- A repeated step is a fault on the later line. A version 2 line that repeats a version 1
  line's step is a fault too; two version 1 lines are not.
- Blank lines are skipped. An empty file is clean. A line that is not a JSON object is a
  fault, not a crash.
- `finished` equal to `started` is allowed.
- Four or more `FAIL` rounds need `round_cap` in `stops`, whatever the rounds' kinds
  (D8). `round_cap` with fewer is allowed.
- Added to the brief's list because each is a contradiction: `repeats` above the round's
  number of findings, or above 0 in round 1; `escalated` set while `tier` is not `full`.
- A `trivial` step may have rounds (after red CI). If it has any, the last must be PASS.
- Type faults (a list where a string belongs, `rounds: null`) are faults, never crashes.

**`report`** uses the same pass over the file as `check`, repeated steps included, so the
two never disagree about which lines are good. "On `test` alone" means `test` above 0 and
the other three kinds 0 in the first round, whatever that round's kind.

## 6. Tests

`tests/count.sh`, in the style of `tests/fingerprint.sh` (`ok`/`FAIL` rows, a count of
failures, temp directory removed by a trap, no `set -e` surprises around commands
expected to fail). Suggested helpers: a function that prints the good line after a
Python edit given as its argument (`line "d['tier']='huge'"`), and
`rejects <label> <edit> <text>`, which requires exit 1, the right line number and the
fault text. Put a good line before the bad one, so that the line number is tested.
Portability: no GNU-only flags, `grep -c` rather than `wc -l`, `mktemp -d` with `pwd -P`.
Transcripts are small files the test writes in the format found above.

| # | Criterion | Checks in `tests/count.sh` | Proof |
|---|---|---|---|
| 1 | `check` accepts a good line; rejects each listed fault, naming line and fault | `accepts`: the full example, a trivial step with no rounds, all-null tokens, PASS then FAIL then PASS (red CI). `rejects`, one each: missing top-level key, missing `v`, unknown key, missing and unknown key in a round, in `blocking` and in `tokens`, `v` of 3 and `2.0`, tier, round kind, finding kind, verdict, stop reason, PASS with findings, FAIL with none, last round FAIL, no rounds in `full` and in `lite`, finish before start, repeated step, not JSON, `true` as a count | real |
| 2 | four failed rounds need `round_cap` | four FAILs and a PASS without it: rejected; with it: accepted; three FAILs without it: accepted | real |
| 3 | version 1 accepted and counted | one line of each of the three version 1 key sets plus a version 2 line: exit 0, "3 from version 1" | real script, formats from git history |
| 4 | `tokens` counts a message once, a transcript once, adds up workers | a message over three rows; the same transcript recorded twice; two verifier transcripts; exact expected JSON | hand-written transcripts |
| 5 | `null`, never partial | one check per cause in section 5: each with a second, good transcript in the same role, and a good other role that keeps its number; also no workers file and a corrupt one | hand-written transcripts |
| 6 | `record`: only own workers, only `step-*`, nothing in the tree, never fails | through the **command read from `hooks/hooks.json`**, run with `/bin/sh -c` and `CLAUDE_PLUGIN_ROOT` set: each role recorded; `other:planner`, `planner`, `general-purpose` not; branch `main` and detached HEAD not; `git status --porcelain --ignored -uall` unchanged; exit 0 and empty stdout for empty input, `nope`, `[]`, `{}`, a missing `cwd`; the same with `PATH` set to an empty directory, and with `CLAUDE_PLUGIN_ROOT` pointing nowhere | real script and command; hook input is a fake |
| 7 | the matcher (added) | the matcher from `hooks.json`, as a regular expression, matches the three names and not `step-loop:planner2`, `x-step-loop:planner`, `general-purpose` or the empty string | the pattern is real, the JavaScript engine is not |
| 8 | `report` | a file with known figures, at least one step that failed on `test` alone, one on `test` and `doc`, one trivial, one version 1 line and one faulty line: the exact lines for the D4 share, rounds per step, findings by kind and the left-out count; an empty file exits 0 | real |
| 9 | the documented example is valid (added) | the JSON example taken out of `COUNT.md`, put on one line, passes `check` | real |
| 10 | instructions | *(reading)* `SKILL.md` item 5: version 2 even where `PLAN.md` says version 1; `check` before the commit; `null` and carry on. Nothing in `skills/`, `agents/` or `README.md` still gives the version 1 format as current, or says that the runtime reports tokens | reading (D10) |

`tests/acceptance.sh`, section 4 `hook`: in a throwaway repository on a branch
`step-01-probe`, one `run_claude` call dispatches `step-loop:planner` and then
`general-purpose`, both on `haiku`, each told to reply with one word. It passes if the
workers file has entries for `planner` and no other role, `count.py tokens` gives that
role an `output` above 0, and `fp` is unchanged. It **cannot run here**: check it with
`bash -n`, and list the hook firing in a live session as unverified. A dry run with a
stub `claude` on `PATH`, in a scratch directory, is worth doing but proves only the
section's own logic.

## 7. Verification

    bash tests/count.sh        # focused
    bash tests/run.sh          # the gate: 3 run (fingerprint, count, validate)
    bash -n tests/acceptance.sh
    python3 -c "import ast; ast.parse(open('scripts/count.py').read(), feature_version=(3, 9))"
    git status --short         # only the files in section 3 and this plan; no __pycache__
    git diff skills/step/SKILL.md      # fp untouched

Probe on real data: in a throwaway repository on a `step-*` branch, feed `record` the
path of a real worker transcript
(`~/.claude/projects/<project>/<session>/subagents/agent-*.jsonl`) and compare `tokens`
with a sum by `message.id` made another way. Print only the numbers.

Mutations worth trying, on a copy; each must turn `tests/count.sh` red:

1. `tokens` sums rows instead of distinct message ids.
2. `tokens` does not drop a transcript recorded twice.
3. An unreadable transcript is skipped instead of making the role `null`.
4. A missing `output_tokens` counts as 0.
5. A worker without a transcript path is not recorded.
6. `record` takes the part of `agent_type` after `:` without checking the plugin.
7. `record` ignores the branch name.
8. `|| true` removed from the hook's command.
9. `record` writes to the top of the working tree instead of the git directory.
10. The cap compares with `> 4` instead of `>= 4`.
11. Any line without `v` counts as version 1.
12. The check that the last round is a PASS removed; the same for "FAIL with none".
13. Repeated steps not checked.
14. `report` counts a first round that failed on `test` and `doc` as `test` alone.
15. `report` leaves out faulty lines without saying so.

Not verifiable here: the hook firing in Claude Code; macOS, bash 3.2 and Python 3.9 at
run time (the `macos` workflow runs after the merge to `build`).

## 8. Deviations and choices

None from the brief. Where it left room:

- `stops` is a list of strings, and the set is the one in section 4: the stops that
  `SKILL.md` names, plus `other`. Adding a reason later is a small change to one tuple
  and one table.
- All four kinds are required in `blocking`, even when 0, so that a missing count is a
  fault and not a silent 0.
- A lost record (the hook timed out, or the git directory could not be written) leaves
  no trace, so a role with another recorded worker would then be under-counted. The
  brief's `null` rule covers only what `tokens` can see. Not worth more machinery.
- Tokens used by agents that a worker starts are not counted: D9 says the workers'
  transcripts.

## 9. Out of scope

The PreToolUse hook and `scripts/round-cap.sh` (02); the verifier reporting kinds and
repeats, and any edit to `agents/` (03); narrow rechecks beyond the `recheck` value (04);
the version number, upgrade notes and the final "What has been checked" (05); moving this
repository's `PLAN.md` and `COUNT.jsonl` to version 2.
