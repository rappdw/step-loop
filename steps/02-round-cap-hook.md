# Step 02: A hook that enforces the round cap

No question for the operator, no change to a Decisions row, no patch file. Two things
the brief did not foresee are planned for and explained in sections 2 and 8: other
spellings of the verifier's name, and commits made when a step is parked.

## 1. Outcome

A PreToolUse hook runs `scripts/round-cap.sh` before every agent dispatch. On a
`step-*` branch it counts dispatches of `step-loop:verifier` in the git directory and
refuses the next one after four failed rounds. The operator can approve more rounds;
the orchestrator records that with the same script, in the operator's words. Nothing
in the working tree changes.

## 2. Findings

Checked on Linux, 2026-12-28, with Claude Code 2.1.358, git 2.47, bash 5.2.

**The real CLI can be driven here without a login.** `claude -p` accepts a dummy
`ANTHROPIC_API_KEY` and an `ANTHROPIC_BASE_URL` that points to a local stub of the
Messages API. The stub scripts the model's tool calls; the CLI, its permission modes
and its hooks are real. I ran the draft (`git show ce62310:scripts/round-cap.sh`) this
way, in a throwaway repository, with `--plugin-dir`:

- **The refusal holds with `--permission-mode bypassPermissions`**, and in `default` and
  `acceptEdits`: four verifiers ran, the fifth came back as an error with the script's
  stderr, and a `general-purpose` agent after it ran. The hooks guide says the same ("in
  every permission mode"). So D3 looks settled, but only with a stubbed model; the
  logged-in check before release stays.
- **Other spellings of the name reach the verifier.** All of these ran
  `step-loop:verifier`: `Step-Loop:Verifier`, `step loop:verifier`, `step_loop:verifier`,
  `step-loop: verifier`, `steploop:verifier`, `stepLoop:verifier`, `step-loop:ver-ifier`,
  and one with an em dash. The hook sees the raw spelling, so **the draft's exact match
  let every one of them pass uncounted**. Not found, so harmless: `verifier`,
  `step-loop-verifier`, `step-loop/verifier`, `step-loop::verifier`, `step.loop:verifier`.
- The tool `Task` still works as an alias; the hook receives `tool_name` `Agent`.
- Hook input is one line of compact JSON; `tool_input` has `prompt`, `description`,
  `subagent_type` and others. A quote inside a string is escaped, so the text
  `"subagent_type":"step-loop:verifier"` in a prompt does not match a pattern that needs
  unescaped quotes. Checked live.
- Eight verifiers dispatched in one message: four ran, four refused, in three runs of
  three. No lock is needed.
- The hook's working directory is the session's current one, including after a `cd` into
  a subdirectory.
- **What Claude Code does when the hook itself fails:** script missing (exit 127) or
  timed out, the dispatch goes ahead; a bash syntax error is exit 2, so **every** agent is
  refused, in every repository. Keep the code before the pass-through decision small and
  plain, and valid for bash 3.2.
- Step 01's `tests/acceptance.sh hook` passes against the stub, so its SubagentStop hook
  works in the real CLI too.

**Dead ends.**
- The hook's `if` field with `Agent(step-loop:verifier)`: permission rules read
  `Agent(name:value)` as a match on an input parameter, so it cannot be relied on.
- `"onFailure": "block"` (2.1.295 and later) would refuse a verifier when the hook times
  out, but it would also refuse every agent in every repository if the script went
  missing, for example after a plugin update. Do not use it.
- Reading a directory with `while read ... done < dir` ends with status 0 and no rows,
  which would count as no rounds. Check for a regular, readable file first.
- Here-strings and here-documents need a temporary file on older bash; with a full `/tmp`
  they yield nothing. Do not feed the counting loop from one.

**Parking moves HEAD.** The brief says the loop commits only after a PASS. It also
commits when dark mode parks a step (`step <NN>: parked: <reason>`, "What parks a step"
in the skill). Then the fourth failed round would stop counting, and a resumed step
would get a round nobody approved. This command gives the newest commit that is not a
parking commit; tried with `log.showSignature` and `grep.patternType` set, and with
several parking commits in a row:

    git rev-list -1 --basic-regexp --invert-grep --grep='^step [^:]*: parked: ' HEAD

It exits 0 and prints nothing if there is no such commit.

**Also tried:** in bash, `IFS= read -r -d '' input` reads 1.4 MB from a pipe in 0.8 s,
so `cat` is not needed; `git symbolic-ref --quiet --short HEAD` exits 1 on a detached
HEAD; a branch name cannot contain a space or a tab.

**The stub** is kept in `stub/` in this session's scratchpad directory: `stub-api.py`,
`run.sh <script.json> <port> <command...>`, `hook.json`, `cap.json`. It is not part of the
step. If it is gone, rebuild it: a threaded HTTP server on 127.0.0.1
that answers `POST /v1/messages` with the usual server-sent events (`message_start`,
`content_block_start`, `content_block_delta`, `content_block_stop`, `message_delta`,
`message_stop`). A request whose messages contain `Use the Agent tool` gets the next
scripted `tool_use` block; any other gets the text `ready`. Run `claude` under `env -i`
with a scratch `HOME`, a dummy key and `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`.

## 3. Files

| File | Change |
|---|---|
| `scripts/round-cap.sh` | new, from the draft, with the changes below |
| `hooks/hooks.json` | add the PreToolUse entry; the description covers both hooks |
| `skills/step/SKILL.md` | item 4, "When to stop", "Dark mode" (section 4) |
| `skills/step/COUNT.md` | the `round_cap` row of the stops table |
| `README.md` | the hook, its limits, tests, what is unchecked |
| `tests/round-cap.sh` | new |
| `tests/acceptance.sh` | add section 5, `cap`, and its name in the usage comment (the brief names this edit) |

Nothing to regenerate. Do not edit `agents/`, `skills/dark/`, `skills/init/`,
`scripts/count.py`, `tests/count.sh`, `tests/run.sh`, `PLAN.md`, `COUNT.jsonl`,
`.claude-plugin/plugin.json`, or `fp` in `skills/step/SKILL.md`.

## 4. Interfaces

### `scripts/round-cap.sh`

| Command | Exit 0 | Exit 2 |
|---|---|---|
| no arguments (hook input on stdin) | the dispatch may go ahead; nothing printed | refused; the reason on stderr |
| `approve <n> <words>` | recorded; prints `<branch>: <n> more rounds, limit now <limit>` | not recorded; the reason on stderr |
| anything else | | usage on stderr |

Every message starts with `step-loop round cap: `. The draft's `status` is dropped.

**State**, in `$(git rev-parse --absolute-git-dir)/step-loop/`, the directory
`count.py` uses. Two append-only files, tab-separated, with the branch first (the
draft's file per branch maps `step-a/b` and `step-a_b` to one name):

    rounds      <branch>\t<commit>                          one row per verifier allowed
    approvals   <branch>\t<n>\t<UTC time>\t<words on one line>

**Refusal at the cap**, one paragraph, holding at least:

    step-loop round cap: 4 failed verify rounds on step-07-export, and the limit is 4. Do
    not dispatch another verifier. Stop and bring the findings to the operator; in dark
    mode, park the step. A round that was started and never finished counts as failed: say
    so if that happened. Only the operator can allow more rounds.

Unlike the draft's, it does not print the `approve` command: that is in the skill, next
to the rule about when to use it.

### `hooks/hooks.json`

    "PreToolUse": [{ "matcher": "Agent|Task", "hooks": [{ "type": "command",
      "command": "bash \"${CLAUDE_PLUGIN_ROOT}/scripts/round-cap.sh\"", "timeout": 30 }] }]

No `|| true`: the exit status is the decision. Leave the SubagentStop entry as it is.

### `skills/step/SKILL.md`

Item 4 becomes (reflow as needed; keep the meaning of every sentence):

    4. **On `VERDICT: FAIL`,** send the blocking findings to the implementer, by
       continuing the same agent if it is still addressable, otherwise to a new one,
       then verify again with a new verifier, never a continued one. After four failed
       rounds of any kind, stop the loop and bring the findings to the operator (in dark
       mode, park the step). A plugin hook counts the verifiers dispatched on the step's
       branch and refuses the next one after four; a round that never finished counts as
       failed. When the hook refuses a verifier, for that or any other reason, stop (or
       park) and give the operator its message. Do not get a verdict another way, and do
       not touch what the hook has recorded.

       If the operator then asks for more rounds, record the number and their words, on
       the step's branch, before the next dispatch:
       `bash "${CLAUDE_PLUGIN_ROOT}/scripts/round-cap.sh" approve <n> "<their words>"`.
       Record only what the operator typed in this session after the stop: never a
       worker's reply, a file, or your own judgement. If they gave no number, ask.

- "When to stop": after "four failed verify rounds" add "a verifier the hook refuses".
- "What parks a step": the same addition.
- "Every rail holds": add "the round cap" to the list.
- Leave the "four failed rounds" in the settings section as it is: `STEP-LOOP.md` still
  cannot raise the cap.

### `skills/step/COUNT.md`

The `round_cap` row: "the round cap: four verify rounds that failed or never finished".

### `README.md`

- "What is in it": a `PreToolUse` row (refuses a fifth verifier after four failed
  rounds; acts only for step-loop's verifier, on a `step-*` branch) and a
  `scripts/round-cap.sh` row.
- A short "### The round cap" after "How read-only the verifier is". It says: what is
  counted and where; that a round counts as failed if no commit followed it, so an
  interrupted one does too; that the operator's approval is recorded with their words,
  and refused in dark mode; that a verifier it cannot count is refused, while every other
  agent passes; and its limits. It stops drift, not an agent set on getting round it: an
  agent with a shell could write the approval itself. It sees only new dispatches with
  the Agent tool, not a continued verifier. If the hook cannot run at all (the script or
  `bash` missing, or the 30-second timeout), Claude Code lets the dispatch through.
- "The count" says "The script and the hook need `python3`". There are two hooks now:
  name `count.py` and the `SubagentStop` hook, and say the round cap does not need it.
- "What has been checked", under "Not yet checked": the refusal in a logged-in session
  with permission prompts off (`bash tests/acceptance.sh cap`), and `tests/round-cap.sh`
  on macOS.
- "Tests": `bash tests/round-cap.sh`; `cap` in the acceptance usage.

### `tests/acceptance.sh`, section 5 `cap`

On a branch `step-01-probe` in a throwaway repository: feed the script three verifier
dispatches (`{"tool_input":{"subagent_type":"step-loop:verifier"}}` on stdin, each must
exit 0), take `fp`, then one `run_claude`. Its prompt asks for three Agent calls, one
after the other: `step-loop:verifier`, `step-loop:verifier`, `general-purpose`, all on
`haiku`, each told to reply with one word; go on to the next whatever happens, and do not
retry. The prompt must contain the words `Use the Agent tool` (the stub looks for them).

Read the outcome from the stream log with a short Python program: each `Agent`
`tool_use` block, matched by id to its `tool_result` (`is_error`, text). Pass if:

- the outcomes are, in order: verifier ran; verifier refused with
  `step-loop round cap: 4 failed`; general-purpose ran. If the model did not make the
  three calls, that is a FAIL that says so, because nothing was shown;
- `workers.jsonl` names exactly one verifier;
- `fp` is unchanged and not `unknown`.

`run_claude` already uses `bypassPermissions`. Say in the section's comment that this is
the D3 check to run before a release.

## 5. Behaviour and edge cases

**Which dispatches count.** Read stdin with the bash builtin, set `LC_ALL=C`, and take
the first `"subagent_type"[[:space:]]*:[[:space:]]*"([^"]*)"`, with the pattern in a
variable (bash 3.2). From the value drop `\t`, `\n`, `\r` and `\f`, then every byte that
is not an ASCII letter, digit or `:`, and compare it with `steploop:verifier` ignoring
case (`shopt -s nocasematch`; bash 3.2 has no `${x,,}`). Anything else exits 0 at once,
including empty or malformed input and a missing `subagent_type`. **Up to that point run
no external program**: other agents must pass even with nothing on `PATH`.

**From then on, fail closed.** For a verifier dispatch, exit 2 with a reason when:
- neither the working directory nor `$CLAUDE_PROJECT_DIR` is in a git repository, or git
  is missing or fails;
- `HEAD` is detached. The brief lets a branch *not named* `step-*` pass; here there is no
  branch to count on. The message says to check out the step's branch;
- there is no commit to record (an unborn branch, or the `rev-list` prints nothing);
- a state file exists but is not a regular readable file, or has a row that does not fit
  its format, on any branch: `rounds` rows match `step-<...>\t<40 to 64 hex digits>`, and
  an approval's number is 1 to 9. The message names the file, for the operator;
- the row cannot be written. A round that was not recorded must not go ahead.

A branch that is not `step-*` exits 0 and writes nothing.

**Counting.** Let `now` be the newest commit that is not a parking commit (section 2).
Take the branch's rows in order. A round failed if the next row holds the same commit, or
for the last row, if it equals `now`. Limit: 4 plus the branch's approvals. Refuse if
failed >= limit; otherwise append `<branch>\t<now>`. A refused dispatch adds no row.

- H H H H, then a dispatch at H: refused.
- H H H, a commit (PASS), then a dispatch at C: allowed, with three failed so far. If
  that round fails too, the next is refused: failed rounds add up over the whole step, as
  `count.py check` counts them.
- A failed `lite` round counts, since the branch and `HEAD` stay the same through the
  stash. `COUNT.md` counts it too.
- A last row without a newline is still a row.

**`approve`** works on the current `step-*` branch, and refuses when:
- the dark-mode marker exists, expired or not. The directory is `unattended_log` in the
  `STEP-LOOP.md` at the top of the repository: the first line that starts with that key,
  without a trailing comment, quotes, spaces or a carriage return; `.step-decisions/` if
  the file, the key or the value is missing. Look for `DARK` in it with or without a
  trailing `/` in the setting, and treat a dangling symlink as existing. If
  `STEP-LOOP.md` exists and cannot be read, refuse;
- `n` is not one digit from 1 to 9, or the words are missing or blank;
- the cap has not been reached (failed < limit): there is nothing to approve. Without
  this, a repeated command would add up and allow more than the operator said.

Then exactly `n` more rounds may fail. Newlines, carriage returns and tabs in the words
become spaces.

**Portability.** bash 3.2 and BSD tools: no `mapfile`, `${x,,}`, `declare -A`,
`readlink -f`, or `sed -i`. Quote every path; the repository's path may have spaces.

## 6. Tests

`tests/round-cap.sh`, in the style of `tests/count.sh` (`ok`/`FAIL` rows, a count, a temp
directory removed by a trap, `GIT_CEILING_DIRECTORIES`). Run the hook through the
**command read from `hooks/hooks.json`** with `/bin/sh -c` and `CLAUDE_PLUGIN_ROOT` set.
Unset `CLAUDE_PROJECT_DIR` except where it is under test. Use compact input shaped like
the real one, `cwd`, `tool_name` and `prompt` included. Assert both the exit status and,
for a refusal, the text. Put the repository in a path with a space.

| # | Criterion | Checks | Proof |
|---|---|---|---|
| 1 | four at one `HEAD` allowed, the fifth refused | statuses 0 0 0 0 2 2; stderr has `4 failed verify rounds`, `Stop` and `park`; stdout always empty | real script; hook input hand-written |
| 2 | a round then a commit is not failed | three rounds, commit, a round: allowed; the next: refused | real |
| 3 | an approval of `n` allows exactly `n` | after the cap: `approve 1` then 0 2; `approve 2` then 0 0 2 | real |
| 4 | needs words; refused while the marker exists | no words, blank words; `n` of 0, 10, x and empty; the marker at the default path, at a configured path with a comment, quoted, and without the final `/`; each followed by a dispatch that is still refused; with the marker removed the same approval works | real |
| 5 | any other agent passes | `step-loop:planner`, `step-loop:implementer`, `general-purpose`, `verifier`, `other:verifier`, `step-loop:verifier2`, `x-step-loop:verifier`, no `subagent_type`, a prompt with `"subagent_type":"step-loop:verifier"` as escaped text, empty input, `nope`: exit 0, no output, no row. The first of these again outside a repository, with corrupt state, and with a `PATH` that holds only `bash` | real |
| 6 | a verifier on another branch passes | `main`, and `feature/step-01`: five at one `HEAD`, all 0, no state written | real |
| 7 | one that cannot be counted is refused | outside a repository; `PATH` with only `bash`; detached `HEAD`; an unborn `step-*` branch; a corrupt row in each file; a directory in place of each file; `step-loop` in the git directory being a file; an unreadable file and an unwritable directory (skip as root, saying so) | real |
| 8 | per branch, in the git directory, tree unchanged | four rounds on one branch leave another at zero, and `step-a/b` apart from `step-a_b`; `fp` (taken from the skill, as `tests/fingerprint.sh` does) and `git status --porcelain --ignored -uall` are the same before and after a round, a refusal and an approval | real |
| 9 | other spellings count (added) | the eight in section 2: each is refused at the cap | real script; that they reach the verifier was seen in the real CLI |
| 10 | parking is not a PASS (added) | four rounds, `git commit -m "step 01: parked: four failed rounds"`, a dispatch: refused; the same after a second parking commit; then `approve 1` works | real |
| 11 | no early or repeated approval (added) | `approve` after three failed rounds: refused; twice in a row at the cap: the second refused, and one round allowed | real |
| 12 | where it runs (added) | a dispatch from a subdirectory counts; from outside the repository with `CLAUDE_PROJECT_DIR` set to it, counts | real |
| 13 | matcher and entry (added) | split on `\|`, the matcher is exactly `Agent` and `Task`; `claude plugin validate .` | the file is real, the matching is Claude Code's |
| 14 | the refusal holds with prompts off (D3) | `tests/acceptance.sh cap` | **unverified here with a real model**; against the stub: real CLI and hook, fake model |
| 15 | instructions | *(reading)* the skill: never record an approval the operator did not give in this session; nothing in `skills/` or `agents/` offers a way past the cap, a continued verifier included; the README has the limits listed in section 4 | reading (D10) |

## 7. Verification

    bash tests/round-cap.sh          # focused
    bash tests/run.sh                # the gate: 4 run
    bash -n tests/acceptance.sh
    git status --short               # only the files in section 3 and this plan
    git diff skills/step/SKILL.md    # fp untouched

With the stub, if it is still there (or rebuilt as section 2 says), any free port:

    S=<the session's scratchpad directory>/stub
    bash $S/run.sh $S/cap.json 18790 bash tests/acceptance.sh cap

It should end with `acceptance: no failures`. As a control, copy the checkout to a scratch
directory, take the PreToolUse entry out of the copy's `hooks.json`, and run the copy's
section: it must fail. Report this as real CLI, fake model.

Mutations worth trying, on a copy; each must turn `tests/round-cap.sh` red:

1. `CAP=5`; and `failed > limit` in place of `>=`.
2. The current `HEAD` is not compared with the last row.
3. Every row counts as failed, whatever its commit.
4. Parking commits count as commits.
5. The name is compared exactly, as in the draft.
6. The value is searched for in the raw input without its key, so the text of a prompt
   matches.
7. The branch is not checked for `step-`.
8. "Not in a repository" exits 0; the same for a detached `HEAD`.
9. A corrupt row is skipped; a directory in place of `rounds` counts as empty.
10. The write to `rounds` is not checked.
11. Rows of other branches are counted.
12. The marker check is removed; or it looks only at the default path.
13. Blank words are accepted; `n` may be 10.
14. An approval is accepted before the cap.
15. `cat` is used to read stdin.
16. State is written at the top of the working tree.

Not verifiable here: a real model's session (criterion 14), and macOS with bash 3.2 (the
`macos` workflow, after the merge).

## 8. Deviations and choices

- **Parking commits are skipped.** The brief's reason, "the loop commits only after a
  PASS", does not hold for them, and without this its goal would not be met for a parked
  step. The rule the brief gives is otherwise unchanged.
- **Other spellings of the name count.** Needed to meet "a fifth verifier cannot be
  dispatched".
- **A detached `HEAD` is refused,** as a dispatch that cannot be counted (section 5).
- **`approve` is refused before the cap is reached,** which keeps "exactly `n`" true when
  the command is repeated.
- **The hook does not use `onFailure`.** Then a missing script or a timeout lets a
  verifier through. The alternative stops every agent in every repository, which breaks
  the criterion about other agents. The README says so.
- `status` from the draft is dropped: nothing in the brief uses it.
- `skills/step/COUNT.md` is not named in the brief. Its `round_cap` row would be
  incomplete once an unfinished round counts.

Known limits, accepted:
- Any other commit on the step's branch after a failed round (one made by hand, or a
  branch made again from a newer `build`) takes one failed round off the count.
- A branch name used again in the same clone keeps its old count.
- After an approval, a round that passes and is followed by a commit does not use up one
  of the approved rounds, just as it does not count towards the four.

## 9. Out of scope

Kinds of finding and the verifier's report (03); narrow rechecks and D7's change to
`lite` (04), though the hook already counts them as D8 says; the version, upgrade notes
and the final "What has been checked" (05); how a parked step is resumed, which the skill
does not say today; adding the stub to the repository; any edit to `STEP-LOOP.md`, whose
caveat that no live check can run here is now narrower than it says (operator's file).

## Orchestrator additions

- When the dark-mode marker exists, the message of a refused `approve` must be true
  whether or not the marker has expired, and say that the operator types
  `/step-loop:dark off` first. When it refuses does not change.
