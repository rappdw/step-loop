# Step 10: Dark mode by message

No Decisions row changes and no patch file. Two questions for the operator (Q1, Q2), each planned as recommended;
neither blocks the build. "Orchestrator additions" holds approved extra scope: the `macos` workflow is red on
`build` because of a test from step 09, and this step mends it.

**What earlier steps left**

| # | Left over | Where |
|---|---|---|
| 1 | README, "Bringing a parked step back", is loose for an expired marker, and "you type" is no longer the only way | here (section 4, README) |
| 2 | `round-cap.sh`'s refusal names only `/step-loop:dark off` | here: the message alone. That an expired marker refuses too stays: it is tested behaviour, and D21 needs it |
| 3 | `start.py` can read a key and check it on `origin`; a comment in it is untrue | here: one function for both keys, and the comment |
| 4 | no test of a front matter that never closes | here, as a new case in `tests/start.sh` (permission under "Orchestrator additions") |
| 5 | "off" may want to list the stops of parked steps | here, as text: the review gives each parked step's open stop with its id |
| 6 | the operator's trial reads `MESSAGES.md` | here: one short section is added; the three sections that the trial tests stay as they are. `tests/acceptance.sh` is not touched |

## Questions for the operator

**Q1. How does a session that has no run going learn what to do with "dark on" or "dark off"?** The brief puts the
rules into `skills/dark/SKILL.md` and `MESSAGES.md`. A session reads those only once a run has begun, and Claude
Code refuses to let an agent load the skill `dark`. A restarted session that gets "dark off" in the morning would
know nothing of it.

- A: a skill of its own, `step-loop:agent-dark`, which nobody types, like `agent-start` from step 09. It holds the
  rules; `MESSAGES.md` points to it. Cost: its description, a few lines, is in every session that has the plugin.
- B: a file beside `skills/step/SKILL.md`, read during a run. No new skill, but between runs a message about dark
  mode does nothing unless the session's own instructions say where that file is.

Recommended: **A**. The goal is a night that starts, ends and is reviewed without the terminal, and most reviews
come after the run has ended. `/step-loop:dark` itself stays typed only, as D13 says. Confidence: medium. Reversing
it: move one file to `skills/step/`, change the pointer in `MESSAGES.md`, and drop one row and a few sentences from
the README.

**Q2. How do reviewed choices reach `PLAN.md` by message?** The typed `off` collects them in a `dark-review-<date>`
pull request and asks before the commit, the push and the merge.

- A: as an answer by message already does (`MESSAGES.md`): a row goes into the next step's commit, and a drafted
  step too, once the operator has approved it.
- B: a `dark-review` pull request by message as well: three more questions a night, and a second way to write rows
  by message.

Recommended: **A**. One rule for all rows that are settled by message, and nothing is committed that the operator
has not answered for. Its cost: until the next step is committed, a kept row still says `DARK` in `PLAN.md`; the
answer is in the decision log. Confidence: high. Reversing it: one paragraph in `skills/agent-dark/SKILL.md` and one
in the README.

## 1. Outcome

With `dark_from_stops_to: true` committed on the integration branch, a message from `stops_to` switches dark mode on
or off through `scripts/dark.py`, and always gets a reply. "Off" is answered with the review of the night. The
operator settles choices one by one by their ids; what is not answered stays unreviewed. A step that is under way
when `until` passes keeps dark mode's rules until it is merged or parked. Without the key everything works as
before, and the `macos` workflow should be green again.

## 2. Findings

Checked on Linux, 2026-12-29, with Claude Code 2.1.358, Python 3.13 and a prototype of the script and the skill in a
scratch directory (now deleted). The CLI was real, the model a scripted stand-in.

**Claude Code**

- The Skill tool refuses `step-loop:dark` ("cannot be used with Skill tool due to disable-model-invocation ... Do
  not replicate this skill's workflow by other means"). So the new skill has to say that it is the way the operator
  allowed.
- With the front matter in section 4 (the line for `progress.py`, of the form that step 09 tried, was added later),
  and `Skill(step-loop:agent-dark)` allowed, in the mode `default`: the skill loads; the command with a
  here-document runs through `Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" *)`; reading `skills/dark/` and
  `skills/step/` works, and the plugin's `README.md` is refused. A backtick in the here-document did not run. In
  `bypassPermissions` nothing is needed.
- `claude plugin validate .` passes with it.

**The script**

- Moving the body of `start.py`'s `allowed` into a function that takes the key left `tests/start.sh` green.
- `progress.py`'s `load`, `save`, `keys`, `need`, `now`, `stamp`, `stdin_text` and `utc` do for the file of requests
  as they are.
- `zoneinfo` (in Python 3.9) knew `Europe/Stockholm`, but on this machine neither `CET` nor `CEST`: such a zone has
  to be refused, with a hint to give the offset. A name like `../../etc/passwd` raises an error too. Without the
  system's time zone data only offsets work.
- **Two aware times with the same `zoneinfo` zone are compared by the clock on the wall.** Convert to UTC before
  comparing.
- A typed `--until HH:MM` is never more than a day away. "With the limits of the typed command" (D16) therefore
  means that a full date is bounded too.
- **A bare "until 07:00" that was sent at 06:50 and is read at 07:10 would mean tomorrow**, almost a whole day of
  dark mode that nobody asked for. So the time counts from when the message was sent, where the tool tells it.
- **A mailbox keeps its messages.** After a restart the session finds last week's "dark on" again. So each request
  has to be used up once, refused ones included: "refused, because dark mode is on already" would otherwise become
  "on" some days later.
- `tests/round-cap.sh` checks for the words `types /step-loop:dark off first`. The new message has to keep them.

**The red `macos` run** (52586404133, on step 09's commit): 19 checks fail, all in `tests/start.sh`, all with
`ready` or `held` expected, and each shows the right reply. The cause is in `read_reply`: `grep -c
'^ready$\|^held$\|^stop$'`. Alternation in a basic expression is GNU's, and BSD grep takes an anchor in the middle
for a plain character. I searched `tests/`, `scripts/`, `skills/`, `hooks/` and `.github/`: it is the only such
pattern. The other `\|` stand in awk, where they are correct. No use of `\+`, `\?`, `\b` or `\w` with grep or sed.

**Not checked from here:** how a session follows the new text, a real messaging tool, whether such a tool gives a
message's time, bash 3.2 and macOS.

## 3. Files

| File | Change |
|---|---|
| `scripts/dark.py` | new: writes and removes the marker for a message, and remembers the requests |
| `scripts/start.py` | the check of a key on `origin` becomes a function; the untrue comment |
| `scripts/round-cap.sh` | the words of one refusal |
| `skills/agent-dark/SKILL.md` | new: the rules for a message about dark mode (Q1) |
| `skills/dark/SKILL.md` | who may change the marker; which log is reviewed; ids |
| `skills/step/MESSAGES.md` | a short section, and one half-sentence |
| `skills/step/SKILL.md` | the key, the marker check, D21, the ids of choices |
| `tests/dark.sh` | new; `tests/run.sh` finds it by itself |
| `tests/start.sh` | the `grep`, and one new case; nothing else |
| `README.md` | as section 4 says |

Nothing to regenerate. Leave `scripts/progress.py`, `scripts/count.py`, `hooks/`, `agents/`, `skills/init/`,
`skills/agent-start/`, `skills/step/COUNT.md`, `examples/`, the other tests and fakes, `PLAN.md` and `STEP-LOOP.md`
alone, and `fp`, `snap` and `narrow` as they are.

## 4. Interfaces

### `scripts/start.py`

`leave(key)` does all that `allowed()` does today for `agent_start`, with the same reasons (`<key> is missing in
...`, `<key> in ... is ..., not true`). It returns `(where, published)`: `STEP-LOOP.md on origin/<branch>`, and the
text of that file. `allowed()` calls it and prints the same line as now. The comment on `GIT_OPTIONAL_LOCKS` says
what is true: git may still refresh the index's stat cache.

### `scripts/dark.py`

    dark.py on  --from <address> --message <id> [--turn <id>] [--sent <time>]
                [--until <time> [--zone <zone>]] [--max-steps <n>]      the operator's words on stdin
    dark.py off --from <address> --message <id> [--turn <id>]           the operator's words on stdin
    dark.py replied <message id>
    dark.py status

Python 3.9, no packages, `sys.dont_write_bytecode` before the imports. Take what there is from `progress.py` and
`start.py`. Set the same `SIGTERM` handler and `errors="backslashreplace"` as `start.py`'s `main`. Write each reply
in one go. The reader goes by its first line:

| First line | Then | Exit |
|---|---|---|
| `on` | `marker:`, `started:`, `until:`, `max_steps:`, `log:` | 0 |
| `off` | `was:` (`on`, `expired`, `unreadable` or `off`), `log:` (what the marker named, or `none`) | 0 |
| `refused` | `why: <reason>` | 1 |
| `handled` | `was: <on or off>, <time>, <result>`, `replied: yes` or `no` | 1 |
| nothing on stdout, the usage or the reason on stderr | wrong arguments; nothing is recorded | 2 |

**Wrong arguments** are the caller's mistake and do not use up a request: an unknown, repeated or incomplete option,
an id that is empty or has white space or a control character, a malformed time, `HH:MM` without `--zone`, `--zone`
without `HH:MM`, a full time without `Z` or an offset, `--max-steps` that is not a whole number from 1, and empty
words. Everything else that does not work is `refused`.

**Order of `on` and `off`:**

1. Go to the top of the repository. Read `<log>dark.json`; damaged: refused. If the message's id or the turn's id is
   there already, as a message's or as a turn's: `handled`, and nothing changes.
2. Add the request, with no result yet, and save. If that fails (the path is not ignored by git, for one): refused,
   and nothing else is done.
3. `leave("dark_from_stops_to")`. Then `stops_to` in that same published text must be exactly `--from`.
4. Do it (below). Save the result, also of a refusal. Print.

**The file of requests**, `{"v": 1, "requests": [...]}`, is checked when read and written with `progress.py`'s
`load` and `save`. Each entry has exactly `kind` (`on` or `off`), `message`, `turn` (or `null`), `words`, `time`,
`result` (text, or `null` until it is known) and `replied` (`true` or `false`). `replied <id>` sets that to `true`;
an unknown id is refused, on stderr with exit 1.

**The marker** has the lines that `skills/dark/SKILL.md` gives, and one more: `message: <id>`. It goes to
`<log>/DARK`. Like `round-cap.sh`, look for a marker also at `<unattended_log>DARK` taken literally, for a setting
without the slash. Any file or link there is a marker. It is **on** if its `until` is in the future, **expired** if
not, and **unreadable** if there is no `until` that can be read. Accept there, and in `--until` and `--sent`,
`2026-02-01T07:00`, with or without seconds, followed by `Z` or `+hh:mm`.

**`on`**

- A marker that is on or unreadable: refused, with its `until`. An expired one is replaced; its log stays.
- `until` comes from `ends(until, zone, sent, start)`, a function without a clock of its own, so that the test can
  give it times. Naive UTC in and out. `base` is `sent`, but never later than `start`, and `start` if there is no
  `sent`:
  - without `--until`: `start` plus 12 hours; refused if `base` plus 12 hours has passed;
  - `HH:MM`: the next such time in `--zone` after `base`; refused if that has passed. `--zone` is `Z`, `UTC`, an
    offset or a name that `zoneinfo` knows;
  - a full time: refused if it has passed, or is more than 24 hours after `start`.
- `max_steps`: the number, or `none`.
- The log is `<log>dark-<started as YYYYMMDD-HHMMZ>.md`, with `-2`, `-3` before `.md` if the name is taken. Its
  heading and content are as step 4 of `on` in `skills/dark/SKILL.md` has them, and the message's id. Never write
  over a log.
- The marker is written last, in one move. Check that git ignores each path before writing it. If the marker cannot
  be written, remove the new log; refused.

**`off`** removes every marker, whatever is in it, a dangling link included. A directory there is refused. Without a
marker it is `off` too, `was: off`, so that a review can be asked for again. It never removes a log.

**`status`** changes nothing, and exits 0: `dark: on`, `expired`, `unreadable` or `off`; the marker's lines; then
for each request with `replied: false` a line `no reply yet: <message id> (<kind>, <time>, <result, or "not
finished">)`.

### `scripts/round-cap.sh`

The marker's refusal ends, on one line, with:

    An operator who is back types /step-loop:dark off first, or sends it where dark_from_stops_to is true; until then, park the step.

### `skills/agent-dark/SKILL.md`

    name: agent-dark
    description: <below>
    user-invocable: false
    allowed-tools:
      - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" *)
      - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume)
      - Read(/${CLAUDE_PLUGIN_ROOT}/skills/step/**)
      - Read(/${CLAUDE_PLUGIN_ROOT}/skills/dark/**)

The description, three sentences at most: acts on a message from the `stops_to` address that asks the step-loop
build loop to switch dark mode on or off, or that answers a choice made in dark mode; works only where the committed
`STEP-LOOP.md` says `dark_from_stops_to: true`; never for a message from anybody else, and never in a subagent.

The body, short, in this order. No exclamation mark may stand before a backtick.

1. **Whose message.** A subagent or a worker of the loop stops here. Read `skills/step/MESSAGES.md` unless you have.
   Its section "An answer" says how to find a message's sender and its own words; the same holds here. From another
   sender: change nothing, send nothing, say so at the terminal only.
2. **The operator's leave** is `dark_from_stops_to`; `scripts/dark.py` checks it. That script is the only way for
   you to change the marker. Never call the skill `dark`, and never run the script without such a message.
3. **What a request is:** own words that clearly ask for dark mode on, with an end and a number of steps if wanted,
   or off. For example `dark on until 07:00 Europe/Stockholm, at most 3 steps`. Not that the operator is away, and
   nothing quoted. If it is unclear, or a time has no zone: one reply that says what is missing and asks for the
   whole request again. Several requests: in the order in which they were sent. While a worker runs they wait until
   it has returned.
4. **The commands**, one block for `on` and one for `off` (the test reads them from here):

       python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" on --from <sender> --message <id> --turn <id> --sent <time> --until <time> --zone <zone> --max-steps <n> <<'WORDS'
       <their words>
       WORDS

       python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" off --from <sender> --message <id> --turn <id> <<'WORDS'
       <their words>
       WORDS

   Leave out every option that the message or the tool does not give. The ids are as in "The record" of
   `MESSAGES.md`. `--until` and `--zone` are as the operator wrote them; do not work out a time yourself. `--sent`
   is the time that the tool in `read` gives. Choose a delimiter that is not a line of the words. Go by the first
   line of the output. After `on` or `off` during a run, record the marker's hash again.
5. **Every request gets one reply**, sent to `stops_to` as "Sending a stop", item 3, says, with the subject
   `[<owner/name>] dark mode: <on, off or not changed>`:
   - `on`: the end in the operator's zone and in UTC, the most steps, that the loop now decides what it would have
     asked, records it and parks what it may not decide, whether a run is going (dark mode starts none), and that a
     stop at which the loop is waiting is now dealt with as "Dark mode" in `skills/step/SKILL.md` says;
   - `off`: the review (item 6);
   - `refused`: the reason, that nothing changed, and that a new message is needed;
   - `handled`: nothing if `replied: yes`. If `no`, the reply that is missing, from `was:` and `dark.py status`;
   - any other output, or none: that it failed, and what `dark.py status` says.

   Once the tool says that it is sent: `dark.py replied <message id>`. If it does not, say so at the terminal;
   `status` lists the request, and you try again when you next look.
6. **The review.** Off holds at the loop's next decision point: a worker finishes, the step goes on, and from then
   on the loop asks. Read `skills/dark/SKILL.md`, step 3 of `off`, for the night in brief: merged, parked, open pull
   requests, why the run ended. Add, for each parked step, the id of its open stop (`progress.py resume` lists it).
   Then every choice that is unreviewed, in this log or an older one, costliest to reverse first: its id, the
   question, the choice, the reason, the confidence and what undoing it touches. Last, how to answer: `<id>: keep`
   or `<id>: change: <what instead>`, and that a choice without an answer stays unreviewed. If nothing is
   unreviewed, say so.
7. **An answer to a choice** holds if the sender is right, its own words name the choice's id and it is clear what
   the operator wants. One message may answer several, each by its id. "Keep all" names none: one reply with the ids
   that are left. A choice that has an answer is settled; a further one does nothing. **Silence is never approval:**
   never record a choice as kept, or write `DECIDED`, without its answer. Record it in that choice's log, under
   `## Review (<date>)`:

       - <id>, message <message id>, turn <turn id>: keep: "<the operator's words>"

   and `change` in place of `keep`. When it is carried out, add what came of it: a row, a step, or nothing more to
   do. An entry without that is still to be carried out, after a restart too.
8. **Carrying it out:**
   - a choice that took a Decisions row: `DECIDED <date>`, with what the operator chose, written as `MESSAGES.md`
     says under "A Decisions row". The log keeps the answer until then;
   - another choice that is kept: nothing;
   - a change to work that is merged: a drafted step, as `MESSAGES.md` says for an objection after the merge: put to
     the operator as a stop, and committed only once approved;
   - a change to a step in progress: as an objection before the merge. To a parked step: its planner gets the answer
     when the step is taken up.
9. **Rows that wait.** With dark mode off, no new step starts while a row that was taken in dark mode has no answer
   (check 6 in `skills/step/SKILL.md`). The review is that stop's message: send no other for it. A run that finds
   such a row at its start sends the review, with nothing switched off.

### `skills/step/MESSAGES.md`

- A section at the end, "Dark mode by message", of ten lines at most: with `dark_from_stops_to: true` (read, like
  `stops_to`, from the committed file), a message from `stops_to` may switch dark mode or answer a choice made in
  it. Call the skill `step-loop:agent-dark` for such a message; it also says what is sent. Look for one when
  something arrives, before the first step and wherever you read the marker. Before the first step call it too if
  `dark.py status` names a request without a reply, or a log has an answer that is not carried out. Without the key,
  no message switches dark mode: one reply says that only the typed command does here.
- "Acting on an answer", last bullet: "Reply to nothing else" gets "but a message about dark mode".
- Nothing in "The operator's consent", "An answer" and "The record" changes.

### `skills/step/SKILL.md`

Replace text rather than add beside it.

1. Introduction: dark mode is turned on with `/step-loop:dark on` "or by message".
2. Settings: `dark_from_stops_to` takes only `true` or `false`; default `false`; without `stops_to` it has no
   effect: say so before the first step.
3. Check 6: a `DARK` row is reviewed with `/step-loop:dark off`, or by message where `dark_from_stops_to` is set.
4. "After every worker returns", the marker: it changed, and you neither saw the operator type `/step-loop:dark` in
   this session nor ran `dark.py` yourself for a message that holds: a worker changed it. The rest stays.
5. Item 5, "Decided in dark mode": each with its id.
6. "Dark mode":
   - Who writes the marker: the skill `dark`, and `scripts/dark.py` for a message, as `agent-dark` says. Otherwise
     the sentence stays, with "not a message saying the operator is away".
   - **"When it is on"** (D21). Say it once: on while the marker exists and `until` is in the future; read at the
     same points as now, and a switch by the operator holds from the next of them. **When `until` passes in the
     middle of a step, that step keeps dark mode's rules until it is merged or parked:** its questions are decided
     or park it, and red CI gets its one fix attempt. Then the run ends. It is such a step if it was started before
     `until`, which after a restart the record's `started` shows. With `max_steps` steps started, start no other. If
     the marker is removed, dark mode is off at the next point, in the middle of such a step too.
   - The heading of a choice in the log: `## <id>: step <NN>, <short question>`. The id is
     `<NN>-dark-<UTC time, as 20260131T230000Z>`, one second later if it is taken. It must not look like a stop's.
   - "When the run ends": the marker stays until the operator switches dark mode off.
   - Read the rest of the section and items 1 to 6 for any line that says another thing about a question or red CI
     after `until`.

### `skills/dark/SKILL.md`

- "Only the operator starts this skill, by typing it" stays. Nothing changes the marker except this skill and, where
  `dark_from_stops_to` is `true`, `scripts/dark.py` for a message from `stops_to` (the skill `agent-dark`).
- The marker's lines: `message: <id>` is there if a message switched it on. `<log>dark.json` holds the requests that
  came by message; leave it alone.
- `on`, "it picks the marker up at its next decision point", `status`, and steps 1 and 3 to 5 of `off` stay as they
  are.
- `off`, step 2: without a marker, the newest log with a choice that no "Review" section settles. **A review by
  message may have settled only some**, so "no Review section" is no longer the test. In a log from before the ids,
  a "Review" section settles all. Step 4 leaves out what is settled. Step 6 also carries what a message settled and
  nobody carried out yet.

### `README.md`

- **Top and "Install":** three skills are typed. Two are for Claude alone: `agent-start` and `agent-dark`.
- **"What is in it":** rows for `step-loop:agent-dark` and `scripts/dark.py`. **Settings:** a row for
  `dark_from_stops_to`, and `unattended_log` also holds the requests.
- **"The round cap":** the marker's refusal names both ways to switch dark mode off.
- **"Dark mode":** D21 in one sentence. "Only the operator can start `/step-loop:dark`" stays, followed by the
  exception. A subsection **"By message"**: the key and that it counts as pushed to `origin`'s integration branch,
  as `agent_start` does; what to write, with a zone; the reply; the limits (12 hours by default, at most a day, a
  marker in force refuses); that each message works once, and a refused one has to be sent anew; that a time without
  a date counts from when the message was sent if the tool tells that, else from when it is read, so that a date is
  the surest; how the review is answered, by id; that no answer is no approval, and an unreviewed row keeps the next
  step from starting; where the answers end up (Q2); that `off` works at the loop's next decision point; that "dark
  on" starts no run, for which see `agent_start`; the permission `Skill(step-loop:agent-dark)` where prompts are on;
  and the limit that the script believes the sender and ids it is given: it stops a mistake, not an agent with a
  shell that is set on it.
- **"Bringing a parked step back"** (leftover 1): dark mode has to be over. Once `until` has passed, an ordinary
  answer brings the step back; more rounds are refused until the marker is gone, so switch dark mode off first,
  typed or by message.
- **"The count":** `dark.py` needs `python3`, and is to be allowed where the key is set.
- **"Stops and answers by message":** the trial was run before "Dark mode by message" was added too.
- **"What has been checked":** what the probe in section 7 shows, and under "Not checked" that no dark night by
  message has been tried live. **"Tests":** a line for `tests/dark.sh`.

## 5. Behaviour and edge cases

- **"Committed" means `origin`'s integration branch**, as for `agent_start`. A local edit, a local commit or another
  branch's version refuses. The checked-out branch may be a step's.
- `off` needs the key and the sender too. If `origin` cannot be reached it is refused, and the reply says so; the
  limits of the night still hold.
- A request is recorded before it is acted on. If the session dies in between, the message is `handled` with no
  result: the loop replies with what `status` shows and does not do it again.
- One message can have two ids. Looked up in the mailbox first and delivered as a turn later, it is still one
  request.
- An old "off" that is read after a newer "on" switches dark mode off. That is the safe side, so there is no check
  of its age.
- While dark mode is on, `on` never replaces the marker: off, with its review, comes first.
- A message that answers a stop and asks for dark mode is two things. Each follows its own rule.
- An answer to a choice may come while dark mode is still on, since the pull request shows the id. It holds. More
  rounds are still refused then.
- The ids of choices do not contain a stop's id, so that an answer to one cannot be taken for an answer to the
  other.
- **Off means unchanged:** without the key the skills call neither the script nor `agent-dark`.

## 6. Tests

`tests/dark.sh`: bash 3.2, git real, `origin` a bare repository in the test's temp directory, set up and isolated as
in `tests/start.sh`. No model, no network. The commands for `on` and `off` are **read from
`skills/agent-dark/SKILL.md`**, with their placeholders filled in, at least once each; other cases may call the
script directly. Times for whole runs come from Python, never from `date -d` or `date -v`. A run near midnight or at
the turn of a minute must not fail. A refusal is exit 1, `refused`, the expected words, and no marker. **Portable
patterns only:** no `\|`, `\+`, `\?` or `\b` in a basic expression; use `grep -E` or several `-e`.

| Criterion | Checks | Against |
|---|---|---|
| The marker is written only if the key is `true` as committed | T1, T2 | real script and git; `origin` is a local stand-in |
| Same `until`, default and `max_steps`; a time that has passed; a marker in force | T3, T4, T5 | real |
| Own: `off` removes the marker | T6 | real |
| Own: a request works once, and one without a reply is listed | T7 | real; the message ids are made up |
| Own: the paths are ignored, and nothing is half done | T8 | real |
| Own: the skill's commands work and nothing in the words runs | T9 | the text of the skill, run with bash |
| Own: `agent_start` works as before; a front matter that never closes | `tests/start.sh` | real |
| Own: `tests/start.sh` passes on macOS | the `macos` workflow, after the merge | real; not provable here |
| *(reading)* every request gets a reply | `agent-dark` 3, 5 | reading |
| *(reading)* the review, ids, one without an answer stays unreviewed | `agent-dark` 6, 7, 9; the ids in `SKILL.md`; `off` step 2 in `skills/dark/` | reading |
| *(reading)* a change to merged work is a drafted step, approved before the commit | `agent-dark` 8, and "Routine questions" in `MESSAGES.md` | reading |
| *(reading)* off holds at the next decision point | `agent-dark` 6, "When it is on" | reading |
| *(reading)* D21; no two answers on a question or red CI after `until` | "Dark mode" in `SKILL.md`, all of it | reading |
| *(reading)* a changed marker | "After every worker returns" | reading |

- **T1 on:** marker and log have every line of section 4, the marker names the log, the log names the branch's
  commit; `git status` and `HEAD` are as before; also from a step's branch whose own file lacks the key. With the
  marker there, `round-cap.sh approve` refuses.
- **T2 refused, no marker:** the key missing, `false`, `"true"`, an uncommitted edit, a commit that is not pushed,
  another branch's version; no `stops_to`; `--from` another address, or the right one in other case; `origin` gone.
- **T3 `ends`,** called from Python with fixed times: the default; `HH:MM` later the same day and on the next; the
  very minute of `start` (the next day); an offset; a zone name in summer time and across a change of it; `sent`
  before and `start` after the time: refused; no `--until` and sent 13 hours ago: refused, 11 hours: 12 hours from
  `start`; `sent` in the future counts as `start`; a full time that has passed, one 25 hours away: refused; an
  unknown zone: refused. If the machine has no time zone data, the cases with a zone name say so and are left out.
- **T4 whole runs:** default end 12 hours after `started`, to the second; a full time that has passed; `max_steps` 3
  and `none`; every wrong argument in section 4: exit 2, nothing on stdout, no `dark.json`.
- **T5 a marker there:** on: refused, the marker byte for byte the same; expired: replaced, the old log untouched;
  without `until`, a dangling link and a directory: refused; the literal place for `unattended_log: plain`, on:
  refused. Two nights in the same minute have two logs.
- **T6 off:** on, expired, unreadable, a dangling link and the literal place: gone, with `was:` and `log:`; no
  marker: `off`, `was: off`; without the key, or from another sender: refused, and the marker stays. The log is
  never touched.
- **T7 once:** the same id again; the turn's id given as the message's; the message's id as a turn's: `handled`,
  nothing changes, also after a refusal and after `off`. `status` lists each request until `replied`; an unknown id
  is refused. An entry with `result: null`, put there by hand, is `handled` and listed as not finished.
- **T8 files:** `unattended_log` not ignored: refused, and nothing written. A damaged `dark.json`: refused for `on`
  and `off`, file unchanged. Where the marker cannot be written: refused, no new log left.
- **T9 the skill's commands:** words with a backtick, `$(...)`, both quotes and a second line reach `dark.json`
  whole, and no file appears.

`tests/start.sh`: the changes under "Orchestrator additions".

## 7. Verification

    bash tests/dark.sh
    bash tests/start.sh
    bash tests/round-cap.sh
    claude plugin validate .
    bash tests/run.sh          # the gate

`git diff` shows no change in `fp`, `snap` and `narrow`, and in `tests/start.sh` only the two changes named below.
No `\|` in a basic expression in `tests/`: `grep -rnF '\|' tests` lists awk patterns alone.

A stand-in for BSD grep, for the fix: put a `grep` first on `PATH` that exits 2 if it is called without `-E` or `-F`
and an argument has `\|` in it, and else runs the real one. With it, `tests/start.sh` fails before the fix and
passes after it.

**The probe** (implementer, for the README; the verifier may repeat it), as in section 7 of
`steps/09-agent-start.md`: `claude -p` with the fake model from `tests/fakes/model.py` given a fixed list of calls,
in a throwaway repository with a local `origin`. The calls: Skill `step-loop:dark` (refused), Skill
`step-loop:agent-dark` (loads), its two commands, a Read of `skills/dark/SKILL.md` and `skills/step/MESSAGES.md`. In
`default` with `--allowedTools 'Skill(step-loop:agent-dark)'`, and in `bypassPermissions`. Never in this checkout:
it writes a marker.

Unverified: how a session follows the text, any real messaging tool, and macOS until its workflow has run on
`build`.

## 8. Mutations

Each on a copy. The check is in `tests/dark.sh` unless another file is named; the file changed is `scripts/dark.py`
unless named.

- **M1** the key is not checked: T2. **M2** it is read from the working tree or `HEAD` in place of `origin`'s: T2
  (uncommitted, not pushed, other branch).
- **M3** `--from` is not compared with `stops_to`, or without regard to case: T2.
- **M4** the default is 24 hours: T3, T4. **M5** a full time that has passed is accepted: T3, T4. **M6** no bound of
  24 hours on a full time: T3.
- **M7** `HH:MM` counts from `start` although `sent` is given: T3. **M8** the zone is ignored, or the two times are
  compared by the clock on the wall: T3.
- **M9** an old request without `--until` is accepted: T3. **M10** `max_steps` is left out or always `none`: T4.
- **M11** a marker in force is replaced: T5. **M12** an unreadable one counts as expired: T5. **M13** an expired one
  refuses: T5. **M14** the literal place is not looked at: T5, T6.
- **M15** a log is written over: T5. **M16** `off` leaves an expired or dangling marker: T6. **M17** `off` works
  without the key: T6. **M18** `off` removes the log: T6.
- **M19** a used id works again; **M20** only messages' ids are compared, not turns': T7. **M21** a refusal is not
  recorded: T7. **M22** `status` leaves out a request without a reply, or `replied` changes nothing: T7.
- **M23** the check that git ignores the path is left out: T8. **M24** a damaged file is taken for an empty one: T8.
- **M25** wrong arguments are recorded, or `HH:MM` without a zone is taken as UTC: T4.
- **M26** in `skills/agent-dark/SKILL.md` the delimiter loses its quotes: T9.
- **M27** `scripts/start.py`, `leave` always looks for `agent_start`: T1 or T2. **M28** a front matter that never
  closes is accepted, as if it ended with the file: `tests/start.sh`, the new case.
- **M29** `scripts/start.py`, the reply has a second first line (print `ready` twice): `tests/start.sh`, T6. It
  shows that the mended count still counts.

Instruction text has no other mutations: it is verified by reading.

### Frozen after round 1, tree cc85158ed145ccecc156255ebf21e9fe2b2fe014

  82 mutants generated, 82 run, 74 killed, 8 survived, 0 equivalent. Each was made on a copy and run with `bash tests/dark.sh` unless another test is named. The file is `scripts/dark.py` unless another is named.
  M1. `request`: replace `leave(KEY)` with a plain read of `origin/build:STEP-LOOP.md`, key not checked: killed by T2
  M2a. `scripts/start.py`, `leave`: read the key from `committed` (HEAD) instead of `published`: killed by T1, T2
  M2b. `scripts/start.py`, `leave`: drop the uncommitted-changes check and read the key from the working tree's file: killed by T1, T2
  M3a. the comparison of `--from` with `stops_to` becomes `if False`: killed by T2
  M3b. that comparison ignores case: killed by T2 (`OP@...`)
  M4. `HOURS` is 24 hours: killed by T3, T4
  M5. a full time that has passed is accepted: killed by T3, T4
  M6. no bound of 24 hours on a full time: killed by T3
  M7. `base = start`, `sent` ignored: killed by T3, T4
  M8a. the zone is always UTC: killed by T3
  M8b. candidate times are compared by the clock on the wall in the zone: killed by T3 (second of an hour shown twice)
  M9. an old request without `--until` is accepted: killed by T3, T4
  M10. `max_steps` is always `none`: killed by T9, T4
  M11. a marker that is on does not refuse: killed by T5
  M12. `read_marker`'s starting state is `expired` instead of `unreadable`: killed by T5
  M13. an expired marker refuses: killed by T5
  M14. `markers` leaves out the literal place: killed by T5, T6
  M15. the log is opened with `wb` instead of `xb`: killed by T5
  M16a. `off` leaves an expired marker: killed by T6
  M16b. `markers` uses `exists` instead of `lexists`: killed by T5, T6 (dangling link)
  M17. `off` works without the key: killed by T6
  M18. `off` removes the log too: killed by T5, T6
  M19. a used id is not recognised: killed by T7
  M20a. the new ids are compared with recorded message ids only: killed by T7
  M20b. the new request's turn id is not looked up: killed by T7
  M21. a refused request is taken out of the file again: killed by T2, T7
  M22a. `status` lists no request: killed by T7
  M22b. `replied` changes nothing: killed by T7
  M23. `ignored()` never refuses: killed by T8
  M24. a damaged `dark.json` is taken for an empty one: killed by T8
  M25a. wrong arguments write a `dark.json`: killed by T4
  M25b. `HH:MM` without `--zone` is taken as UTC: killed by T4
  M26. `skills/agent-dark/SKILL.md`: the delimiter of the `on` command loses its quotes: killed by T9
  M27. `scripts/start.py`: `leave` always looks for `agent_start`: killed by T9, T1, T2
  M28. `scripts/start.py`: a front matter that never closes is accepted as if it ended with the file: killed by `tests/start.sh` T3
  M29. `scripts/start.py`: `reply` prints its first line twice: killed by `tests/start.sh` T6
  M30. `request`: remove the first `save(path, data, validate)`, so a request is recorded only after it is carried out: survived
  M31. the marker has no `message:` line: killed by T1, T5, T7
  M32. the new log is not removed when the marker cannot be written: killed by T8
  M33. an expired marker at the literal place is not removed by `on`: killed by T5
  M34. the result is not put into the request's entry: killed by T2, T7
  M35. `off` does not check for a directory: killed by T6
  M36. `strongest` has its order turned round: killed by T6 (both places)
  M37. `read_marker`: `if found:` instead of `if len(found) == 1:`, so a marker with two `until:` lines is readable: survived
  M38. a readable marker always counts as on: killed by T5
  M39. `ends` tries fold 0 only: killed by T3
  M40. `base = sent`, also when that is later than `start`: killed by T3
  M41. `switch_on`: remove `ignored(neighbour)`: killed by T8
  M42. `switch_on`: remove `ignored(marker)`: survived
  M43. `switch_on`: remove `ignored(record)`: killed by T8
  M44. `sys.dont_write_bytecode = False`: killed by the `__pycache__` check
  M45. `scripts/start.py`: `leave` returns HEAD's text instead of the published one: killed by T1
  M46. an empty `stops_to` is not refused as missing: killed by T2
  M47. a refusal exits 0: killed by T2
  M48. a repeated option is accepted: killed by T4
  M49. `HH:MM` that has passed is accepted: killed by T3
  M50. the log does not name the message: killed by T1
  M51. the log names HEAD instead of the integration branch's commit: killed by T1
  M52. `scripts/round-cap.sh`: remove ", or sends it where dark_from_stops_to is true": killed by T1
  M53. `skills/agent-dark/SKILL.md`: the `off` command loses `--from <sender>`: killed by T9
  M54. `skills/agent-dark/SKILL.md`: the `on` command loses `--zone <zone>`: killed by T9
  M55. `status` leaves out the marker's lines: killed by T7
  M56. the marker always says `max_steps: none`: killed by T9, T4
  M57. `main`: replace `stream.reconfigure(errors="backslashreplace")` with `pass`: survived
  M58. `main`: replace the `signal.signal(signal.SIGTERM, ...)` line with `pass`: survived
  M59. `read_marker`: remove the `S_ISREG` check, so a pipe is opened: survived
  M60. `replied` marks every request, whatever the id: killed by T7
  M61. `ends` tries only the day of `base`: killed by T3 (its Python part dies, so too few `ok` lines)
  M62. exactly 24 hours away is refused: killed by T3
  M63. only the first line of the words is kept: killed by T9
  M64. `status` does not show a request's result: killed by T7
  M65. `handled` always says `replied: yes`: killed by T7
  M66. `DARK.tmp` is left behind when the marker cannot be written: survived
  M67. the reply to `on` names `DARK.tmp` as the marker: killed by T1
  M68. `--zone` without `HH:MM` is accepted: killed by T4
  M69. an unknown zone is taken as UTC: killed by T3
  M70. the turn's id is not recorded: killed by T7
  M71. the sign of a negative offset is ignored: killed by T3
  M72. `--max-steps 0` is accepted: killed by T4
  M73. ids are not checked: killed by T4
  M74. empty words are accepted: killed by T4
  M75. `status` removes an expired marker: survived

## 9. Deviations

- A new skill, `agent-dark`, which the brief does not name (Q1), and with it the text that the brief puts into the
  file from step 06. That file gets the pointer.
- Rows and drafted steps go into the next step's commit, not into a `dark-review` pull request (Q2).
- `scripts/start.py`, `scripts/round-cap.sh` and `tests/start.sh` are not in the brief's Build list: leftovers 2 to
  4 and the additions below.
- "Committed" is stricter than the brief's words: pushed to `origin`'s integration branch, as in step 09.
- The heading of a choice in the decision log changes in every repository: its id in place of the bare time. The log
  is gitignored, and the id has the time in it. Two headings for one log would be more text for no gain.
- "A step under way when `until` passes" (D21) is read as one that was started before `until`, so that a restarted
  session can tell.

## 10. Out of scope

- The review from outside, and what a failed one does in dark mode: step 11.
- The key in init, in `examples/` and in the upgrade notes, and the lines in `skills/init/SKILL.md` that name only
  the typed command: step 12.
- A message when a run ends by itself, and one that asks for dark mode's state.
- A new case in the operator's trial (`tests/acceptance.sh`).
- Replacing a marker in force by message, and reviewing at the terminal by any other way than now.

## Orchestrator additions

Approved scope beside the brief. It is also the named permission to edit the existing test `tests/start.sh`, for
these two changes only:

1. `read_reply` counts first lines with a pattern that BSD grep can read: `grep -cE '^(ready|held|stop)$'`. The
   check stays as strict: exactly one such line per reply.
2. A new case in T3: a `STEP-LOOP.md` that begins with `---`, has `integration_branch: build` and `agent_start:
   true`, and never closes the front matter: denied, "no front matter".

No other test or script has the fault of item 1 (section 2). The tests of this step keep to portable patterns.
Whether macOS is green shows only after the merge to `build`; give that run's result in the step's report.

## Document claims

**README.md**

- Top note: with `agent_start` it can start a run through another skill; with `dark_from_stops_to`, switch dark mode for a message.
- Install: two skills are for Claude alone; `agent-dark` acts on messages about dark mode and switches it only with `dark_from_stops_to: true`.
- What is in it: rows for `step-loop:agent-dark` and `scripts/dark.py`.
- Per-repository settings: `unattended_log` also holds the requests that came by message; row for `dark_from_stops_to` (default `false`, no effect without `stops_to`).
- What the loop guarantees: a `DARK` or `ASSUMED` row answered by message, waiting in the decision log, holds no step up.
- The round cap: with the marker, switch dark mode off first, typed or by message where `dark_from_stops_to` is `true`.
- Dark mode: each choice is logged under an id of its own.
- Dark mode: a step in the middle when the end time passes keeps the rules until merged or parked, then the run ends.
- Dark mode: the typed `off` takes each decision that has no review yet; its pull request also carries what was settled by message and not carried out.
- Dark mode: only the operator starts `/step-loop:dark`; the one exception to "agents may not touch the marker" is the script for a message from `stops_to`.
- Dark mode > By message: every sentence of the subsection (new).
- Stops and answers by message, "What goes out": a message about dark mode goes by its own rules.
- Stops and answers by message, "Bringing a parked step back": dark mode has to be over; after its end time an ordinary answer brings the step back; more rounds are refused while the marker is there.
- Stops and answers by message, last paragraph: the trial ran before the section on dark mode by message was added too.
- The count: `dark.py` needs `python3`, and is to be allowed where `dark_from_stops_to` is `true`.
- What has been checked: the paragraph and list on `step-loop:agent-dark`; under "Not checked", no dark night by message.
- Tests: the line for `tests/dark.sh`.

**skills/agent-dark/SKILL.md** (new): the description and items 1 to 9.

**skills/step/MESSAGES.md**

- Acting on an answer, last item: reply to nothing else but a message about dark mode.
- Dark mode by message (new section).

**skills/step/SKILL.md**

- Introduction: dark mode is turned on by the command or by message.
- This repository's settings: `dark_from_stops_to` takes `true` or `false`, default `false`, no effect without `stops_to`.
- Before the first step, item 6: review by message; a row of either mark answered by message in a decision log holds nothing up.
- After every worker returns, "The dark-mode marker": a change by `dark.py` for a message is not a worker's.
- For each step, item 5: "Decided in dark mode" lists each choice's id.
- Dark mode: who writes the marker; "When it is on"; the id and heading of a choice; ids in the plan; when the marker goes.

**skills/dark/SKILL.md**

- Introduction: who may create, edit or remove the marker.
- Where dark mode lives: the `message:` line and `<log>dark.json`.
- `off`, items 2, 4, 5 and 6: which log, what is left out, ids in the review, what a message settled.

**scripts/dark.py**, **scripts/start.py**: docstrings and comments, as in the code.
