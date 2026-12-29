# Step 08: Stops, answers and routine questions by message

No Decisions row changes and no patch file. Three questions for the operator (Q1 to Q3), each
planned as recommended; none blocks the build.

**Revised before building**, for a parked step that is taken up again. (1) Work under a parking commit never
gives `pr`: `progress.py` now sees to that, pushed or not, and undoing the parking commit is gone from the
plan. (2) An answer that gives more rounds to a parked step counts at once: `approve` works for the step its stop
names, whatever is checked out. (3) Found while trying both: a parked branch has to take in the integration
branch first, and `round-cap.sh` must not take that merge for a PASS.

**What earlier steps left for this one**

| # | Left over | Where |
|---|---|---|
| 1 | The README says that no real model has been tried | here: the operator has run the trial, so the README is false |
| 2 | The trial accepts a record with its two ids swapped | later, with a brief that names the edit (Q1). Here the README says so |
| 3 | "An answer settles a stop only if" | here |
| 4 | A step that is picked up is the one step of `--one` | here |
| 5 | A stop without a progress record has no id | here: `stop <reason> --step <NN>` |
| 6 | `clear` drops a parked step's open stop | here: a new command `park` keeps it |
| 7 | `crossSessionInbound` | here in the README, as something to set before `stops_to`. Init says it in step 12 |

## Questions for the operator

**Q1. When is the trial made to check that the two ids are under the right names?** The
conventions let a step edit an existing test only if its brief names it, and this brief does not
name `tests/acceptance.sh`.

- A: later. The operator adds the edit to step 12's brief, before the last run of the trial.
- B: here, as added scope. The operator's two runs would then be of an older trial.

Recommended: **A**. The trial has to run again before the release anyway, since this step
and step 10 add to the file it tests. Swapped ids spoil a record; they do not let a wrong answer
count. Confidence: high. Reversing it: `tests/acceptance.sh`, `tests/answer.sh`, one fake.

**Q2. Is a stop also sent in dark mode?** No brief says so. D14 expects answers while dark mode is on
("it never adds rounds").

- A: yes. The step is parked, or the run ends, as before, and the loop does not wait.
- B: no. The operator hears of it from the review ("off"), by message once step 10 is done.

Recommended: **A**. The goal says "each stop", and an operator who is away is the one a message
helps. The cost is messages at night. Confidence: medium. Reversing it: one paragraph of
`MESSAGES.md` and one of the README.

**Q3. How is a parked step taken up again?** No brief says, and without a rule an answer to a
parked step's stop leads nowhere: the loop stops on the branch that is there already.

- A: a short rule in "For each step": with the operator's word, go on with that branch, and a check in the script
  that its unverified work cannot pass for verified.
- B: a step of its own. Until then an answer to a parked step is recorded and has no effect.

Recommended: **A**. The traps found are handled (section 2). Confidence: medium. Reversing it: that rule in
`skills/step/SKILL.md`, one condition in `progress.py` (worth keeping anyway) and one line in `verifier.md`.

## 1. Outcome

With `stops_to` set, every stop of `/step-loop:step` also goes out by message under an id of its
own, and an answer that holds under D14 and D24 carries the loop on: a choice, more verify rounds, or
parking the step. `scripts/round-cap.sh` records more rounds by message only for an open stop and
with the message's id. An open stop outlives a restart and the parking of its step. With
`routine_questions: proceed` the loop takes the recommended option on a routine question, says so
by message, and goes on. Without the new keys the loop sends nothing and reads nothing.

## 2. Findings

Checked on Linux, 2026-12-29: Claude Code 2.1.358, git 2.47, Python 3.13, bash 5.2. I built both
scripts' changes as a prototype on a scratch copy (about 85 new or changed lines in `progress.py`, 30 in
`round-cap.sh`), again for the revision. Today's `tests/progress.sh` and `tests/round-cap.sh` pass with it unedited, and
the cases below came out as section 4 says. The prototype is deleted.

- **One command has to do both things.** If `answer` runs first, the stop is no longer open and
  the approval would be refused; if the approval is written first and the session dies, the stop stays
  open and could be answered twice. So `round-cap.sh approve ... --stop` calls `progress.py answer`
  itself, after all its own refusals and just before it writes. If it dies in between, the stop is
  settled without rounds, and the hook then refuses the next verifier: that is the safe side.
- **`dirname` in `round-cap.sh` breaks a test**: "without git on PATH" runs with bash alone. Work out the
  script's directory with builtins (`${0%/*}`), before the `cd` to the top of the repository,
  and stay behind the pass-through decision.
- Today's rows in `approvals` match `...\t.+$`, so a fifth column is accepted by the hook
  as it is, and by an older version of it too.
- `approve 1 go on` (words without quotes) has four arguments. It must still give "usage": test the
  fourth for `--stop`.
- **`progress.json` cannot hold every stop.** There is none before a step begins or after it is
  parked, and in the case `ask` it may be damaged. A second file for stops that belong to no
  record covers leftovers 5 and 6 with one mechanism.
- **Today a parked branch can give `pr`.** `with_record` returns it in three places: what passed is committed, `at` is
  `pr`, and nothing to verify at `verify` or `passed`. Only the first looks for a parking commit. With a parked
  branch checked out, `start` and `at verify` give `pr` by the third, and "Picking up a step" then waits for CI and merges.
- **Undoing the parking commit is not needed.** With the rule in section 4 a parked branch gives `plan`, `build`, `verify`,
  `verify` (at `passed`) and `ask` (at `pr`), tried with an unpushed parking commit and with one on top of a pushed
  commit. Not tried: a parking commit with only a plan in it. After the PASS, the new commit gives `pr` as usual. Undoing it could not be done for a pushed one, and would leave a
  changed tree into which nothing can be merged.
- **The branch needs the integration branch first.** Another step that merged meanwhile has added its line to `COUNT.jsonl`:
  where the parked branch has its own line already, the merge conflicts there, and the pull request would.
- **That merge must not count as a PASS.** Its title is a parking commit's, so the hook passes over it. But `git rev-list -1` then
  finds the integration branch's newest commit, and one failed round is forgotten (tried: three more rounds after an
  approval of two). With `--first-parent` it is two.
- **An approval does not need the step's branch checked out.** `rounds` names the branch, and the newest commit can be read from
  its ref. Tried with step 07 parked at the cap and step 09 in progress: the row is for 07, step 09's place and `git status`
  do not change, and once 07 is taken up exactly two verifiers run.
- **The trial feeds `MESSAGES.md` to the model.** So the operator's runs hold for the text they
  read. Keep "The operator's consent", "An answer" and "The record" as they are but for leftover 3,
  put the new sections after them, and do not say that a record in the plan has to come after a
  command: the trial's repository has no progress file.
- `count.py` accepts `question_sent` already; only `COUNT.md` says that nothing writes it.
- From step 06, not repeated: with permission prompts off a message from another session is held
  unless the *user's* settings have `"crossSessionInbound": "accept"`; the project's settings do not count.

**Not checked from here:** how a session follows the new text, the operator's runs of the trial (taken
from the operator's report), a real messaging tool, bash 3.2 and macOS.

## 3. Files

| File | Change |
|---|---|
| `scripts/progress.py` | stops without a record, `park`, `drop` |
| `scripts/round-cap.sh` | an approval by message |
| `tests/progress.sh`, `tests/round-cap.sh` | new cases; no existing check changes |
| `skills/step/MESSAGES.md` | leftover 3; new sections for the loop |
| `skills/step/SKILL.md` | the keys, the rule on messages, short pointers to `MESSAGES.md` |
| `skills/step/COUNT.md` | the loop now writes `question_sent` |
| `agents/verifier.md` | "Routine answers" is approved scope; which changes to read on a parked branch |
| `README.md` | keys, answers by message, round cap, picking up, what has been checked |

Nothing to regenerate. Leave `scripts/count.py`, `hooks/`, `skills/init/`, `skills/dark/`,
`examples/`, `tests/acceptance.sh`, `tests/answer.sh`, `tests/fakes/`, `tests/run.sh`, `PLAN.md`
and `STEP-LOOP.md` alone, and `fp`, `snap` and `narrow` as they are.

## 4. Interfaces

### `scripts/progress.py`

**Kept stops** are in `<unattended_log>stops.json`: `{"v": 1, "stops": [<stop>, ...]}`, a stop
having the same keys as in the record, and its step being the part of its id before the last `-`.
It is checked, saved and refused like the record (symlink, unknown key, two stops with one id, not
ignored by git). Update the usage text at the top of the script.

| Command | Does |
|---|---|
| `stop <reason>` | as now: into the record |
| `stop <reason> --step <NN>` | a kept stop, for when that step has no record or a damaged one. Refused if a readable record of that step exists. Prints the id |
| `sent <id>`, `answer <id> ...` | as now, for a stop in the record, else for a kept one; also with a damaged or missing record |
| `start <NN> <tier>` | as now, and moves that step's kept stops, answered ones too, into the new record. Prints an `open stop:` line for each that is open |
| `park` | for a parked step: adds all stops of the record to the kept ones, then removes the record. Needs a readable record, on any branch. Makes no file if there are no stops |
| `drop <id>` | removes an open kept stop. Refused for one in the record or with an answer |
| `clear` | as now: the record goes with its stops; kept stops stay |

Exit codes and messages stay as they are. Accept `--step` only with a step's number.

- **Order of writing.** `park` saves the kept stops and then removes the record; `start` saves the record
  and then takes the stops out of the other file. If it dies between them an id is in both files. Then the
  record's one counts everywhere: `resume` lists it once, and `park` replaces the kept one.
- If the id is not found and the record is damaged, the reason names the damage.

`resume` lists open kept stops too, whatever the place, and prints kept stops, answered ones too, on
one line before `record:`

    place: ask
    why: <one line>
    open stop: 07-20260131T100000Z (decision), sent
    open stop: 08-20260131T110000Z (host_action), not sent, kept
    kept stops: [{"id": "08-20260131T110000Z", ...}]
    record: <the record, indented>

A damaged `stops.json` is `place: ask`, and `why` names the file. Kept stops alone change no place.

**Parked work never gives `pr`.** A parking commit is one whose title matches `step [^:]*: parked: `, as `with_record` tests
it today; put the test in a function. In `with_record`:

- if the recorded head is a parking commit, built work is what differs from the fork point (`fork`), not from that head. So
  what is under the parking commit counts as built and not verified;
- each of the three places that return `pr` also asks that the branch's newest commit is not a parking commit.

| The newest commit is a parking commit, the tree is clean | Place |
|---|---|
| at `plan`, `build` | as for uncommitted work: `plan`, `build` |
| at `verify`, `passed`, with built work under it | `verify` |
| at `verify`, `passed`, with only a plan under it | `build` |
| at `pr` | `ask`, and `why` says that the newest commit is a parking commit |
| not the recorded head | `ask`, as now |

Without a parking commit nothing changes.

### `scripts/round-cap.sh`

    round-cap.sh approve <n> <words>                                             at the terminal, as now
    round-cap.sh approve <n> <words> --stop <id> --message <id> [--turn <id>]    by message

The options come in this order. By message, on top of today's refusals (exit 2, nothing on stdout,
`step-loop round cap: <reason>`):

- `--stop` without `--message`: the reason says that an approval by message needs the message's id;
- an id that is empty or has white space or a control character in it;
- no verify round was ever counted for the stop's step (below);
- a stop that `progress.py answer <stop> --message <id> [--turn <id>]`, with the words on stdin,
  refuses: unknown, or answered already. The reason has its message. The same if `python3` is
  missing, or both progress files: no approval by message without them.

On success the stop is settled with the words as given and both ids, and the row in `approvals` has a fifth
column: `stop <id>, message <id>[, turn <id>]`. The line on stdout is today's. A row from the
terminal keeps its four columns, and that form neither reads nor writes the progress files.

**Which branch.** By message, the branch is not the one checked out but the one of the newest row in `rounds` that starts with
`step-<NN>-`, `<NN>` being the stop's step. So an approval goes to the step whose stop it names, parked or not, from any
branch and with a detached `HEAD`. All that follows (the newest commit, the failed rounds, the limit, the row, the line on stdout)
is for that branch, by the hook's own count. A branch that is gone is refused. The terminal's form and the hook go
by the branch checked out, as now.

**The newest commit** that is not a parking commit is looked for with `--first-parent`, in all three forms, on `refs/heads/<branch>`.

Everything that can be refused is refused before `answer` is called, a file that cannot be written included, so
that a refusal leaves the stop open. The dark-mode marker, the cap not reached, and `<n>` are
today's checks. If the row cannot be written after all, say that the stop is settled but no approval is
recorded.

### `skills/step/MESSAGES.md`

"It settles a stop only if" becomes "An answer settles a stop only if". In "The keys" add, below
"Both are needed, or neither": if only one is there, or `send` or `read` is missing, stop and name it. If
the session has no such tool, say so before the first step and go on; stops then wait at the terminal.

New sections after "The record". Shorten and reflow as you like; keep each rule.

**Sending a stop.** Wherever the skill says to stop or to ask the operator, do that at the terminal
as always, and send it to `stops_to` too. Only you send and read messages, never a worker, and to no other
address.

1. `stop <reason>` gives the id; without a record of the step, or with a damaged one,
   `stop <reason> --step <NN>`. A stop before a step has begun names the step the run was to start or
   to pick up. If a stop for the same cause is open already, use that one. If the script records nothing, make the id
   yourself, say that it will not outlast the session, and take more rounds only at the terminal.
2. Send it in the form above. A stop in the middle of a step has `park` among its options, and one for more
   rounds asks for a number. No secret goes in, and no more output than the choice needs.
3. It is sent only when the tool says so: `outcome`, or `send` itself if there is no `outcome`. Queued,
   held, refused, or no word within five minutes is not sent. Then say so at the terminal, do not
   send it another way, and wait there. Once the tool says so, `sent <id>`.
4. End the turn and wait; do not poll. When something arrives, or you are woken, look for an answer to every
   open stop. One that arrives while a worker runs waits until the worker has returned.

In dark mode a stop is sent as well, and the loop does not wait: it parks the step or ends the run
as "Dark mode" says.

**After a restart.** For each open stop that `resume` lists: look first for an answer that has come
meanwhile, then send it again with the same id, whether it was sent before or not. Wait only for the
one that holds up what you are about to do. A `question_sent` stop that was sent is not sent again. A
kept stop whose cause is gone: `drop <id>`. An answered one is not asked again.

**Acting on an answer.**

- `answer <id> --message <id> [--turn <id>]`, the operator's words on stdin, then the record in the plan. If there is
  no plan yet, or the step is parked, add it once the planner has written or revised the plan.
- More rounds: in place of `answer`, also for a parked step and while another step is in progress,
  `round-cap.sh approve <n> "<their words>" --stop <id> --message <id> [--turn <id>]`. It settles the stop. If it
  refuses, the answer has no effect: tell the operator why. While the dark-mode marker exists it always refuses.
- A Decisions row that it confirms or changes: write the row on the branch of the step in progress, or of
  the next step before `start`, with `DECIDED <date>`. It goes in that step's commit. With a step in progress, run
  `at <its stage>` after it, or a restart finds `PLAN.md` at odds with the record.
- **To park the step:** `answer` and nothing in the plan. The branch and its pull request stay as they are: nothing is
  pushed, closed or merged. Only if there is uncommitted work, commit it on the branch
  (`step <NN>: parked: <reason>`). Then go on as "What parks a step" says: check out
  `<integration_branch>`, `park`, the row in the next step's commit, and the next step that is ready, this one left out.
  If there is none, end the run and say that the row still has to be set to `parked`.
- For a kept stop of a parked step: `answer`, or `approve` for more rounds. If the answer to its latest stop lets the step go on
  (more rounds do), then with dark mode off the step counts as `todo` again, although its row says `parked`: it is chosen in the
  table's order, after the step in progress. "For each step" says how to take it up.
- A message from `stops_to` whose own words name an open stop, but which is unclear or asks for what is
  ruled out: one reply that says what is missing. Reply to nothing else.

**Routine questions** (`routine_questions: proceed`, read like `stops_to` from the committed file).
With dark mode off, and `stops_to` set, a question of the planner's is routine if it changes no operator decision and dark mode
could take its recommended option ("What you decide" in the skill). Never routine: an `ASSUMED` row, whatever
item 1 calls a change to an operator decision, a red CI run, more rounds, anything else that stops the loop. In
doubt, it is not routine: wait.

1. Write it into the plan under `## Routine answers (<date>)`: the id, the question, the options, the choice and
   why, the confidence, and what reversing it would touch.
2. `stop question_sent`, and send it: subject `[<owner/name>] step <NN> goes on: <question>`, the fields of a stop
   with `Chosen` (and why) in place of `Needed`, and a last line that says how to object: `<id>: <what instead>`.
3. When it is sent, go on. If it is not, wait as at any stop, and give it the reason `decision` in `COUNT.jsonl`.
4. The pull request's body lists each under "Decided without waiting": id, question, choice, why.

An answer that names the id of such a choice holds under the same rules; the choice itself is in the plan, on
`<integration_branch>` once merged. Look for one before each merge. Agreement is recorded and changes
nothing. An **objection**:

- **before the merge**: record it, do not merge, and send the step back to the planner (`at plan`) with the
  operator's words. Go on as item 1 says. An open pull request stays open and gets a further commit, as after red CI.
  Failed rounds keep adding up;
- **after it**: draft a new step, numbered with a letter after the one that made the choice (`07a`): its row, and a brief that
  names the choice, the objection with its message id, and what has to change. Finish the step in progress,
  then put the draft to the operator as a stop (`decision`, `--step 07a`) before the next one starts. Only
  once it is approved do the row and brief go into the next step's commit. Without approval nothing is written.
  A second objection to the same choice does nothing.

No answer is no approval: the choice is the loop's, and the pull request says so.

### `skills/step/SKILL.md`

Replace text rather than add beside it. Say nothing twice that `MESSAGES.md` says.

1. **Settings.** `routine_questions` takes only `wait` or `proceed`. Defaults: `stops_to` and `stops_tool`: none;
   `routine_questions: wait` (without `stops_to`, `proceed` has no effect: say so before the first step). Then: "If
   `stops_to` or `stops_tool` is set, read `${CLAUDE_SKILL_DIR}/MESSAGES.md` now. It adds to every place below that says to
   stop or to ask the operator. Otherwise no message settles anything."
2. **"Nothing is published outward."** "... no message to anyone but the operator in this session, with one exception:
   where `stops_to` is set, the messages that `MESSAGES.md` describes, to that address alone. With `issues: true` the
   pull request names the step's issue."
3. **"Keeping the record"**, table: `the operator has answered` stays; add `a stop's message is sent`: `sent <id>`; the last row
   splits into `the step is merged, or the operator says to drop the record`: `clear`, and `the step is parked`: `park`.
   Below it: if `start` names an open stop, settle that first.
4. **"Picking up a step"**: "With `--one`, it is that one step: the run ends once it is merged or parked."
5. **"For each step"**, after "stop and ask: it may hold work". If the operator says to go on with that branch, also in an answer to
   the parked step's latest stop:
   - check it out, and bring in the integration branch, whatever happened to it:
     `git merge --no-ff -m "step <NN>: parked: <integration_branch> brought in" <integration_branch>`. The title keeps the
     branch parked: nothing on it has passed since. In a conflict in `PLAN.md` or `COUNT.jsonl` alone, take the integration
     branch's rows and keep every line of both. On any other, `git merge --abort`, stop and ask;
   - `start` the record in the step's tier, then, if that is a lighter one, `at plan full`. Run the step from item 1. The planner
     revises the plan, and gets the stop's text, the answer, and the word that the branch holds an attempt that nobody
     verified. The first verify round is full;
   - after the PASS, commit on top. An open pull request gets that commit; correct a `COUNT.jsonl` line that is there already.
   And in **"Dispatching the workers"**: while the newest commit is a parking commit, the verifier also gets `git diff $(git merge-base HEAD
   <integration_branch>)` as the changes to judge, in every round. Your own read of the diff (item 5) is of that too.
   In **"Picking up a step"**, where GitHub is looked at, the bullet on an open pull request also has: with another place than `pr`, and
   a parking commit as the newest, go to that place if the open pull request's head is an ancestor of the tip, or if there is no pull request.
6. **Item 1**: where a question goes to the operator: with `routine_questions: proceed`, `MESSAGES.md` says which ones you
   take yourself.
7. **Item 4**: the terminal's form needs the step's branch checked out, as now. "Record only what the operator typed in this session after the stop, or an answer that holds under
   `MESSAGES.md`: ...". The command shown stays the terminal's.
8. **Item 5**, "On green": with a routine choice in this step, look for an objection before you merge.
9. **"Where the tier comes from"**: with `stops_to` set, suggest no tier.
10. **"What parks a step"**: `park` the record in place of `clear`.

Leave the sentences in "Dark mode" that say who may switch it as they are.

### Other instruction files

- `COUNT.md`, the paragraph after the table: `question_sent` leaves the list; the loop writes it for a routine question.
  A stop that a reason still in the list would fit stays `other`.
- `agents/verifier.md`, check 6: "Orchestrator additions", "Operator answers", "Dark-mode answers" or "Routine answers".
  Where it is told to read the uncommitted changes: "and, if you have been given a `git diff` command for the changes to judge, what
  that shows: part of them is committed, and none of it has been verified".

### `README.md`

- **Settings table**: `stops_to` and `stops_tool` lose "not used by the loop yet"; a row for `routine_questions`.
- **"Answers by message"** becomes "Stops and answers by message" (mend the links to it):
  - the three keys in a short YAML example with a made-up address; everything is off without them, and the terminal always works;
  - **before you set `stops_to`**: allow the tools in the session's permissions; if answers come from another
    session and permission prompts are off, set `"crossSessionInbound": "accept"` in the *user's* settings, or
    Claude Code holds every answer and the loop never sees one. That lets in messages from every other session. The loop
    does not poll a mailbox: something has to deliver the answer as a turn, or wake the session;
  - what goes out and what comes back: a stop has an id, sent again after a restart; one that the tool does not confirm
    waits at the terminal; an answer names the id; more rounds, a park, a parked step; dark mode sends and does not wait;
  - routine questions: what the loop takes itself, where it is listed, an objection before and after the merge;
  - the present text about `read` and `read: []`;
  - the trial: what it shows, and what it cannot: today's list, and that the two ids of a record stand under the right
    names. The operator ran it on Claude Code 2.1.358, once on `claude-fable-5-2` and once on `claude-opus-5-6`: 19 of 19
    cases passed each time. Those runs read `MESSAGES.md` before the loop's own sections were added, so it is to be run again before 0.5.0
    is released. "Unverified until the operator has run it" goes.
- **"The round cap"**: an approval by message needs the id of an open stop and the message's id; it needs `python3` and the progress
  file, and works for a parked step too. Parking commits, and the merge that brings the integration branch into a parked branch, do not count as a PASS. A limit: the script cannot tell whether an approval recorded as typed at the terminal really was.
- **"Picking up a step"**: the last limit goes. Add: open stops come back too, those of a parked step included, from
  `<unattended_log>stops.json`; how a parked step is taken up again.
- **"What the loop guarantees"** and **"What is in it"**: whatever the above makes false or silent.
- **"What has been checked"**: the trial as above. Not checked: how the loop sends, waits and takes answers in a live run.

## 5. Behaviour and edge cases

- **"As they are"** (an answer to park) is about what is committed and pushed. Uncommitted work has to go somewhere before
  another branch is checked out, and a commit on the step's own branch is where dark mode puts it. Unlike dark
  mode, nothing is pushed. The round cap does not take that commit for a PASS.
- **An answer to park leaves no trace in the plan**, or a clean tree would need a commit. Its words and ids stay in
  `stops.json`, and come back into the record when the step is started again.
- **More rounds for a parked step, and what a restart does to them.** Before `approve` has run, the stop is open: after a restart the
  loop looks for the answer again, and with `read: []`, where it is gone with the session, sends the stop again. Once `approve` has run,
  everything is on disk: the row in the git directory, the words in `stops.json`, from which `resume` shows that the step may go on. If another
  step is in progress, `approve` runs at the next point where an answer is looked at, and that step goes on undisturbed.
- **The cap is still reached when `approve` runs**: neither the parking commit nor the later merge changes the newest commit that counts. Taking the
  step up uses no round. Without an approval, a step parked at the cap is refused its next verifier, and that is a new stop.
- **"Latest stop"**, because a step can be parked twice: an older answer that let it go on must not take it up again.
- **The parking commit stays on the branch.** The pull request then has several commits; the merge is a squash.
- **A send without a confirmation may have arrived all the same.** So an answer to a stop that is not marked as sent counts.
- **A routine choice that was not sent is not taken**: D22 says that the loop then waits.
- **An answer typed at the terminal** settles a stop that was sent, by `answer <id>` without ids. A later one by message does nothing.
- `stop --step` works with a damaged record: that is one of the cases of `ask`.
- The stop reasons for stops before a step are `COUNT.md`'s: a row marked `ASSUMED` is `decision`, a red gate or a
  damaged record `other`.
- `skills/dark/SKILL.md` needs no change: `off` reviews at the terminal as before.

## 6. Tests

In `tests/round-cap.sh` and `tests/progress.sh`, in their style, in new sections. Git, both scripts and the hook's command are real.
Only one thing is faked: a `python3` that fails, first on `PATH`. A repository that keeps a progress file needs
`.step-decisions/` ignored; `.git/info/exclude` in the throwaway repository will do.

| Criterion | Checks |
|---|---|
| 1a. an approval by message is recorded with the message's id | `round-cap.sh`: at the cap, with an open stop, `approve 1` with words on two lines, `--message` and `--turn`: exit 0 and today's line; the last row has the fifth column; one more verifier runs and the next is refused; the stop in `progress.json` has the whole words and both ids. Without `--turn`: no turn in either. Also from a subdirectory of the repository, with the script (a copy in the temp directory) named by a relative path |
| 1b. refused without the id | `--stop` alone; `--message` without a value, blank, or with a space in it; `--message` or `--turn` without `--stop`; `--turn` without `--message` |
| 1c. refused for a stop that is not open | an unknown id; the same stop again under a new message id, *once the cap is reached again*, or "nothing to approve" hides it; an open stop of a step that has no counted round; one whose branch is gone; no progress file; `python3` fails |
| 1d. refused while the marker exists | with an open stop and all ids; the same command works without the marker |
| 1e. a refusal changes nothing | after each refusal in 1b to 1d, before the cap, with a bad `<n>`, and with `approvals` not writable (not as root): `approvals` as it was, the stop still open, and the verifier still refused where the cap is reached |
| 1f. the terminal as before | every existing check, unedited; with an open stop, `approve 1 "go"` gives a row of four columns and leaves `progress.json` byte for byte |
| 1g. (added) more rounds for a parked step | step 07 at the cap with an open stop, a parking commit, `park`; step 09 in progress with uncommitted work and one round of its own. `approve 2` for 07's stop: the row names 07's branch, the kept stop has the words and ids, and `git status`, step 09's `resume` and its number of allowed rounds are unchanged. Also from `build` and with a detached `HEAD`; with the marker it is refused and the stop stays open. Then 07 is taken up as the skill says, with a commit on `build` that is newer than the branch: exactly two verifiers run and the third is refused. The same without an approval: none runs. With a second branch `step-07-export-2`: the one with the newest row gets the approval |
| 2. *(reading)* what a stop names | read "A stop" and "Sending a stop" |
| 3. *(reading)* D22, and the same id after a restart | read "Sending a stop", "After a restart"; the script's part: an open stop keeps its id through `resume`, `park` and `start` |
| 4. *(reading)* an answer to park | read "Acting on an answer" and "What parks a step" |
| 5. *(reading)* D15 | read "Routine questions" beside D15, item by item, and the pointers in items 1 and 5 of the skill |
| 6. *(reading)* the one exception | read "Nothing is published outward"; look for any other line in `skills/`, `agents/` or `README.md` that lets a message go elsewhere, or forbids this one |
| 7. (added) a stop without a record has an id | `progress.sh`: without a record, on `build` and on a step branch, and with a damaged one: `stop other --step 07` prints an id of the usual form, two in one second differ, `sent` and `answer` work and keep the ids, a second answer is refused, and `resume` lists it as `kept` with its text. Refused: with a readable record of that step, without `--step` and without a record. Usage: a wrong option, no number, a bad number |
| 8. (added) a parked step's stops last | `park` from `build` with an open and an answered stop: the record is gone, `resume` says `none`, both stops are there, only the open one is listed as open, `answer` works on it. `park` without stops makes no file; without a record, with a damaged one, or with `stops.json` not ignored it is refused and the record stays. `clear` drops the record's stops and leaves kept ones |
| 9. (added) `start` takes them along | its own step's stops, open and answered, are in the new record, and another step's (`07a` beside `07`) stay kept; the open one is printed. `drop`: an open kept one goes; an unknown one, one in the record and an answered one are refused |
| 10. (added) a damaged `stops.json`, and one id in both files | empty, cut short, `[]`, another `v`, a key too many, a stop without a key, two with one id, a symlink: `ask`, also on a clean `build`, with the file named. The record of before `park` put back: the stop is listed once, `answer` goes to the record, and after `park` there is one, answered |
| 11. (added) `git status`, `fp`, the index and the hook's record stay as they are | the new commands in the existing sections 5 and 6 of `progress.sh`, through `quiet` and `kept` |
| 12. (added) parked work never gives `pr` | `progress.sh`, each with the tree clean and the parking commit as the newest: (a) alone on the branch, (b) on top of the step's own commit, (c) under a merge of `build` with the parking title, (d) with only a plan in it. After `start`, the places at `plan`, `build`, `verify`, `passed` and `pr` as in the table of section 4. Then a change and `at verify`: `verify`. Then `at passed` and a normal commit: `pr`, before and after `at pr`. And without any parking commit: a branch whose own commit changes `src.txt`, clean, record started on it, `at verify`: still `pr`. Existing checks for `pr` stay green unedited. *(reading)* how "For each step", "Picking up a step" and "Dispatching the workers" treat such a branch |
| 13. (added, *reading*) off means unchanged | without `stops_to`, no path in the skill reads `MESSAGES.md`, sends or suggests less; the only difference is `park` for `clear` |
| 14. (added, *reading*) leftovers 1, 3, 4 and 7 | the lines named in section 4 |

Everything a session does with the text is proven by reading only: list it as unverified, with macOS, a real messaging
tool, and the operator's runs of the trial.

## 7. Verification

    bash tests/progress.sh; bash tests/round-cap.sh      # the focused selection
    bash tests/run.sh                                    # the gate
    git diff --stat build -- scripts/count.py hooks skills/init skills/dark examples tests/acceptance.sh \
      tests/answer.sh tests/fakes tests/run.sh PLAN.md STEP-LOOP.md      # empty before the loop's own edits
    git diff build -- tests | grep '^-[^-]'              # no existing check removed
    grep -rn "not used by the loop\|nothing sends\|does not use answers\|until the$" skills agents README.md
    grep -rn "message" skills agents README.md

Read `MESSAGES.md` as a session that (a) stops at the cap and is answered by message, (b) restarts with that stop open,
(c) is told to park, (d) has a routine question whose message is held, (e) gets an objection before and after the
merge, (f) gets more rounds for a parked step, with and without a pull request, while another step is in progress, and restarts before and after `approve`. At each point there must be one next action, and every command must exist in the scripts with those words.

## 8. Mutations

On a copy. RC is `scripts/round-cap.sh` with `tests/round-cap.sh`; PR is `scripts/progress.py` with `tests/progress.sh`.

| # | Change | Goes red |
|---|---|---|
| M1 | RC: accept `--stop` without `--message` | 1b |
| M2 | RC: accept an id that is blank or has a space | 1b |
| M3 | RC: ignore the exit status of `progress.py answer` | 1c, 1e |
| M4 | RC: do not call `answer` at all | 1a, 1c |
| M5 | RC: call `answer` before the check of the marker | 1e |
| M6 | RC: call `answer` before the check that the cap is reached | 1e |
| M7 | RC: drop the marker check for the form with `--stop` | 1d |
| M8 | RC: leave out the fifth column, or its turn | 1a |
| M9 | RC: by message, use the branch checked out | 1g |
| M9a | RC: by message, take the first row of the step, or a row of any step | 1g, the second branch; step 09 |
| M9b | RC: read the newest commit from `HEAD` in the form by message | 1g |
| M9c | RC: drop `--first-parent` | 1g, a third verifier runs |
| M10 | RC: write the row twice, or `<n>` + 1 | 1a, the next verifier is refused |
| M11 | RC: demand `--stop` always | 1f |
| M12 | RC: the terminal's form settles the open stop | 1f |
| M13 | RC: treat unquoted words as options | 1f, "approval with unquoted words" |
| M14 | RC: do not try whether `approvals` can be written before `answer` | 1e |
| M15 | RC: take the script's directory after `cd` to the top | 1a, a relative path run from a subdirectory |
| M16 | PR: `stop --step` needs a readable record | 7 |
| M17 | PR: `stop --step` allowed beside a record of that step | 7 |
| M18 | PR: `sent` or `answer` looks in the record only | 7, 8 |
| M19 | PR: a second answer to a kept stop replaces the first | 7 |
| M20 | PR: `park` drops the stops, or the open ones, or the answered ones | 8 |
| M21 | PR: `park` removes the record before the other file is saved | 8, `stops.json` not ignored |
| M22 | PR: `clear` removes `stops.json` | 8 |
| M23 | PR: `start` leaves kept stops where they are, or takes every step's | 9 |
| M24 | PR: `start` does not print the open ones | 9 |
| M25 | PR: `drop` takes an answered stop, or one from the record | 9 |
| M26 | PR: a damaged `stops.json` counts as empty | 10 |
| M27 | PR: with one id in both files the kept one wins, or both are listed | 10 |
| M28 | PR: `resume` leaves out `kept stops:`, or prints it only when there is a record | 7, 8 |
| M29 | PR: an open kept stop changes the place to `ask` | 8, `none` |
| M30 | PR: save `stops.json` without the `check-ignore` | 8 |
| M31 | PR: at `verify` and `passed`, do not ask about a parking commit | 12 (d) |
| M32 | PR: the same at `pr` | 12 |
| M33 | PR: the same where what passed is committed | today's check on a parking commit |
| M34 | PR: count built work from the recorded head under a parking commit too | 12 (a) to (c), `verify` |
| M35 | PR: count it from the fork point always | 12, a branch without a parking commit |
| M36 | PR: treat every commit of the branch as a parking commit | today's checks for `pr` |

The instruction files and the README cannot be mutated; they are checked by reading.

### Frozen after round 1, tree 8662fdaaa9b27490724e3d1e6f3f8994c039eb7d

  Totals: 70 generated, 70 run, 66 killed, 4 survived (M39, M42, M46, M47). Two unmutated control copies were green. RC is `scripts/round-cap.sh` with `tests/round-cap.sh`; PR is `scripts/progress.py` with `tests/progress.sh`. Where one line gives several variants, each was run separately.
  M1. RC, accept `--stop` alone, with a made-up message id: killed by "--stop alone"
  M2. RC, drop the check of the ids altogether: killed by "an empty message id", "a space in the message id"
  M3. RC, ignore the exit status of `progress.py answer`: killed by "an unknown stop", "python3 fails"
  M4. RC, do not call `answer`: killed by "the stop has the whole words and both ids"
  M5. RC, call `answer` before the marker check: killed by "with the marker: the stop stays open"
  M6. RC, call `answer` before the check that the cap is reached: killed by "before the cap: the stop stays open"
  M7. RC, skip the marker check in the form with `--stop`: killed by "by message with the dark-mode marker"
  M8. RC, leave out the fifth column; or only its turn: both killed by "the row has the stop and both ids"
  M9. RC, by message, use the branch checked out: killed by "rounds for a parked step"
  M9a. RC, by message, take the first row of the step; or a row of any step: killed by "a second branch of the step", "a stop of a step with no counted round"
  M9b. RC, read the newest commit from `HEAD`, by message only; or in all forms: both killed by "rounds for a parked step"
  M9c. RC, drop `--first-parent`: killed by "taken up, exactly two verifiers run"
  M10. RC, write the row twice; or `<n>` + 1: both killed by "approve 1 allows exactly one more"
  M11. RC, demand `--stop` always: killed by "approve 1 exits 0 and says so"
  M12. RC, the terminal's form settles the open stop: killed by "the progress file is as it was"
  M13. RC, do not test the fourth argument for `--stop`, so unquoted words are read as options: killed by "approval with unquoted words"
  M14. RC, remove both tests before `answer` that `approvals` can be written: killed by "with approvals not writable: the stop stays open"
  M15. RC, work out the script's directory after the `cd` to the top: killed by "from a subdirectory, by a relative path"
  M16. PR, `stop --step` fails with a damaged record; or with no record: both killed by section 7
  M17. PR, allow `stop --step` beside a record of that step: killed by "a stop beside a record of that step"
  M18. PR, `sent` and `answer` look in the record only: killed by sections 5 to 8
  M19. PR, a second answer to a kept stop replaces the first: killed by "on build: a second answer"
  M20. PR, `park` drops all stops; the open ones; or the answered ones: all killed by "both stops are kept"
  M21. PR, `park` removes the record before the kept stops are saved: killed by "the record went"
  M22. PR, `clear` also removes `stops.json`: killed by "clear drops the record's stops and leaves kept ones"
  M23. PR, `start` takes no kept stop; every step whose id begins with the number (07a for 07); empties the kept file; or leaves the moved ones there too: all killed by section 13
  M24. PR, `start` does not print open stops: killed by "it prints the open one"
  M25. PR, `drop` takes an answered stop; removes one from the record; or gives no reason for one in the record: all killed by section 13
  M26. PR, a damaged `stops.json` counts as empty in `resume`; or in `load_kept`: both killed by "damaged kept stops"
  M27. PR, with one id in both files list both; the kept one wins in `answer`; or in `park`: all killed by section 14
  M28. PR, `resume` never prints `kept stops:`; or only with a record: both killed by section 7
  M29. PR, an open kept stop makes the place `ask`: killed by "then no step is in progress, whatever is kept"
  M30. PR, save `stops.json` without `check-ignore`: killed by "park where the kept stops would not be ignored"
  M31. PR, at `verify` and `passed`, do not ask about a parking commit: killed by "parked, only_plan, at verify"
  M32. PR, the same at `pr`: killed by "parked, alone, at pr"
  M33. PR, the same where what passed is committed: killed by "at odds: a parking commit with the tree that passed"
  M34. PR, `base = head` always: killed by "parked, alone, at verify"
  M35. PR, `base = fork` always: killed by "without a parking commit, built work that is committed is not built again"
  M36. PR, `parking()` always true: killed by "verify, nothing built, clean with a commit of its own"
  M37. RC, `words=$3`, line breaks and tabs kept: killed by "the words are kept on one line"
  M38. RC, drop the check that the stop's branch still exists: killed by "a stop whose branch is gone"
  M39. RC, match rounds rows with `"step-$nn"*` in place of `"step-$nn-"*`: survived
  M40. RC, drop the `command -v python3` check: killed by "without python3"
  M41. RC, accept any option name in place of `--turn`: killed by "another option after the message"
  M42. RC, remove only `else [ -w "$dir" ] || die "$unwritten"` (no `approvals` file yet, directory not writable): survived
  M43. PR, `resume` reports damaged kept stops only when there is no record: killed by "damaged kept stops beside a record"
  M44. PR, in `open_stop`, raise "no stop" in place of the record's damage: killed by "with a damaged record: the refusal names the damage"
  M45. PR, in `resume`, raise the damage before the record is loaded: killed by "the record is still printed"
  M46. PR, `drop` does not catch a damaged record, so it refuses: survived
  M47. PR, `start` takes the stops out of `stops.json` and saves that before it saves the record: survived
  M48. PR, `built_then` counted from `head` in place of `base`: killed by "parked work that passed as it is, then committed"
  M49. PR, `resume` prints kept stops without ", kept": killed by "resume lists it as kept"
  M50. PR, `stop_line` always says "not sent": killed by "then as sent"
  M51. RC, the id check allows control characters, still refusing white space and empty: killed by "a control character in it"

## 9. Deviations

- **`COUNT.md` and `agents/verifier.md`** are not in the brief's Build list. The first would be false once the loop
  writes `question_sent`; without the second the verifier could take a routine choice for one nobody approved.
- **`park` replaces `clear` when a step is parked, with or without the new keys.** In a repository without them a terminal stop
  left open is shown again when the step is taken up. Nothing else changes.
- **`round-cap.sh` finds the newest commit with `--first-parent`**, for the hook too. It differs from today only where a parking commit is
  a merge.
- **Taking up a parked step (Q3)** also applies at the terminal, where the skill had no rule for what follows "stop and ask".
- **With `stops_to` set the loop suggests no tier.** `PLAN.md` allows a suggestion only when the operator is present, and each one would
  otherwise be a stop that waits for an answer.
- **An approval by message settles the stop itself**, where at the terminal the loop runs `approve` and `answer`.
- The script does not check that `stops_to` is committed or who sent the message: it cannot see a message. That stays a rule in
  `MESSAGES.md`, and the README names the limit.

## 10. Out of scope

- The trial's check of swapped ids (Q1), and another run of the trial, which is the operator's.
- Starting by message or by the session's agent, `step_ready` (09). A message from `stops_to` that names no stop starts nothing.
- Switching or reviewing dark mode by message, ids for its choices, D21 (10). Step 10 can list a parked step's stop from
  `kept stops`.
- `review_unavailable`, the `review` round and the reminder (11); `publish` stays unwritten.
- Init, `examples/`, the full worked example, what trusting an address means, upgrade notes, the version (12).
- A message at the end of a run that ended for no stop: nothing is sent.
- The rounds from before a step was parked are not in its record when it is taken up again, as since step 07. The hook still
  counts them.

## Orchestrator additions

- **The operator's words and the shell.** The command for an approval, in `SKILL.md` item 4 and
  `MESSAGES.md`, takes the words from a here-document with a quoted delimiter (`read -r -d ''`
  into a variable), because between double quotes a backtick or `$(...)` in a message would run.
  The here-document is not put inside `$(...)`: bash 3.2 reads quotes and parentheses in one
  there. `tests/round-cap.sh` runs both forms as the files give them. No script change.
- **A sent `question_sent` stop holds nothing up**, said once in `SKILL.md` ("Keeping the
  record"), because the loop decided that question itself and need not settle it before going on.
- **A Decisions row for a step that is committed already** (`MESSAGES.md`): it is left for the
  next step's branch, because a change on the committed branch gives `ask`.
- **Small ones:** a line rewrapped in `SKILL.md`, "Where the tier comes from"; the README's
  `unattended_log` row names the kept stops.
- **After verify round 2:** in the README, the round cap needs `python3` for an approval by
  message, and the lines this step left over-long are reflowed; `tests/progress.sh` checks that
  `drop` works beside a damaged record.

## Document claims

### `README.md`

- "What is in it": `/step-loop:step` with `stops_to` set sends each stop by message too.
- "What is in it": `round-cap.sh` records an approval of more rounds, typed or by message.
- "What is in it": `progress.py` keeps the record of the step in progress and the open stops.
- "Per-repository settings": `unattended_log` also holds the kept stops.
- "Per-repository settings": `stops_to` is the address stops go to and answers come from, default none.
- "Per-repository settings": `routine_questions` is `wait` (default) or `proceed`; with `stops_to` set the loop takes the recommended option on a routine question and says so.
- "What the loop guarantees": it asks at the terminal, and with `stops_to` set by message too.
- "What the loop guarantees": the loop sends no message to anyone but the operator in the session, except the messages to `stops_to`.
- "The round cap": a parking commit does not count as a PASS, nor does the merge that brings the integration branch into a parked branch.
- "The round cap": an approval by message needs the id of an open stop and the message's id, is recorded on the branch of that stop's step whatever is checked out (parked steps too), needs `python3` and the stop as the loop recorded it, and settles the stop.
- "The round cap": the script cannot tell whether an approval recorded as typed at the terminal really was; it sees no message and checks neither a sender nor that `stops_to` is committed.
- "Picking up a step": open stops are listed again, a parked step's included, kept in `<unattended_log>stops.json`.
- "Picking up a step": a branch whose newest commit parks it never counts as ready for CI, and nothing under that commit counts as passed.
- "Picking up a step": a parked step is taken up by telling the loop to go on with its branch, or, while its stop is unanswered, by answering that stop by message; the loop merges the integration branch into it, plans again and verifies in full.
- "Picking up a step": the limit "nothing sends or reads messages yet" is removed.
- "Stops and answers by message": everything is off without the keys, the terminal always works, and the YAML example's keys and comments.
- "Stops and answers by message": before setting `stops_to`: allow the tools; `"crossSessionInbound": "accept"` in the user settings where answers come from another session with permission prompts off, else every answer is held; it lets in every other session; the loop does not poll a mailbox.
- "Stops and answers by message": what a stop names; same id when sent again; an unconfirmed send waits at the terminal; an answer names the id and can choose, give rounds or park; more rounds are for a step at the round cap; a park leaves branch and pull request as they are; unclear, wrong address or no open stop settles nothing; in dark mode a stop is sent and not waited for.
- "Stops and answers by message", bringing a parked step back: while its latest stop is unanswered, any answer that lets the step go on, more rounds being the one for a stop at the round cap; dark mode has to be off, and more rounds are refused until it is; after a park by answer, the terminal or setting the row to `todo` on the integration branch, whereupon the next run that comes to the step stops and asks, by message too, and "go on with it" takes it up.
- "Stops and answers by message": routine questions: what is taken, what still waits, the message and the "Decided without waiting" list, an objection before and after the merge, silence is not approval.
- "Stops and answers by message": the trial does not show that a record's two ids stand under the right names, and passes `crossSessionInbound` itself.
- "Stops and answers by message": the operator ran the trial on Claude Code 2.1.358, once on `claude-fable-5-2` and once on `claude-opus-5-6`, all 19 cases passing; it is to be run again before 0.5.0. (Taken from this plan's account of the operator's report.)
- "What has been checked": the trial has passed against a fake model and two real ones, and is to be run again; how the loop sends, waits, takes an answer or takes up a parked step is not checked, and no real messaging tool has been tried.
- "The count": the round cap needs `python3` only to record an approval that came by message.
- "Tests": `progress.sh` covers the kept stops; `round-cap.sh` covers approvals by message with `scripts/progress.py`.

### `skills/step/MESSAGES.md`

- "The keys": one key without the other, or `stops_tool` without `send` or `read`, stops the loop; a session without the tool says so and stops wait at the terminal.
- "An answer": "An answer settles a stop only if".
- "Acting on an answer", more rounds: the command, and why the words go through a here-document.
- "Acting on an answer", a Decisions row: with a step committed already (`pr`), left for the next step's branch.
- "Sending a stop", "After a restart", "Acting on an answer", "Routine questions": new sections; every command in them is one of `scripts/progress.py` or `scripts/round-cap.sh`.

### `skills/step/SKILL.md`

- "This repository's settings": defaults of `stops_to`, `stops_tool`, `routine_questions`; when `MESSAGES.md` is read.
- "Rules that hold for the whole run", nothing is published outward: the one exception.
- "Dispatching the workers": the verifier's `git diff` command while the newest commit is a parking commit.
- "Keeping the record": rows `sent <id>`, `clear`, `park`; `start` may name an open stop; a sent `question_sent` stop holds nothing up; a here-document's delimiter is not a line of the text.
- "For each step", item 4: the command for an approval, and why the words go through a here-document.
- "Picking up a step": `--one`; an open stop of the record comes first; where a parking commit is the newest and the place is not `pr`.
- "For each step": taking up a parked step's branch; item 1 routine questions; item 4 what may be recorded as an approval; item 5 the look for an objection.
- "Step tiers": no tier is suggested where `stops_to` is set.
- "Dark mode", what parks a step: `park` in place of `clear`.

### `skills/step/COUNT.md`

- After the stop reasons: `question_sent` is no longer in the list of what the loop does not write.

### `agents/verifier.md`

- Before the checks: the changes a given `git diff` command shows are part of what is judged, committed and unverified.
- Check 6: "Routine answers" is approved scope.

### Usage text

- `scripts/progress.py` docstring: `stop --step`, `drop`, `park`, `stops.json`.
- `scripts/round-cap.sh` header and usage message: the form by message.
