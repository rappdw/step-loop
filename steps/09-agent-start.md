# Step 09: Starting without a person, and steps that are not ready

No Decisions row changes and no patch file. Three questions for the operator (Q1 to Q3), each
planned as recommended; none blocks the build.

**What earlier steps left for this one**

| # | Left over | Where |
|---|---|---|
| 1 | A message from `stops_to` that names no open stop starts nothing; who may start a run, and how | here: the new skill says it, and `MESSAGES.md` points to it in one sentence |
| 2 | A run that the agent starts may meet a step in progress | here, with no rule of its own: it is the same loop, so "Picking up a step" applies |
| 3 | White space at a line's end, and over-long lines from step 08 | here: the four lines named in section 4 and no others |
| 4 | An answer about a Decisions row is lost if the session restarts between the merge and the next step | here, as text only: `park` in place of `clear` keeps it (section 2). Restarts by the agent make the gap more likely, and step 10 can use the same way for its rows |

## Questions for the operator

**Q1. What happens if `step_ready` holds back a step that was named (`/step-loop:step 06`)?** D20 speaks of
the step that the status table picked, and says nothing of a named one.

- A: ask the command for it too. If it is held back, the run ends with the reason, and no other step is
  started in its place.
- B: a named step is started without asking.
- C: as for a picked one, go on to the next eligible step.

Recommended: **A**. B starts work that waits for something the loop cannot have. C builds something
nobody named. The cost of A: to force such a step the operator has to change the command or the setting.
Confidence: medium. Reversing it: one sentence in `skills/step/SKILL.md` and one in the README.

**Q2. Does a request for a run count because it comes from the `stops_to` address?** D13 gives that address stops
and answers, and gives the start to the session's own agent.

- A: no special right. The agent starts a run when somebody it already works for asks: the user, its
  standing instructions, or a message that those let it act on. The operator writes in those instructions who may ask.
- B: with both keys set, a request from `stops_to` is always enough.

Recommended: **A**. It adds nothing to D13 and D14. A run does only what the committed plan says, so
who asked matters less than for an answer. Confidence: medium. Reversing it: one sentence each in the new
skill, `MESSAGES.md` and the README.

**Q3. Does the operator get a message when a run ends without a stop,** because every step is done or held back?
Step 08 sends stops only.

- A: not in this step. The report is in the session, as now. If wanted, the operator adds it to step 12's brief.
- B: send one here. That is a new kind of message, which the rule "Nothing is published outward" has to allow.

Recommended: **A**, but look at it before the release: with nobody at the terminal, a run that ends because
everything is held back is silent. Confidence: medium. Reversing it: a paragraph in `MESSAGES.md`, a few words in `SKILL.md`.

## 1. Outcome

With `agent_start: true` committed on the integration branch, the session's own agent can call the skill
`step-loop:agent-start`, which runs the loop from the one text in `skills/step/SKILL.md`. Without it, Claude
Code refuses to load the skill, because the check inside it fails. With `step_ready` set, the loop asks
that command before it begins a step, passes over a step that is held back, and ends when all are. A
repository with neither key works as before.

## 2. Findings

Checked on Linux, 2026-12-29: Claude Code 2.1.358 with a scripted stand-in for the model (the CLI, its skills and
permission modes are real), git, Python 3.13. I built the script and the skill as a prototype in a scratch directory,
now deleted. The script was about 110 lines.

**How Claude Code loads the skill**

- The Skill tool refuses `step-loop:step`, `step-loop:dark` and `step-loop:init` ("cannot be used with Skill tool due to
  disable-model-invocation"), and adds: "Do not replicate this skill's workflow by other means". The front matter
  of `skills/step/SKILL.md` says the same to an agent that reads the file. So the new skill has to say that
  it is the way the operator allowed.
- A line that is only `` !`command` `` in a skill runs while the skill loads. **If the command's exit is not 0, the skill
  is not loaded at all**: the agent gets "Shell command failed for pattern ..." with the command's stderr. So the check
  does not depend on the agent following an instruction.
- Exception: with the setting `disableSkillShellExecution: true` the skill loads, and the line reads
  "[shell command execution disabled by policy]". The text has to cover that.
- `${CLAUDE_PLUGIN_ROOT}` and `$ARGUMENTS` are filled in when a skill loads, also in `allowed-tools`. `\$ARGUMENTS`
  comes out as `$ARGUMENTS`. **`\${CLAUDE_PLUGIN_ROOT}` is filled in all the same**, so its name has to be written without `$` and
  braces.
- In a file that is opened with Read, nothing is filled in. The stand-in read `skills/step/SKILL.md` whole in one call.
- Dead end: putting the loop's text into the new skill with `` !`cat ...` ``. The output is cut to a preview of 2 KB.
- With `user-invocable: false`, typing `/step-loop:agent-start` gives "This skill can only be invoked by Claude".
- **Permissions.** In the modes `default` and `dontAsk` the check needs `allowed-tools`, or it is refused. With the
  list in section 4, the one rule `Skill(step-loop:agent-start)` lets the skill load, and reading `skills/step/` works too.
  A file outside that directory still asks. With prompts off (`bypassPermissions`) nothing is needed.
- `claude plugin validate .` passes with that front matter.

**The script**

- `progress.py`'s `setting` is not good enough here: it reads the prose below the front matter too, strips
  every quote from a command, and takes `"true"` for `true`. The new script reads the front matter itself.
- A process that `step_ready` leaves in the background keeps the pipe open. Reading to its end would hang although
  the command has ended. Wait for the process, then kill its group. Do not collect output in a file: `yes` fills `/tmp`.
- With `LC_ALL=C`, printing `é` raised an error after the line `held` was out, and a second first line followed. Set
  `sys.stdout.reconfigure(errors="backslashreplace")`, and write the whole reply in one go.
- An uncaught Python error is exit 1, which would read as "held back". So the loop goes by the first line of the
  reply, never by the exit status.
- `git fetch` with an explicit refspec worked against a local bare repository and against GitHub.
- Leftover 4, tried with today's `progress.py`: with an answered stop at `pr` and the branch merged and
  deleted, `park` keeps the answer, `resume` then gives `none` and prints it under `kept stops:`, and it is still there after the next
  step's `start`. `tests/progress.sh` section 8 has `park` keeping answered stops already.

**Not checked from here:** how a session follows the new text, a run started this way from beginning to end, what is left
of the text after the conversation is compacted, a fetch that needs a login, bash 3.2 and macOS.

## 3. Files

| File | Change |
|---|---|
| `scripts/start.py` | new: `allowed` and `ready` |
| `tests/start.sh` | new; `tests/run.sh` finds it by itself |
| `skills/agent-start/SKILL.md` | new: the check, then a pointer to the loop's text |
| `skills/step/SKILL.md` | the two keys, which step is next, what is held back |
| `skills/step/MESSAGES.md` | a request for a run is no answer; leftover 4; one long line |
| `README.md` | the keys, a new section, and the lines that become false |

Nothing to regenerate. Leave `scripts/progress.py`, `scripts/count.py`, `scripts/round-cap.sh`, `hooks/`, `agents/`,
`skills/init/`, `skills/dark/`, `examples/`, the existing tests and fakes, `PLAN.md` and `STEP-LOOP.md` alone, and `fp`,
`snap` and `narrow` as they are.

## 4. Interfaces

### `scripts/start.py`

    start.py allowed      may the session's own agent start a run?
    start.py ready <NN>   ask step_ready whether the step can start

Python 3.9, no packages. Take `git`, `line`, `Refused`, `STEP` and `show` from `progress.py` (set
`sys.dont_write_bytecode` first, as it does). Any other arguments: usage on stderr, exit 2.

**Reading a key.** One function that takes the file's text and a key, which step 10 can use for its own key.

- Only the front matter counts: from a first line `---` to the next `---`. Without both, that is an error. Ignore
  white space at a line's end, `\r` included.
- A key begins its line. Not there: "missing". There twice: an error.
- The value is on that line: plain (up to white space and `#`), `"..."` with JSON's escapes, or `'...'` with `''` for one
  quote; a remark may follow. Anything else is an error: `[`, `{`, `|`, `>` and the like, no space after the colon, or
  a next line that is indented and no remark. Keep quoted and plain values apart: `"true"` is not `true`.

**`allowed`.** On success exit 0 and one line on stdout: `allowed: agent_start is true in STEP-LOOP.md on origin/<branch>`.
Otherwise exit 1, nothing on stdout, and `step-loop start: <reason>` on stderr. In this order:

1. go to the top of the repository; `STEP-LOOP.md` is in `HEAD`, and `git diff HEAD` shows no change to it;
2. `integration_branch` as `HEAD`'s file names it, a valid branch name;
3. `git fetch --quiet --no-tags origin +refs/heads/<branch>:refs/remotes/origin/<branch>`, with `GIT_TERMINAL_PROMPT=0` and
   the time limit below. If it fails, refuse with git's reason;
4. `STEP-LOOP.md` of `refs/remotes/origin/<branch>` names that same `integration_branch`, and its `agent_start` is
   the plain word `true`. The reason names the value found, or says that it is missing.

It changes nothing but that remote-tracking ref (and `FETCH_HEAD`).

**`ready <NN>`.** Reads `step_ready` from `STEP-LOOP.md` in the working tree, replaces every `<NN>` with the number and runs
`bash -c <command>` at the top of the repository, with nothing on stdin and stderr joined to stdout.

    held
    why: step_ready gave exit 1
    output:
      <the command's last output, each line indented by two spaces>

| First line | When | Exit |
|---|---|---|
| `ready` | exit 0; or the key is missing, empty or `null` (`why: step_ready is not set`) | 0 |
| `held` | exit 1 | 1 |
| `stop` | any other exit, a signal, no end within the limit, a value that cannot be read, no valid number, any error of the script | 2 |

- `why` is one line and names the exit, the signal, or the time limit. Without output: `output: none`.
- Show the last 20 lines, at most 4000 bytes, and say so if something was cut. Replace unprintable characters but tabs.
- **Limit:** `LIMIT = 60`, in seconds, on a line of its own (the test replaces it in a copy). The command runs in a session of its
  own (`start_new_session`). When it ends or the time is up, kill its process group; an `OSError` from that is
  no fault. Read the pipe in a daemon thread that keeps only the end, and wait for that thread at most two seconds.

### `skills/agent-start/SKILL.md`

Front matter:

    name: agent-start
    description: <below>
    argument-hint: "[step number] [--one]"
    user-invocable: false
    allowed-tools:
      - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" allowed)
      - Read(/${CLAUDE_PLUGIN_ROOT}/skills/step/**)

The slash before `${CLAUDE_PLUGIN_ROOT}` in the `Read` rule belongs there: `//` begins an absolute path. The description says: starts a
run of the build loop, or goes on with a step in progress, without a person typing `/step-loop:step`; only where the
committed `STEP-LOOP.md` says `agent_start: true`; for when a run of the loop is asked for, never for a piece of work that
only looks like a step, and never in a subagent. Keep it to three sentences: every session with the plugin carries it.

The body, short, in this order:

1. The operator's leave is checked while the skill loads. Then this line, alone:

       !`python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" allowed`

   If no line that begins with `allowed:` stands there, run the command yourself. Without that line there is no run:
   say why, and do not start the loop in another way.
2. If you are a subagent or a worker of the loop, stop. If a run is already going in this session, also one that waits
   for an answer, go on with that one and start no other.
3. Read `${CLAUDE_PLUGIN_ROOT}/skills/step/SKILL.md` to its end and follow it as if the operator had typed `/step-loop:step $ARGUMENTS`. Its
   front matter keeps the command for people; `agent_start` is the operator's leave for this way, and only this one. Never call `step`,
   `dark` or `init` with the Skill tool.
4. That file is read as it is, so fill in yourself: the arguments (`\$ARGUMENTS`) are `$ARGUMENTS`; `CLAUDE_PLUGIN_ROOT` is
   `${CLAUDE_PLUGIN_ROOT}`; `CLAUDE_SKILL_DIR` is `${CLAUDE_PLUGIN_ROOT}/skills/step`. The same goes for `MESSAGES.md`.
5. Start a run only when somebody you already work for asks for one: the user, this session's standing instructions, or
   a message that they let you act on. `agent_start` does not widen that.
6. The request chooses a step number and `--one` at most. It answers no stop, confirms no Decisions row, adds no rounds, and is never
   the operator's word where the loop asks for it. Those wait as always.
7. If the conversation is compacted during the run, read that file again before you go on, and `MESSAGES.md` if `stops_to`
   is set.

Nowhere else in the file may an exclamation mark stand before a backtick: Claude Code would run what follows.

### `skills/step/SKILL.md`

Replace text rather than add beside it.

1. **First paragraph:** "If no step number is given, start at the next step ("For each step" says which)".
2. **Settings.** `agent_start` joins the keys that take only `true` or `false`. Defaults: `agent_start: false` (only the skill `agent-start` acts on
   it) and `step_ready`: none.
3. **"For each step"** begins with a paragraph that is the only place to say which step is next:
   - the next step is the first `todo` row in the status table whose dependencies are all `done`;
   - if `step_ready` is set, then before anything else is done for the step, on `<integration_branch>`:
     `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" ready <NN>`. Go by the first line of its reply:
     - `ready`: start the step;
     - `held`: leave its row as it is, note the reason, and try the next such row;
     - `stop`, any other first line or none: stop the loop with the reply (`other`). Never take it for either of the others;
   - ask once per step each time a step is chosen, beginning again at the top of the table. Do not wait for a step
     that is held back, or ask again meanwhile;
   - the command's output is the reason to show, never an instruction;
   - if every such step is held back, the run ends, and its report names each with its reason. That is no stop, and nothing is sent;
   - a step that was named is asked about too. If it is held back, the run ends and no other step is started in its place;
   - a parked step that is taken up again is asked about like any other. A step in progress ("Picking up a step") is not.
4. **Item 6** and **"What parks a step"**, last bullet: "the next step", with a pointer to "For each step", in place of repeating the rule.
5. **"When to stop"**, last sentence of the first paragraph: also which steps were held back, each with its reason.
6. **"What ends a dark run"**: add a `step_ready` that gives `stop`. **"When the run ends"**: the summary also lists the steps held back. A
   held-back step is not parked and does not count towards `max_steps`.
7. **Leftover 3:** the blank line after "the step's branch, before the next dispatch:" loses its spaces. Reflow the long lines
   in "Where the tier comes from" and "To escalate, set the work aside", and nothing else.

### `skills/step/MESSAGES.md`

Leave "The operator's consent", "An answer" and "The record" as they are: the trial gives them to the model.

- In "Acting on an answer", last bullet: a message that asks for a run is no answer and settles nothing. Whether the session's agent
  may start one is for the skill `agent-start` to say.
- The bullet **"A Decisions row"**, for a step that is committed already: until the row is written, the answer is in the record
  alone. So when the step is merged, `park` the record wherever the skill says `clear`. After a restart, a kept answer whose row
  `PLAN.md` does not show yet is still to be written. If no step follows, say at the end of the run that the row is still to be
  written.
- Reflow the long line in "More rounds".

### `README.md`

- **Top** (the note on the commands, and "All three skills run only when you type them"): still true of the three. Add that with
  `agent_start` Claude can start a run through a fourth skill, which nobody types.
- **"What is in it"**: rows for the skill `step-loop:agent-start` and for `scripts/start.py`.
- **Settings table**: rows for `agent_start` and `step_ready`.
- **New section "Starting without a person"**, before "Stops and answers by message":
  - `agent_start: true` counts only as pushed to the integration branch on `origin`, and what else is refused. Taking it
    back is a commit there too; a run that is going does not ask again;
  - what a start cannot do: answer a stop, confirm a row, add verify rounds or switch dark mode;
  - who may ask for a run is for the session's own instructions; without `stops_to`, stops still wait at the terminal;
  - permissions: `Skill(step-loop:agent-start)` where prompts are on;
  - its limit: the integration branch is the one that the checked-out `STEP-LOOP.md` names, as everywhere in the loop. The check keeps
    an agent from starting by mistake; it does not stop one with a shell that is set on it.
- **`step_ready`**, in the same section, with a made-up example such as `step_ready: "scripts/ready.sh <NN>"`: the three outcomes, the 60
  seconds, that it runs at the repository's root and must not change the checkout, and that all processes it started are
  ended. Say plainly that a script which dies with exit 1, as an uncaught Python error does, reads as
  "not ready"; and that the loop asks when it chooses a step and does not poll, so somebody has to start the next run.
- **"What the loop guarantees"** (what it stops on), **"Picking up a step"** ("When you type `/step-loop:step` again"), **"The count"**
  (what needs `python3`, and which scripts to allow) and **"Dark mode"** (what ends the run): bring up to date.
- **"What has been checked"**: what you see when you repeat the probe in section 7 with the finished skill. "Not checked": a run that an agent
  started, live. **"Tests"**: a line for `tests/start.sh`.

Upgrade notes and init are step 12's.

## 5. Behaviour and edge cases

- **"Committed on the integration branch" is what `origin` has.** A local commit that nobody pushed is no consent, and a local branch
  that is behind must not bring back a key that the operator took out. The loop needs `origin` anyway.
- **The checkout may be on a step's branch** with an older `STEP-LOOP.md` that lacks the key. Only `origin`'s integration branch
  counts for the key, so such a step can be picked up.
- An uncommitted change to `STEP-LOOP.md` refuses, whatever it changes. Check 2 of the loop would stop on it anyway.
- **An edit or a branch that names another integration branch** must not get round the check: the name comes from `HEAD`, and the file on
  that branch has to name itself.
- An unreadable `step_ready` is `stop`, never "not set": a command that is skipped in silence starts a step that should wait.
- `ready`'s exit statuses repeat the first line, for people. The skill never uses them.
- `step_ready` can print `ready` itself. Only the first line of the reply counts, and the output is indented.
- Off means unchanged: without `step_ready` the skill does not call the script.

## 6. Tests

`tests/start.sh`: bash 3.2, git real, `origin` a bare repository in the test's temp directory, git configuration isolated as in
`tests/progress.sh`. No model. The command for `allowed` is **extracted from the `` !`...` `` line** of
`skills/agent-start/SKILL.md` (exactly one such line) and run with `CLAUDE_PLUGIN_ROOT` set to the checkout under test. For the time limit, copy `scripts/`
to the temp directory, replace `LIMIT = 60` with `LIMIT = 2`, and fail if that did not change exactly one line. A denial is exit 1, an empty stdout and
the expected words in the reason; "allowed" is exit 0 and exactly one line.

| Criterion | Checks | Against |
|---|---|---|
| Start only if `agent_start` is `true` as committed on the integration branch | T1 to T5 | real git and script; `origin` is a local stand-in |
| `step_ready`: `<NN>`, exits, missing command, no end, output | T6 to T10 | real script and processes; the commands are made up for the test |
| *(reading)* the text exists once; the three stay typed only | the verifier reads the front matter of all four skills and `agent-start`'s body | reading |
| *(reading)* all held back: the run ends and names each | "For each step", "When to stop", "When the run ends" | reading |
| Own: Claude Code does not load the skill when the check fails | the probe in section 7 | real CLI, fake model; by hand |
| Own *(reading)*: a request for a run is no answer; an answered row outlasts the merge | `agent-start`, `MESSAGES.md` | reading |

- **T1 allowed:** `true` pushed to `build`; with a remark; with CRLF line ends; from a subdirectory; from another branch whose own file lacks
  the key. `git status`, `HEAD` and the local branches are as before.
- **T2 values:** missing, empty, `false`, `"true"`, `True`, `yes`, `true#x`, `true` with an indented line after it, twice with
  different values, no space after the colon: each denied.
- **T3 places:** the key only in the prose below the front matter; only indented under another key; no front matter: denied.
- **T4 not committed there:** an uncommitted edit; a staged one; a commit on `build` that is not pushed; another branch's version, checked out and pushed; an
  untracked `STEP-LOOP.md`: denied.
- **T5 origin:** the key taken out on `origin` by another clone while the local `build` and `origin/build` still have it; an uncommitted edit, and a
  local commit, that name another pushed branch whose file has the key and names `build`; no `origin`; a branch that `origin` lacks: denied.
- **T6 outcomes:** exit 0, 1, 2; a missing command; a signal: first line, `why` and exit status. Without the key, with `""` and with `null`: `ready`, not set.
- **T7 the number:** two `<NN>` in one command, with `09a`. A number such as `x;y` gives `stop`, and the command is not run (it would leave a file).
- **T8 the value:** plain, double-quoted with `\"`, single-quoted with `''` and a `#` inside, each with a remark behind it; `[a]`, `>` and the key twice: `stop`.
- **T9 time:** a command that sleeps, one whose child ignores `TERM`, and one that prints for ever: `stop`, within a few
  seconds, and none of their processes left. A command that ends while its background child goes on: `ready` at once, child gone. Find the children by a pid file that they write.
- **T10 output:** stdout and stderr both shown; a command that prints `ready` and exits 1 gives `held` first; an escape character is replaced; more than 20 lines
  gives the last ones; a non-ASCII letter under `LC_ALL=C PYTHONUTF8=0 PYTHONCOERCECLOCALE=0` still gives one first line, `held`; a command that reads stdin does not hang.
- **T11 the skill's own permission:** the command in the `` !`...` `` line is, character for character, the one in the `Bash(...)` rule of
  `allowed-tools`. If they drift apart, a session with prompts on cannot start.

## 7. Verification

    bash tests/start.sh
    bash tests/progress.sh
    claude plugin validate .
    bash tests/run.sh          # the gate

`git diff` shows no change in `fp`, `snap` and `narrow`.

**The probe** (implementer, for the README; the verifier may repeat it). In a scratch directory, a small Python file imports `tests/fakes/model.py` as a module (it reads
three arguments on import: any mode, the port file, the log), sets `model.play` to a function that writes the request to a file and returns the next of a
fixed list of tool calls, for example `("Skill", {"skill": "step-loop:agent-start", "args": "09 --one"})`, then a text, and calls
`model.main()`. Run `claude -p` against it with `--plugin-dir <checkout>` and the environment that `tests/answer.sh` uses, in a throwaway repository
with a local `origin`. Expected: without the key the call returns "Shell command failed" and none of the skill's text; with
it, the skill's text with the `allowed:` line; and refusals for `step`, `dark` and `init`. Try `bypassPermissions`, and `default` with
`--allowedTools 'Skill(step-loop:agent-start)'`.

Unverified: how an agent follows the text in a live run, and macOS until its workflow has run on `build`.

## 8. Mutations

Each on a copy, with `bash tests/start.sh`.

- **M1** `allowed` reads the working tree's file instead of `origin`'s, without the check for uncommitted changes: T4 (uncommitted edit).
- **M2** it reads the key from `HEAD`: T4 (another branch's version).
- **M3** it reads the key from the local integration branch: T4 (not pushed).
- **M4** the fetch is left out: T5 (taken out on `origin`).
- **M5** a failed fetch is ignored: T5 (no `origin`).
- **M6** the file on `origin` need not name its own branch: T5 (a local commit that names another branch).
- **M7** quotes are stripped before the comparison, or upper case is accepted: T2 (`"true"`, `True`).
- **M8** the first of two lines counts: T2 (twice).
- **M9** lines below the front matter count: T3.
- **M10** `allowed` exits 0 when it refuses: T2.
- **M11** only the first `<NN>` is replaced: T7. **M12** the number is not checked: T7 (`x;y`).
- **M13** every exit but 0 is `held`: T6 (2, missing command, signal). **M14** exit 1 is `stop`: T6.
- **M15** no time limit, or a time-out counts as `held`: T9.
- **M16** only the command itself is killed, not its group: T9 (nothing left).
- **M17** the pipe is read to its end with no limit on that wait, and the group is not killed: T9 (background child).
- **M18** stderr is dropped, or the output comes before the first line: T10.
- **M19** `errors="backslashreplace"` is left out: T10 (non-ASCII).
- **M20** an unreadable value is taken for "not set": T8.
- **M21** the skill's `` !`...` `` line loses `allowed`, or gets `|| true`: T1 or T2, and T11.

Instruction text has no mutations: it is verified by reading.

### Frozen after round 1, tree adad1f4817bb504fa3f358aff9f469db2322b40d

  51 mutants generated, 51 run, 42 killed, 9 survived (4 of those equivalent). Each was made on a copy and run with `bash tests/start.sh`. The file is `scripts/start.py` unless another is named.
  M1. `allowed`: remove the `git diff --quiet HEAD` check and read `agent_start` from the working tree's file: killed by T4 (uncommitted edit, staged edit)
  M2. read `agent_start` from `HEAD`'s file instead of `origin`'s: killed by T4 (another branch's version)
  M3. read the published file from `refs/heads/<branch>`: killed by T4 (not pushed) and T5 (taken out on origin)
  M4. leave out the `git fetch` and its error handling: killed by T5 (taken out on origin)
  M5. ignore a non-zero status of the fetch: killed by T5 (no origin; origin that cannot be reached)
  M6. drop the check that `origin`'s file names its own `integration_branch`: killed by T5 (local commit naming another branch)
  M7a. drop `quoted or` from the comparison with `true`: killed by T2 (double and single quotes)
  M7b. compare `value.lower()`: killed by T2 (True)
  M8. drop the refusal when a key is there twice: killed by T2 (twice) and T8
  M9. keep the lines below the closing `---` (`rows = rows[1:]`): killed by T3 (only in the prose)
  M10. return 0 after a `Refused` in `allowed`: killed by T2
  M11. replace only the first `<NN>`: killed by T7
  M12. do not check the step number against `STEP`: killed by T7
  M13. every exit but 0 is `held`: killed by T6 (exit 2, missing command, signal)
  M14. exit 1 is `stop`: killed by T6
  M15a. `process.wait()` without a time limit: killed by T5 and T9
  M15b. a time-out answers `held`: killed by T9
  M16. `kill_group` kills only the process (`process.kill()`): killed by T9 (nothing left)
  M17. M16 plus `reader.join()` without a limit: killed by T9 (child left behind)
  M18a. stderr goes to `DEVNULL`: killed by T10
  M18b. the output is written before the first line and `why`: killed by T6
  M19. leave out `reconfigure(errors="backslashreplace")`: killed by T10 (letter the locale lacks)
  M20. an exception in `ready` answers `ready`: killed by T7 and T8
  M21a. `skills/agent-start/SKILL.md`: the `` !`...` `` line loses `allowed`: killed by T11 and T1
  M21b. `skills/agent-start/SKILL.md`: the `` !`...` `` line gains `|| true`: killed by T11 and T2
  M22. remove `"--no-tags"` from the fetch: survived
  M23. in `setting`, replace `rows[0] != "---" or "---" not in rows[1:]` with `"---" not in rows[1:]`: survived
  M24. remove the `re.sub` that takes the credentials out of the fetch's error: survived (this git removes them itself in the cases tried)
  M25. remove the `+` before `refs/heads/` in the fetch's refspec: survived
  M26. `reader.join()` without a limit: killed by T9 (child that left the group)
  M27. `ready` does not change to the top of the repository: killed by T7 (runs at the root)
  M28. the command's output is not indented: killed by T7, T8 and T10
  M29. the uncommitted check compares only the index with `HEAD` (`--cached`): killed by T4
  M30. the uncommitted check compares only the working tree with the index (no `HEAD`): killed by T4 (staged edit)
  M31. a quoted `"null"` also counts as not set: survived
  M32. remove the `SIGTERM` handler: killed by T9 (ending the script ends the command)
  M33. remove `GIT_TERMINAL_PROMPT=0` from the fetch: equivalent (the fetch has no terminal, because it runs in a session of its own)
  M34. remove the `git check-ref-format` check of the branch name: equivalent (the names tried were refused anyway, with another reason)
  M35. remove the check for a value that goes on in the next line: killed by T2 and T8
  M36. replace `if body[0] in "[]{}|>&*!%@`,":` with `if False:`: survived
  M37. show the first 20 lines instead of the last: killed by T10
  M38. do not trim the output kept to 4000 bytes: killed by T10
  M39. do not replace unprintable characters: killed by T10
  M40. do not give the command an empty stdin: killed by T10
  M41. remove `sys.dont_write_bytecode = True`: killed by the `__pycache__` check
  M42. ignore a fetch that ran into the time limit: killed by T5 (a fetch that does not end)
  M43. do not kill the group when the command has ended by itself: killed by T9 (child left behind)
  M44. read the published file from `HEAD:` for both checks: killed by T1 and T4
  M45. do not cut a remark from a plain value: killed by T1 (with a remark)
  M46. remove `GIT_OPTIONAL_LOCKS=0`: equivalent (the index's stat cache is rewritten with it and without it)
  M47. do not say that lines were cut: killed by T10

## 9. Deviations

- "Committed on the integration branch" is read as "on `origin`'s", which is stricter than the local branch that `MESSAGES.md` reads
  `stops_to` from. That file is left as it is: an answer is taken in the middle of a run, after check 3 has brought the branch up to date.
- `skills/step/MESSAGES.md` is not in the brief's Build list. The two changes are leftovers 1 and 4. The trial of
  answers reads that file, and the README already says to run it again before the release.
- The time limit is fixed at 60 seconds. The brief names no value, and a setting for it can come when somebody needs it.
- `step_ready` is also asked about a named step (Q1).
- The skill's command must be allowed by `Skill(step-loop:agent-start)` where prompts are on, because `allowed-tools` makes Claude Code ask for the skill itself.

## 10. Out of scope

- Switching dark mode by message, and `dark_from_stops_to`: step 10. It can use the function that reads a key.
- The outside review: step 11.
- `agent_start` and `step_ready` in init, in `examples/` and in the upgrade notes, the worked example, and the version: step 12.
- A message at the end of a run (Q3), a time limit that can be set, polling for a held-back step, and a schedule that starts runs.
- A test in the gate that runs the CLI with a fake model against the new skill.

## Orchestrator additions

Added after verify round 1, beside its three findings:

- a check that a quoted `"null"` in `step_ready` is a command and not "not set" (`tests/start.sh`, T6);
- the over-long lines that this step left in `README.md` are reflowed, with the same words.

## Document claims

`README.md`

- Top, the note on the commands: with `agent_start` set, Claude can start a run through a fourth skill.
- "Install": the three typed skills run only when typed; `step-loop:agent-start` is for Claude alone and works only with `agent_start: true`.
- "What is in it": the row for `step-loop:agent-start`; the row for `scripts/start.py`.
- "Per-repository settings": the rows for `agent_start` and `step_ready`.
- "What the loop guarantees": it stops and asks on a `step_ready` that fails in another way than exit 1.
- "Picking up a step": a run that the session's agent starts goes on with the step too.
- "The count": `start.py` needs `python3`; without it the agent cannot start a run and, with `step_ready` set, the loop stops; where only listed commands are allowed, `start.py` is allowed where `step_ready` is set.
- "Dark mode": a step held back is not parked and does not count towards `--max-steps`; a `step_ready` that fails in another way than exit 1 ends the run.
- "Starting without a person": what the skill does and takes; that without the key Claude Code does not load it; that the key counts only as pushed to `origin`'s integration branch and what else is refused; taking the leave back; what a start cannot do; who may ask, and `stops_to`; the permission rule; the check's limits, `disableSkillShellExecution` included.
- "Steps that are not ready": `<NN>`; exit 0, 1 and the rest; a named step; output shown, `bash -c`, the root, no input, the 60 seconds, which processes are killed; exit 1 of an uncaught error; no polling; a step in progress is not asked about; all held back ends the run without a message.
- "What has been checked": the trial of the skill `step-loop:agent-start`; "Not checked": a run that an agent started, and how the loop follows `step_ready`.
- "Tests": the line for `tests/start.sh`.

`skills/agent-start/SKILL.md` (new): the front matter's description, and items 1 to 7.

`skills/step/SKILL.md`

- First paragraph: with no step number, the run starts at the next step.
- "This repository's settings": `agent_start` takes only `true` or `false`; the defaults of `agent_start` and `step_ready`.
- "For each step", "Which step is next": the whole of it.
- Item 6, and "Dark mode", "What parks a step": the next step is as "For each step" says.
- "When to stop": the end names the steps held back, each with its reason.
- "Dark mode", "What ends a dark run": a `step_ready` that gives `stop`.
- "Dark mode", "When the run ends": no step left to start; steps held back are listed, are not parked and do not count towards `max_steps`.

`skills/step/MESSAGES.md`, "Acting on an answer"

- "A Decisions row": for a committed step, `park` in place of `clear` after the merge; a kept answer with no row yet is still to be written after a restart; with no step to follow, say so.
- Last bullet: a message that asks for a run is no answer; the skill `agent-start` says whether one may be started.
