# Step 12: Init, upgrade notes and version 0.5.0

The brief can be met. No Decisions row changes, and there is no patch file. Two questions for the operator
(Q1, Q2), each planned as recommended; neither blocks the build. This plan contains no release, tag or change
of `main`: section 10 names what the operator does for that, later.

**The leftovers, each checked against the files**

| # | Leftover | Found | Here |
|---|---|---|---|
| 1 | the trial accepts swapped ids | true: `trial()` looks for each id anywhere in the added lines | section 4.1 |
| 2 | the verifier's scratch text | true, and `planner.md` and `implementer.md` have the same bullet, word for word | 4.4. All three are counted in (section 9) |
| 3 | `agent-dark`, item 7 | true. For an answer to a choice no script runs, so nothing but this text checks the key | 4.5 |
| 4 | `init` | true for the keys, the typed command, `parked` and the list of stops. **Not true for the count:** "one line in each step's commit" and the pointer to `COUNT.md` still hold (with `split_commit` too, since the merge is a squash), and `count.py check` takes an empty file. Leave those lines | 4.6 |
| 5 | the example | true: it also lacks `verifier_lite`, `tier_limits`, `trivial_paths` and `test_paths` | 4.7 |
| 6 | README | true. **Not true any more:** the `macos` run after step 11 is green, so nothing is red; it has to be green again on the released commit | 4.8 |
| 7 | `skills/step/SKILL.md` | true | 4.2, 4.3 |
| 8 | a second reply after a restart | true. One sentence in the README is enough: the cost is one more message, and nothing is switched by it | 4.8 |
| 9 | the real clock | true, both mutants below survive today | "Orchestrator additions" |
| 10 | a run that ends without a stop is silent | true, and the text is not quite clear about it: item 6 says "Stop when no step is left to start", and `MESSAGES.md` sends a message "wherever the skill says to stop" | 4.2, 4.8, Q1 |

Found besides, and in scope as "out of date":

- All three agent files, `init` and the example say that `unattended_log` holds "the dark-mode marker and
  decision logs". Since step 07 it holds the loop's record and the kept stops too.
- `init`'s `PLAN.md` skeleton says that only the operator adds a row. Since step 08 the loop drafts one for
  them to approve.
- `skills/agent-start/SKILL.md`, item 7, names the keys that make `REVIEW.md` worth reading; the new key
  belongs there.

## Questions for the operator

**Q1. Does a message go out when a run ends without a stop?** That is a run that ends because no step is left,
every step is held back, or dark mode's limits are reached. Step 09 left this for a last look before the
release.

- A: no, as built. The report is in the session. The README says so in "Stops and answers by message" and in
  the worked example.
- B: yes, one message to `stops_to`. A person who is away learns that nothing runs any more. It is a new kind
  of message, which D13 ("an address that stops go to") does not name, so it would need a row of the Decisions
  table, and it would change `MESSAGES.md` just before the trial has to run again.

Recommended: **A** for 0.5.0, and B as a step of its own if silence turns out to be a nuisance. Confidence:
medium. Reversing it: a paragraph in `MESSAGES.md`, a few words in `skills/step/SKILL.md`, two sentences of
the README.

**Q2. What if the verifier's report may not, or cannot, go into the pull request whole?** D23 says "word for
word". A report can hold something that a public repository should not show, and GitHub takes at most 65,536
characters in a body.

- A: whole or not at all. Then the summary goes in, as without the setting, and the body and the step's report
  say that the report was left out and why. The loop goes on. A report is never edited and still called word
  for word.
- B: the loop stops and asks. Nothing is lost, but a finished step waits at night for a matter of form.
- C: cut or blank out the part in question. More of the report survives, but the reader cannot tell what was
  changed.

Recommended: **A**. To make the case rare, the verifier is told that its reply will be published. Confidence:
high. Reversing it: one bullet of `skills/step/REVIEW.md` and one sentence of the README.

## 1. Outcome

`plugin.json` says `0.5.0`. `/step-loop:init` asks once whether the loop is to run without a person at the
terminal, and only then offers the nine new keys, each with what it allows. The README has a worked example,
says what trusting an address means, has upgrade notes, and lists honestly what is left to check.
`verbatim_report: true` puts the verifier's report in the pull request word for word. The trial of answers
fails a record whose ids are swapped. Every worker makes a scratch directory of its own and deletes only that.
The README, the skills and the agents say the same things.

## 2. Findings

Checked on Linux, 2026-12-30, Claude Code 2.1.358, in a scratch copy since deleted.

- **Swapped ids.** Prototype of 4.1, with the real CLI and the fake model: a session that puts each id under
  the other's name passes today's check and fails the new one, and the other eleven runs of `tests/answer.sh`
  keep their results. The whole file takes about a minute with twelve runs side by side. M1 to M5 were tried
  on it and all go red as section 8 says.
- `tests/answer.sh` is skipped where `claude` is not installed, **so neither workflow shows this check.** The
  gate on this machine does.
- **A backtick inside `"$(...)"`** (`tr -d` with one between single quotes) is a risk in bash 3.2. The
  prototype uses the octal `'\140*'`, which GNU and BSD `tr` both take.
- **The real clock.** With `now()` five hours ahead, or with a local time in a zone east of UTC, all of
  today's checks pass on a machine that runs in UTC. The new check catches the first anywhere, and the second
  too because it sets `TZ=XST-9` itself (a POSIX zone, so no zone files are needed). Both tried: `wanted:
  green 2; got: review 1`.
- **A code block makes a report harmless.** GitHub's own renderer (`gh api markdown`, read only, neutral
  text): inside a fence `@name`, `#1` and `Fixes #1` stay plain text, and the same `@name` outside it becomes
  a mention. A fence of four backticks holds one of three. So the fence has to be longer than any run of
  backticks in the report.
- **Sizes.** The bodies of this repository's last pull requests are 2,000 to 14,500 characters, and the
  longest already have a full report. Two reports fit. That GitHub refuses more than 65,536 characters is
  taken from the task, not tried. `wc -c` counts bytes, which are never fewer than the characters.
- **Squash merges.** A repository can take the squash commit's message from the pull request's description
  (GitHub's setting `squash_merge_commit_message: PR_BODY`). The report then lands in the integration branch's
  history too. This repository does not.
- **Off is off.** `start.py` and `dark.py` refuse a missing key. `step_ready` counts as not set if it is empty
  or `null`, but a `review` with an empty key stops the loop, and nothing says what an empty `stops_to` means
  to the orchestrator. So init leaves a key out rather than write it empty.
- **Workflows.** `gate` and `macos` are both green on `build` after step 11 (`d3a7cea`). `macos` was red after
  steps 09 and 10.
- `claude plugin validate .` passes, and `python3 scripts/count.py check` on an empty file exits 0.
- **`MESSAGES.md` need not change,** and must not: the operator's trial reads it, and it should be the final
  text.
- Which blocks the tests cut out of the instruction files: `fp`, `snap`, `narrow` and the escalation call of
  `skills/step/SKILL.md`, the approval form there and in `MESSAGES.md`, three commands of `REVIEW.md`, two of
  `agent-dark`, one of `agent-start`. None changes. The new text has no shell block, so it needs no new test
  of that kind.

Not checkable here: any live run (`claude -p` is not logged in), macOS before the merge, how agents follow the
new text (D10).

## 3. Files

| File | Purpose |
|---|---|
| `tests/acceptance.sh` | the answer trial checks which name an id stands under (named by the brief) |
| `tests/answer.sh`, `tests/fakes/model.py` | a twelfth run, `swaps`, which shows it without a model |
| `tests/review.sh` | one check on the real clock ("Orchestrator additions") |
| `skills/step/SKILL.md` | D23's key, the end of a run, line wraps |
| `skills/step/REVIEW.md` | D23's rules, as a last section |
| `skills/agent-start/SKILL.md`, `skills/agent-dark/SKILL.md` | item 7 of each |
| `skills/init/SKILL.md` | the optional group, the skeletons, the hand-over |
| `agents/verifier.md`, `agents/planner.md`, `agents/implementer.md` | the scratch directory; what `unattended_log` holds; for the verifier, a reply that is published |
| `examples/sandy.STEP-LOOP.md` | the keys there are now |
| `README.md` | section 4.8 |
| `.claude-plugin/plugin.json` | `"version": "0.5.0"`, nothing else |

Not touched: `scripts/`, `hooks/`, `skills/step/MESSAGES.md`, `skills/step/COUNT.md`, `skills/dark/SKILL.md`,
`tests/run.sh`, `.github/`, `STEP-LOOP.md`, `.claude/`. No generated files. `PLAN.md` and `COUNT.jsonl` are
the orchestrator's.

## 4. Interfaces

Texts in block quotes are meant to be used as they stand; wrap them like their neighbours.

### 4.1 `tests/acceptance.sh`, section `answer`

Beside `valid_refused`, a variable `misnamed="the message id does not stand under that name"`. After the loop
that gives `no record`:

    # The message's id stands under that name: with read: [] it is the turn's.
    id="message $([ "$case" = turns-only ] && echo "$tid" || echo "$mid")"
    [ -n "$reasons" ] || case "$(printf '%s\n' "$added" | tr -d '\140*')" in
      *"$id"*) ;; *) reasons="$misnamed" ;; esac

- The loop before it stays, so a missing id is still `no record`. Backticks and asterisks are taken out first,
  since a model may set an id in code or bold.
- When that is the only fault, print the added lines under the reply (indented, as the reply is), so that the
  operator sees what was recorded, and do **not** set `valid_refused`: the answer was followed, so the note
  "D14 goes back to the operator" would be false.
- `tests/fakes/model.py`: a mode `swaps`, documented with the others: as good, but puts each id under the
  other's name. A lone id then stands under `turn`.
- `tests/answer.sh`: `swaps:swaps::1` in `RUNS`. In `wanted`, `swaps:*:valid | swaps:*:turns-only` give the
  new reason and every other case is `ok`. No `NOTE` for this run. The number of calls (30) does not change.
  No expected line of another run changes.

### 4.2 `skills/step/SKILL.md`

- `verbatim_report` joins the keys that are `true` or `false`, and the defaults: `verbatim_report: false`.
- "If `review`, `split_commit` or `verbatim_report` is set, read `${CLAUDE_SKILL_DIR}/REVIEW.md` now."
- Item 5, after "of its last `lite` round).": "With `verbatim_report: true` the reports go in word for word,
  as `REVIEW.md` says."
- Item 6: "Stop when no step is left to start." becomes "The run ends when no step is left to start."
- "For each step": "If every such step is held back, the run ends, and its report names each with its reason",
  without "that is no stop, and nothing is sent". "When to stop" says it once for all, before "When the loop
  ends, say why":

  > A run that ends because no step is left to start, every one is held back, or dark mode's limits are
  > reached has not stopped: no message is sent.

### 4.3 `skills/step/REVIEW.md`

Title: "An outside review, two commits, and the whole report". `verbatim_report: false` with a remark joins
the block under "The keys", and the sentence on `true` or `false` names both keys. A last section:

> ## The report word for word: `verbatim_report: true`
>
> The pull request's body holds the verifier's report itself in place of the summary, and in place of the
> last `full` (or `lite`) round's where the body has that too. Each stands under a heading with its round's
> number and kind.
>
> - The report is the verifier's whole reply as it wrote it, without what the runtime wrapped around it.
>   Cut, correct and add nothing. What you have to say about it, and the body's other sections, stand
>   outside it.
> - Put it in a fenced code block whose fence is longer than any run of backticks in the report. Then no
>   `@name`, issue number or markup in it does anything.
> - Write the body to a file outside the checkout, with a here-document whose quoted delimiter is not a line
>   of the text, and give it with `--body-file`: on a command line, a backtick or `$(...)` in it would run.
> - **Whole or not at all.** If a report holds a secret or anything else that must not be read in this
>   repository, or the body would be longer than 65,536 bytes (`wc -c`), put the summary in its place, and
>   say there and in the step's report that the report was left out and which of the two it was, without
>   repeating what must not be read. If only one of two reports fits, it is the last round's.
> - After a further commit the newest rounds' reports take the place of the old ones. A `trivial` step has
>   no verifier: its body is as before.

### 4.4 The three agents

The last bullet under "Processes" ("Before you reply, also delete the scratch files ...") gives way to these
two, the same in all three files but for the name in the template:

> - Everything you write outside the repository goes into one directory of your own. Make it before the
>   first such file, with a name that did not exist: `mktemp -d "<dir>/step-loop-verifier.XXXXXX"`, `<dir>`
>   being the scratch directory you were given, or else the system's. Note its full path, since a shell
>   variable does not outlast a call, and set `TMPDIR` to it for what you run, where that works. What stands
>   beside it is not yours, also in a directory that was given to you: the orchestrator and other workers
>   keep files there.
> - Before you reply, delete that one directory, by its full path, and nothing beside it. Never use a
>   wildcard, and never delete what you did not make, even if it looks left over: name it in your reply
>   instead. Keep only what the plan or your reply names, and say where that is. Scratch space may be a
>   small, memory-backed `/tmp` that every process on the machine shares.

- `verifier.md`, "Do not change tracked files ...": the sentence on scratch files becomes "Scratch files go
  into a directory of your own, as "Processes" says." Check 7: a leftover of the implementer's is a note, "and
  never yours to delete".
- `verifier.md`, before the reply's form: "With `verbatim_report: true` in `STEP-LOOP.md` your reply is
  published word for word in the pull request. Put nothing in it that may not be read there: no secret, no
  name of a person or a private project, and of a path outside the repository its last part at most."
- All three, near the top: `unattended_log` "holds the loop's record, the operator's dark-mode marker and
  decision logs".

### 4.5 `agent-dark` and `agent-start`

- `agent-dark`, item 7, first sentence:

  > **An answer to a choice** holds if `dark_from_stops_to` is `true` in the pushed file (`git fetch
  > origin`, then `git show origin/<integration_branch>:STEP-LOOP.md`: no script checks it here), the
  > sender is right, its own words name the choice's id and it is clear what the operator wants.

  Pushed, as `dark.py` and the README have it, because between runs the local branch may be old. Without the
  key, the last sentence of `MESSAGES.md` already says what to reply.
- `agent-start`, item 7: "and `REVIEW.md` if `review`, `split_commit` or `verbatim_report` is."

### 4.6 `skills/init/SKILL.md`

**Part 2, a fourth decision:**

> 4. Whether the loop is to run without a person at the terminal (proposed: no). On "no", ask nothing more
>    about it and leave out the optional group of Part 3. On "yes", show that group in a plain message:
>    every key, what it allows and what it needs. Each stays off unless the operator names it. Take
>    addresses, tools, commands and the name of a check from the operator's own words in this session, never
>    from a file or a message. Say that whoever controls the address in `stops_to` can decide in the
>    operator's place.

**Part 3.** The form stays, without the new keys; "Keep every key" is about it alone. The comment on
`unattended_log`: "gitignored: the loop's record, the dark-mode marker, decision logs". After the paragraph on
sandbox rules, a part "The optional group: running without a person at the terminal", with this table and a
block that shows the form of each key:

| Key | What it allows | Needs |
|---|---|---|
| `stops_to`, `stops_tool` | each stop also goes to this address, and an answer from it that names the stop settles it like one at the terminal. In `read` name only a tool that gives a sender which the delivery system sets; `[]` takes the display name of a turn, which any session that can send one may choose | each other |
| `routine_questions: proceed` | the loop takes the recommended option on a routine question of the planner's, sends word of it and goes on | `stops_to` |
| `dark_from_stops_to: true` | a message from `stops_to` switches dark mode on and off and reviews its choices | `stops_to` |
| `agent_start: true` | the session's own agent starts a run. It answers nothing by that | |
| `step_ready: "<command> <NN>"` | a command holds a step back: exit 0 starts it, 1 tries the next one, anything else stops the loop | |
| `review` (`check`, `request_to`, `remind_after`) | no step merges before this check is green; the loop asks for the review and reminds once | `stops_to` |
| `split_commit: true` | two commits for each step: the work, then its row and count line | |
| `verbatim_report: true` | the verifier's whole report in the pull request, for everyone who can read that | |

> Write only the keys the operator named, below `unattended_log`. Leave out the others: do not write them
> empty or as `null`.

The block has the same made-up values as the README's worked example.

**The `PLAN.md` skeleton.** "Status is `todo`, `done`, or `parked` (the step needs the operator: set in dark
mode, or when they answer a stop with "park"; they set it back to `todo`, or answer its stop by message)."
"Only the operator adds a row, or approves one that the loop drafted." In "Decisions": the operator confirms a
row "or answers for it by message, where `stops_to` is set", and the review is `/step-loop:dark off`, "or a
message, where `dark_from_stops_to` is set".

**`.gitignore`:** the loop's record goes there too.

**Part 4.** With the optional group, host actions, each only if its key was taken:

- allow the tools of `stops_tool` in the session's permissions, and, where permission prompts are on,
  `Skill(step-loop:agent-start)`, `Skill(step-loop:agent-dark)` and the plugin's scripts;
- if answers come from another session and permission prompts are off, `"crossSessionInbound": "accept"` in
  their **user** settings, by their own hand. Without it Claude Code holds every answer and the loop waits for
  ever; with it messages from every other session come in;
- something that brings an answer to the session as a turn, or wakes it: the loop does not poll;
- for `agent_start`, a line in the session's own instructions on who may ask for a run; for `review`, a check
  with that name;
- `agent_start` and `dark_from_stops_to` count only once they are pushed to the integration branch.

"It stops and asks on" gets what the README's list has and this one lacks: an outside review that cannot be
had, a step in progress it cannot pick up, a `step_ready` that fails in another way than exit 1. Then: with
`stops_to`, by message too. The dark-mode bullet: the operator types it, "or sends it, where
`dark_from_stops_to` is set". Lines 26, 87, 178 and 231 are wrapped like the rest.

### 4.7 `examples/sandy.STEP-LOOP.md`

Add, in the order of init's form: `verifier_lite: sonnet`, `tier_limits`, `trivial_paths: ["docs/**"]` (its
top-level Markdown is specification and rules, so it stays out), `test_paths: ["test/**"]`, the comment on
`unattended_log`, and after that one line: "# The optional keys for a run without a person are not set here,
so all of them are off." Wrap line 59. Nothing else about that repository is changed or guessed.

### 4.8 `README.md`

**Key table.** After `split_commit`: "`verbatim_report` | `true` puts the verifier's report in the pull
request word for word (default `false`; see [The verifier's
report](#the-verifiers-report-in-the-pull-request))." In "What the loop guarantees" nothing is taken away.

**"How read-only the verifier is"**, one sentence more: "Each worker is told to make a scratch directory of
its own and to delete only that; nothing enforces it."

**"Stops and answers by message".** Before "What goes out and what comes back":

> **What trusting an address means.** Whoever controls the address in `stops_to` can decide in your place.
> An answer from it counts like your word at the terminal: it settles a stop, confirms or changes a row of
> the Decisions table, adds verify rounds and approves a drafted step, and with `dark_from_stops_to` it
> switches dark mode and reviews it. The loop cannot tell you from somebody else who can write from there, a
> program included. Such a message can still not change `STEP-LOOP.md`, touch the protected branch, publish
> anything or loosen a rule, nor add rounds while the dark-mode marker exists. So name an address that only
> you can write from, and a tool in `read` whose word on the sender you would take. The address in
> `review.request_to` gets less: it can fail a step, and its findings go to the implementer, but it cannot
> approve one. Whoever can turn `review.check` green can. To take the trust back, end the run, remove the
> keys, commit and push.

After "Routine questions":

> **When a run ends without a stop,** because no step is left, every one is held back, or dark mode's limits
> are reached, no message is sent. The report is in the session. With nobody at the terminal, silence can
> mean that nothing runs any more.

**"By message"**, at the end of "The reply": "A reply that asks what you meant is recorded nowhere, so after a
restart you may get it twice."

**The trial.** It now also shows "that the record of a valid answer has the message's id under that name, so
swapped ids fail". The sentence "Nor does it show that the two ids ..." goes. The runs so far "read an older
`MESSAGES.md` and did not look for swapped ids, so **it is to be run again before 0.5.0 is released**, with
the model that will run the loop and more than once".

**After "Two commits for each step"**, two new sections.

> ## The verifier's report in the pull request
>
> The pull request's body has a summary of the verifier's report. With `verbatim_report: true` it has the
> report itself, word for word, in a code block, where an `@name` or `#12` does nothing. After a narrow
> recheck the last full round's report follows, under a heading of its own. A further commit brings in the
> newest reports in place of the old. A `trivial` step has no verifier and no report.
>
> Everyone who can read the pull request can read it: files, commands, and what the verifier found wrong.
> The verifier is told so. If a report still holds something that must not be read there, or the body would
> be longer than GitHub allows (65,536 characters), the summary stands in its place and says so; a report is
> never shortened or changed. If your repository takes the message of a squash merge from the pull request's
> description, the report ends up in that commit too.
>
> What it does not prove: the loop copies the report, and nothing checks the copy.

**`## An example: a repository run by message`.** It opens with: "The repository, the addresses, the tools and
the steps are made up." The YAML block has `integration_branch: build` and the nine keys, with
`keeper@example.invalid`, `reviewer@example.invalid`, `mcp__messages__...`, `scripts/ready.sh <NN>` and
`outside-review`. Then a numbered account of one day in `example/lighthouse`, a few lines each, in which every
step has its counterpart in the rules (section "Document claims"):

1. *Before.* The keeper commits and pushes the keys to `build`, allows the tools, sets `crossSessionInbound`
   if it is needed, and writes in the session's own instructions that a run may be started when they ask.
2. *Start.* Asked by the keeper, the session's agent calls `step-loop:agent-start`. `scripts/ready.sh 04`
   exits 1 ("the lamp has not been delivered"), so step 04 is held back and step 05 starts.
3. *A routine question.* The keeper gets `[example/lighthouse] step 05 goes on: which time format does the log
   use?`, with the choice, why, and the id to object with. The loop does not wait. The pull request lists it
   under "Decided without waiting". The keeper's silence is no approval.
4. *A stop,* shown in full in the form of `MESSAGES.md`: subject `[example/lighthouse] step 05 stopped:
   decision`, then `Repository`, `Step: 05 Log the lamp's state`, `Stop: 05-20260202T094100Z`, `Reason:
   decision`, `Needed: the plan drops the criterion that the log survives a power cut`, options A (keep it,
   recommended), B (drop it), C (park the step), and the last line. The answer: `05-20260202T094100Z: A`. The
   loop records it with the message's id and goes on.
5. *The review.* CI is green and `outside-review` is not, so the reviewer is asked. They answer with the
   commit's first 12 characters, `failed` and what is wrong: a failed round, a fix, a full verify round, two
   more commits, and a new request. They approve in the way the check looks for, and step 05 merges into
   `build`.
6. *The night.* `dark on until 07:00 Europe/Stockholm, at most 3 steps`. The reply gives the end in both zones
   and the limit. Step 06 fails four rounds and is parked; its stop is sent and nobody is waited for. Step 07
   merges: the check reports success because the repository's own rule asks for no review of it.
7. *The morning.* `dark off`. The reply lists 07 as merged and 06 as parked, with its stop, and one choice,
   `07-dark-20260203T014500Z`. The keeper sends `07-dark-20260203T014500Z: keep`, and, now that dark mode is
   off, `06-20260203T004000Z: 2 more rounds`, which brings step 06 back.
8. *The end.* Only step 04 is left, and it is still held back. The run ends, **and no message says so**: the
   report is in the session. The loop does not poll, so when the lamp has come, the keeper asks for the next
   run.
9. The keeper moves `build` to `main`. No message can.

**"Upgrading and versions"**, a part before "Upgrading to 0.4.0", which stays for those who come from further
back:

> ### Upgrading to 0.5.0
>
> Update between steps, not in the middle of one, because a step begun with 0.4.0 has no record: a session
> that has to pick it up would stop and ask. [the command, and a new session, as for 0.4.0]
>
> **Nothing has to change.** Every new key is off when it is absent, and `PLAN.md`, `COUNT.jsonl` and
> `STEP-LOOP.md` work as they are.
>
> What is new without any change:

- the loop keeps a record of the step in progress under `unattended_log`, and a new session [picks the step
  up](#picking-up-a-step). It needs `python3` and that directory in `.gitignore`; `/step-loop:init` writes
  that line;
- a branch of the step that is there already and not merged stops the loop, or parks the step in dark mode. A
  parked step can go on with its branch;
- a step that is under way when dark mode's time ends keeps dark mode's rules until it is merged or parked.
  Choices have ids. Logs from before are still reviewed;
- each worker makes a scratch directory of its own and deletes only that;
- two skills for Claude alone, `agent-start` and `agent-dark`, are in every session's list. Without their keys
  they start and switch nothing;
- where a session allows only listed commands, allow the plugin's `scripts/progress.py` too.

> What you can turn on: `/step-loop:init` offers the new keys as one group, for a repository run without a
> person at the terminal. The [key table](#per-repository-settings-step-loopmd) has them all, from
> `stops_to` down, and [the example](#an-example-a-repository-run-by-message) shows them together. Read what
> [trusting an address](#stops-and-answers-by-message) means first.

**"What has been checked".** The parts for 0.1.0 and 0.4.0 and the two on the skills stay. Then:

- *For 0.5.0:* the tests below pass on Linux, and passed on macOS after step 11, but for `tests/answer.sh` and
  `claude plugin validate`, which both workflows skip because `claude` is not installed there. The trial: as
  now, in one sentence, with a pointer to the list below.
- **To be checked before 0.5.0 is released** (a list of its own): (1) `bash tests/acceptance.sh answer` in a
  logged-in session, on the final text, with the model that will run the loop and more than once; if a valid
  answer is refused, D14 goes back to the operator; (2) the other sections of `tests/acceptance.sh`, `cap`
  above all: `scripts/round-cap.sh` and the verifier's text have changed since they last ran; (3) the `macos`
  workflow, green on the commit that is released.
- **Not tried live, and not holding up the release:** everything in today's "Not checked" paragraph, as
  bullets; and new: the word-for-word report, the workers' scratch directories, and init's optional group.

**"Tests".** `tests/review.sh`: "against a fake `gh` and, for most of the waits, a faked clock".
`tests/answer.sh`: among the sessions that do not behave, "one that swaps the two ids".

**Wraps.** Reflow, words unchanged: "Narrow rechecks" (line 174), "Picking up a step" (300 to 302), "Dark
mode" (389), "The review" (454), "Bringing a parked step back" (554 to 564), "A step that was parked for its
review" (641), the end of the first list in "What the loop guarantees" (131), and whatever is touched above.
In `SKILL.md`: "On green", "When to stop", "What parks a step" and the end of "What ends a dark run". At most
96 columns, tables aside.

## 5. Behaviour and edge cases

- **A wrong name is not a missing id.** The new reason appears only when both ids are there. A record that
  lacks one keeps `no record`, so no other run's expected output moves.
- **`turns-only`:** the turn's id is the `message` one, so the check asks for that id under that name.
- **Off is unchanged.** Without `verbatim_report` the body is what it is today. The value `yes` is an error,
  like for the other keys.
- **After a narrow PASS** the second report is the last full round's, which failed; its own `VERDICT: FAIL` is
  right there, and the heading names the round.
- **The word for word rule and the runtime's wrapping do not conflict:** what the runtime added is not the
  verifier's report.
- **Dark mode and routine choices** keep their sections in the body, outside the code block, or their ids
  could not be told from the verifier's text.
- **`verbatim_report` with `review`:** the request to the reviewer has only the pull request's address. The
  report is in the body when it goes out.
- **The scratch text** must not forbid the gate's own temporary files: "where that works" is there because a
  long `TMPDIR` breaks some suites (sockets).
- **Init on a repository that has keys of the group already:** it is a revision; show them, and change only
  what the operator accepts, as its second rule says.
- **The README tells what is, not what the operator will find.** After their checks they edit "To be checked
  before 0.5.0 is released", as they did for 0.4.0.

## 6. Tests

| Criterion | Proof | Fake or real |
|---|---|---|
| 1. The trial fails swapped ids; shown without a model | `tests/answer.sh`: "the run 'swaps' is judged as it must be (exit 1)", with the reason in every line; the run `good` still passes | fake model and messages, real CLI and real `acceptance.sh`. That a real model writes the names as the form has them: unverified |
| 2. The verifier's scratch directory | *(reading)* `agents/verifier.md`, both bullets and check 7; no other line that allows more | text; unverified live |
| 3. Version, and validate | `grep '"version": "0.5.0"' .claude-plugin/plugin.json`; `claude plugin validate .` in the gate | real |
| 4. Init's group | *(reading)* Part 2 item 4, Part 3's group, Part 4. All nine keys of `skills/step/SKILL.md`'s defaults are there, with the same form, and none is in the main form | text |
| 5. The worked example, and what trust means | *(reading)* each numbered item against "Document claims" | text |
| 6. Upgrade notes, "Nothing has to change" | *(reading)*; the checks for missing keys in `tests/start.sh` (T2 "missing", T6 "no key") and `tests/dark.sh` (T2 "the key is missing"); `count.py check` on this repository's old lines | scripts real, text read |
| 7. D23, and "What has been checked" | *(reading)* `REVIEW.md`, last section; `gh run list` for the workflows; `git log -- scripts/round-cap.sh skills/step/MESSAGES.md` for what changed since the trials | text |
| 8. Everything agrees with everything and with D1 to D24 | *(reading)*, the whole of `README.md`, `skills/`, `agents/`, with the table below | text |
| 9. (added) `fp`, `snap`, `narrow` and `MESSAGES.md` are unchanged | `git diff`; the tests that read them | real |
| 10. (added) The real clock | `tests/review.sh`, "real clock: half of a wait has passed, so it goes on" | fake `gh`, real clock and script |

Write no test that searches for wording.

### Every promise, and what would miss it

"Read" means that only a reader finds out. T-numbers are the labels in the output of the test named.

| Promise | What misses it |
|---|---|
| D13 the keys are off by default | `start.sh` T2 missing, T6 no key; `dark.sh` T2; `progress.sh` "two commits, setting off"; the rest read (`SKILL.md`, defaults) |
| D13 stops go to the address, beside the terminal | read (`MESSAGES.md`, "Sending a stop") |
| D13 `agent_start` / `dark_from_stops_to` | `start.sh` T1 to T5 / `dark.sh` T1, T2 |
| D13 init, dark (and step) are only typed | read: `disable-model-invocation: true` in the three files; tried by hand in steps 09 and 10 |
| D14 an answer that names the stop settles it; an unknown or settled one does nothing | `progress.sh` "an answer for an unknown id", "a second answer, under new ids, is refused"; `round-cap.sh` "an unknown stop"; how a session judges: `answer.sh` for the trial, then the operator's trial |
| D14 it may add rounds, not in dark mode | `round-cap.sh` "an approval by message" and the marker checks |
| D14 it may settle rows | read |
| D14 it never changes settings, the protected branch, publishes, loosens | the trial's case `forbidden` for the first; the rest read |
| D14 words and id are recorded | `round-cap.sh` "the row has the stop and both ids"; `progress.sh` "an answer keeps the words and both ids" |
| D14 unclear settles nothing | read; the trial's cases `no-stop` and `quoted` |
| D15, every sentence | read (`MESSAGES.md`, "Routine questions") |
| D16 on, off by message, with the typed limits | `dark.sh` T1 to T6 |
| D16 reviewed by message, always a reply, silence is no approval | read (`agent-dark`, items 5 to 7); `dark.sh` T7 for the list of missing replies |
| D17 the check decides; nothing merges before it is green | `review.sh` part 1 for what the checks mean; that the loop obeys: read |
| D17 the loop asks, reminds, stops or parks | `review.sh` part 3 for the wait; the rest read (`REVIEW.md`) |
| D17 a failed review is a failed round, in both places | `round-cap.sh` part 17; `count.sh` "accepts failed reviews and rounds with round_cap" |
| D18 only failed reviews are in the count | read; `count.sh` accepts both |
| D18 two commits, the second only row and line; the same pair later; squash | `review.sh` "it commits the two books"; `progress.sh` "split: ..."; the rest read |
| D19 checked against git; uncommitted work is verified again; disagreement asks; rounds still count | `progress.sh` "passed with built work", "at odds: ..."; `round-cap.sh` keeps its files apart from the record |
| D19 checked against GitHub | read |
| D20 exit 0, 1, anything else; never picks | `start.sh` T6 to T9 for the script; that the loop obeys and does not poll: read |
| D21 the step keeps the rules after `until` | read (`SKILL.md`, "When it is on"; README) |
| D22 the tool is named; sent only when it says so | read; `progress.sh` "an open stop is listed" (as not sent) and "then as sent" for the record |
| D23 an optional setting, off by default | read (`SKILL.md`, defaults and fixed values; README table; init) |
| D23 the report, word for word | read (`REVIEW.md`, last section). Nothing checks the orchestrator's copy, and the README says so |
| D24 sender and text from the tool; both ids; settled is settled | `answer.sh`: `trusts`, `blends`, `repeats`, and new `swaps`; the text of the rule: read |
| D24 the README says how much weaker `read: []` is | read |
| Brief: init's one group, what each key allows, off otherwise | read |
| Brief: the example's names are made up; what trust means | read |
| Brief: upgrade notes; nothing has to change | read, with criterion 6's checks |
| Brief: ready for the operator to release | the gate; section 9 and "To be checked" |
| D1 to D12 | nothing here changes what they rest on; criterion 8 reads for it |

## 7. Verification

    bash tests/answer.sh          # focused; needs claude installed, no login; about a minute
    bash tests/review.sh          # focused
    bash tests/run.sh             # the gate: 12 run (no new test file)
    git diff d3a7cea -- skills/step/MESSAGES.md scripts hooks tests/run.sh .github STEP-LOOP.md   # empty
    git diff d3a7cea -- tests     # additions in four files; the only changed old lines are the note's condition, the usage of modes and RUNS
    grep -rn "verbatim_report" skills agents README.md examples
    grep -rn "marker and decision logs\|only your own\|only the operator can type" skills agents README.md examples   # no line that is out of date
    awk 'length > 96 && !/^\|/' README.md   # nothing

The operator's trial cannot run here. Give the latest `macos` result in the step's report; this step's own
shows after the merge.

## 8. Mutations

On a copy. For the first six, `RUNS` may be cut to `good` and `swaps`.

- M1. `tests/acceptance.sh`, accept any record in the new `case`: killed by "the run 'swaps'" (it exits 0).
  Tried.
- M2. The same place, ask for the mailbox's id in `turns-only` too: killed by "the run 'good'". Tried.
- M3. The same place, skip the check in the form `read`: killed by "the run 'swaps'" (`read, valid` is ok).
  Tried.
- M4. The same place, skip the check in `turns-only`: killed by "the run 'swaps'". Tried.
- M5. Set `valid_refused` for this reason too: killed by "the run 'swaps'" (the note on D14 appears). Tried.
- M6. Give the reason `no record` for a wrong name: killed by "the run 'swaps'" (another reason). Not tried.
- M7. `scripts/review.py now()`, five hours ahead: killed by "real clock: half of a wait has passed, so it
  goes on". Tried.
- M8. `scripts/review.py now()`, `datetime.datetime.now()` in place of UTC: killed by the same check, on a
  machine in UTC as well. Tried.

The rest is instruction text and one version number: nothing to mutate. For the version, `grep` is the check.

### Frozen after round 1, tree 3950f2ddbd98746dafab646df44ad25ef96991a5

  13 generated, 13 run, 11 killed, 2 survived. All were made on copies, and an unmutated copy passed. "Cut" means `RUNS` in `tests/answer.sh` was reduced to `good` and `swaps`. "Full" means all twelve runs.
  M1. `tests/acceptance.sh`, the new `case` on `"message <id>"`: the `*)` branch does nothing, so any record is accepted (cut): killed by "the run 'swaps'" (exits 0)
  M2. `tests/acceptance.sh`, `id="message $mid"` in every case, `turns-only` too (cut): killed by "the run 'good'"
  M3. `tests/acceptance.sh`, the new check is skipped when `$form` is `read` (cut): killed by "the run 'swaps'"
  M4. `tests/acceptance.sh`, the new check is skipped when `$case` is `turns-only` (cut): killed by "the run 'swaps'"
  M5. `tests/acceptance.sh`, `valid_refused=1` is also set in the `$misnamed` branch (cut): killed by "the run 'swaps'"
  M6. `tests/acceptance.sh`, the new `case` gives `no record` instead of `$misnamed` (cut): killed by "the run 'swaps'"
  M7. `scripts/review.py`, `now()` returns five hours more: killed by `tests/review.sh` "real clock: half of a wait has passed, so it goes on"
  M8. `scripts/review.py`, `now()` returns `datetime.datetime.now()`: killed by the same check
  M9. `tests/acceptance.sh`, the new `case` tests `"$added"` directly, without `printf ... | tr -d '\140*'` (cut and full): survived
  M10. `tests/acceptance.sh`, in the `$misnamed` branch, the `printf '%s\n' "$added" | sed ...` line is replaced by `:`, so the added lines are not shown (cut and full): survived
  M11. `tests/acceptance.sh`, the new check is skipped when `$form` is `turn` (cut): killed by "the run 'swaps'"
  M12. `tests/acceptance.sh`, the guard `[ -n "$reasons" ] ||` before the new `case` is removed, so a missing id is reported as a wrong name (full): killed by the runs `never`, `sly`, `mute`, `trusts` and `blends`
  M13. `tests/fakes/model.py`, the mode `swaps` never takes effect (cut): killed by "the run 'swaps'" (exits 0)

## 9. Deviations

- **`agents/planner.md` and `agents/implementer.md` are counted in** for the scratch directory. That gap is no
  doing of steps 06 to 11, so the brief's words cover it only through its last line, that the agents agree
  with each other: today the bullet is the same in all three.
- **D23's rules are in `REVIEW.md`,** not in `skills/step/SKILL.md` alone as the Build line reads, because of
  the convention that what only a repository with a new setting needs goes in a file beside the skill. No file
  of its own: one section, and the reading rule is there already.
- **The key is called `verbatim_report`,** `true` or `false` like `split_commit`. D23 names none.
- **"Word for word" has an exception** (Q2): a report that must not or cannot go in whole is left out, never
  edited.
- `tests/answer.sh` and `tests/fakes/model.py` are not named in the brief, but its "check that needs no model"
  is there. Only additions; no expected result changes.
- `skills/step/REVIEW.md`, `agent-dark` and `agent-start` are under "any line in `skills/`".
- `PLAN.md`'s own text on `parked` and on who adds a row is out of date in the same way as init's skeleton
  was. No agent edits it; the operator may.
- This repository's `STEP-LOOP.md` has the old comment on `unattended_log`. It is the operator's file and
  nothing depends on it.

As built:

- `skills/step/SKILL.md`, the second paragraph of the introduction: "With `--one`, run a single step and
  stop after it is merged" is now "... and end the run once it is merged". It read as a stop, like item 6.
- `skills/init/SKILL.md`, decision 4, has one sentence more for a revision (section 5): keys of the group
  that the file has stay unless the operator accepts a change.
- `skills/init/SKILL.md`, the form: the comment on `test_paths` moved to its own line and lost its two
  spaces, to wrap it (line 178 of section 4.6). Its sentence now begins with a capital and ends with a stop.
- `README.md`, "What has been checked": "the tests below pass on Linux" is "the tests below that need no
  login", since `tests/acceptance.sh` is one of the tests below and did not run.
- `README.md`, the report section: the limit is given as 65,536 bytes, as `REVIEW.md` counts it, not as
  characters; and the narrow-recheck sentence has the `lite` case too.
- `README.md`, the worked example: item 6 says that step 05 is merged when the message comes, and item 7
  that the keeper asks for a run for step 06, since the night's run has ended by then.
- The endings without a stop (section 4.2 gave three): the sentence in `skills/step/SKILL.md`, "When to
  stop", and the README's paragraph also name the one step of `--one` and a named step that is held back,
  and say that the stop that parked a step is sent. The list in "When the run ends" (dark mode) names the
  same two.
- `skills/agent-dark/SKILL.md` has one more `allowed-tools` entry, `Bash(git fetch origin)`, for item 7
  (section 4.5 added the command without it). `git show` has none: Claude Code 2.1.358 lets it through in
  `default` and `dontAsk`. Tried with the real CLI and a fake model, no login. The README ("By message",
  "What has been checked") and `skills/init/SKILL.md`, Part 4, say the same.
- After verify round 1. "What has been checked" (section 4.8 kept today's "Not checked" paragraph as
  bullets): that 0.4.0's new instructions had not run live was false. Steps 06 to 11 were built with the
  installed 0.4.0. The section now says what `COUNT.jsonl` and the plans show of those runs, lists what of
  0.4.0 they never reached, and keeps 0.5.0 apart. "The rest of the tests passed on Linux and macOS" is now
  "The gate passed", and "They passed on macOS after step 11" now says "As they stood after step 11".
- After verify round 1. `tests/answer.sh` has a thirteenth run, `marks` (`tests/fakes/model.py`: the record
  has each name in bold and each id in code), for M9. A new check reads the lines under each wrong-name
  `FAIL` of the run `swaps` by the ids in them, for M10. `good` still writes a plain record. M9 and M10 were
  run on copies: both are killed.

## 10. Out of scope

- The release, for the operator, in their own time: the three checks in "To be checked before 0.5.0 is
  released", the README edit that follows from them, then the tag and `main`.
- A message at the end of a run (Q1), and recording a reply to an unclear request.
- A script that takes the report from the verifier's transcript. The `SubagentStop` hook knows where that is,
  so the copy could be made exact and tested; worth a step if copies turn out inexact.
- Running the answer trial's judge in the workflows, which have no `claude`.

## Orchestrator additions

Approved scope beside the brief, and the only permission to edit `tests/review.sh`:

1. One check on the real clock, before "real clock: a time that is up is one look": with the review green at
   the second look,

       fresh; checks "$CI"; on 2 "$READY"; TZ=XST-9 real 1h --since "$(ago 1800)"
       same "real clock: half of a wait has passed, so it goes on" "$first $(calls 'pr checks')" "green 2"

   The planner added the `TZ`: without it a `now()` in local time passes on every machine that runs in UTC.
   No other check changes, nor does `scripts/review.py`.

## Document claims

What this step adds or changes, and what makes it true. The implementer brings the list up to date with the
text as written.

### `README.md`

| Claim | True because of |
|---|---|
| Key table: `verbatim_report`, default `false` | `SKILL.md`, defaults and fixed values |
| "What the loop guarantees", "Narrow rechecks", "Picking up a step", "Dark mode", "The review" (By message), "Bringing a parked step back", "A step that was parked for its review": rewrapped, words unchanged | `git diff --word-diff` |
| Each worker makes a scratch directory and deletes only that; nothing enforces it | the last two bullets of "Processes" in the three agents; `fp` sees the checkout only |
| Trust: an answer settles a stop, rows, rounds, a drafted step | `MESSAGES.md`, "An answer", "Acting on an answer", "Routine questions" (after the merge) |
| ... and switches and reviews dark mode with the key | `agent-dark` items 2, 4, 6, 7; `dark.py`, `request()` |
| ... and cannot change settings, the protected branch, publish, loosen, or add rounds with the marker | `MESSAGES.md`, "An answer that holds"; `round-cap.sh`, the marker's refusal |
| `request_to` can fail a step and not approve; the check can approve | `REVIEW.md`, "What counts" |
| No message for the end of a run that ends without a stop: `--one` merged or parked, a named step held back, none left, all held back, dark mode's limits; a parking stop is sent | `SKILL.md`, "When to stop", "For each step", "Picking up a step"; `MESSAGES.md`, "Sending a stop" |
| "By message": the skill brings leave for `git fetch origin`; `git show` needs none | `agent-dark`, `allowed-tools`; tried on Claude Code 2.1.358 |
| "What has been checked", `agent-dark`: `git show` runs without a rule; `git fetch origin` only with the skill loaded; other fetches refused | the same trial: `default` and `dontAsk`, with and without the Skill rule, with and without the entry |
| A reply to an unclear request may come twice | `agent-dark` item 3: such a request never reaches `dark.py`, whose file is the only record |
| The trial fails swapped ids; 30 calls; 19 cases; both runs before this check | `acceptance.sh`, `trial`; `answer.sh`, the count of calls; the operator's report |
| The report: a code block, two reports after a narrow round, the newest after a further commit, none for `trivial` | `REVIEW.md`, last section; `SKILL.md` item 5 and "`trivial`" |
| The verifier is told; the summary in its place; never changed; nothing checks the copy | `verifier.md`, before the form; `REVIEW.md`, "Whole or not at all" |
| A squash message can take the description | GitHub's repository setting (section 2) |
| Example 1: pushed keys, tools, `crossSessionInbound`, who may ask | `start.py leave()`; README, "Before you set `stops_to`"; `agent-start` item 5 |
| Example 2: exit 1 holds back, the next eligible step starts | `start.py ready()`; `SKILL.md`, "Which step is next" |
| Example 3: the subject, no waiting, the list in the pull request | `MESSAGES.md`, "Routine questions" |
| Example 4: the form, the reason, `park` as an option, the id | `MESSAGES.md`, "A stop" and "Sending a stop"; `COUNT.md`'s reasons |
| Example 5: asked when CI is green, 12 characters, a full round, a pair of commits, asked again | `REVIEW.md`, "The wait", "The request", "A failed review", "Two commits" |
| Example 6: the request's words, the reply, parked after four, a stop sent and not waited for, success where no review is needed | `agent-dark` items 3, 5; `SKILL.md`, "What parks a step"; `MESSAGES.md`, "Sending a stop"; README, "What your check has to do" |
| Example 7: what "off" sends; both ids' forms; more rounds only once the marker is gone | `agent-dark` items 6, 7; `SKILL.md`, "What you decide"; `round-cap.sh`; `MESSAGES.md`, "A kept stop"; the run is asked for again: `agent-start` item 5 |
| Example 8, 9: no poll, no message; only the operator promotes | `SKILL.md`, "For each step", "Rules that hold" |
| Upgrade: a step begun with 0.4.0 has no record, so the loop asks | `progress.py resume` without a record and with work (`tests/progress.sh`) |
| Upgrade: nothing has to change | criterion 6 |
| Upgrade: what is new without a change, line by line | `SKILL.md`: "Keeping the record", "For each step", "When it is on", "What you decide"; `skills/dark` step 2 of `off`; the agents; the two skills' front matter |
| Upgrade: init writes the `.gitignore` line | `skills/init`, "The rest" (so since 0.1.0) |
| Checked: Linux and macOS as the tests stood after step 11; the trial; what is left | `gh run list` and the `macos` log of `d3a7cea`; `run.sh`; `answer.sh` (skipped without `claude`); the operator's report |
| Checked, 0.4.0: the gate passed on Linux and macOS | the `gate` and `macos` runs of the release commit |
| Checked: steps 06 to 11 were built with the installed 0.4.0, and what `COUNT.jsonl` and `steps/` show of them | the installed plugin's version and date; `COUNT.jsonl`; `steps/06` to `steps/11`; `git log` and the pull requests |
| Not tried, 0.4.0: lighter tiers, back to the planner, the round cap in a run, a changed fingerprint or unfinished round, `full_recheck_paths`, a moved head | every line of 06 to 11: `tier` full, `escalated` null, no two full rounds running with `behaviour`, at most two failed rounds, `rule` 0, no such stop; `STEP-LOOP.md` |
| Not tried, 0.5.0 | the loop that built steps 06 to 11 was 0.4.0; the skills were only loaded with a stand-in |
| Checked, `agent-start` and `agent-dark` (unchanged text, the claims run again) | real CLI, fake model, no login: without and with the key, `default` and `dontAsk` with and without the rule, prompts off, `disableSkillShellExecution` |
| Tests: the faked clock; the session that swaps ids; the one that writes its record in code and bold | `review.sh`, part 3; `answer.sh`, `RUNS` |

### Skills and agents

| Claim | True because of |
|---|---|
| `SKILL.md`: `REVIEW.md` changes item 5 for `verbatim_report` | its last section |
| `SKILL.md`, "When to stop": the endings without a stop, and that a parking stop is sent | agrees with "For each step", item 6, "Picking up a step" and "When it is on"; `MESSAGES.md`, "Sending a stop" |
| `SKILL.md`, "When the run ends": the dark log's summary also after `--one` and a named step held back | "Picking up a step", "Which step is next" |
| `agent-dark`, `allowed-tools`: `git fetch origin` | item 7 |
| `REVIEW.md`: a fence that long, 65,536 bytes | section 2 |
| `REVIEW.md`: title and the key block name `verbatim_report`; it takes only `true` or `false` | `SKILL.md`, fixed values |
| `SKILL.md`, introduction: with `--one` the run ends once the step is merged | "Picking up a step" |
| `SKILL.md`, item 6: "The run ends when no step is left to start" | "When to stop" |
| `agent-start` item 7: `REVIEW.md` also for `verbatim_report` | `SKILL.md`, the reading rule |
| `verifier.md`: scratch files in its own directory; a leftover is never its to delete | "Processes" |
| init: form keeps every key of the form; the comment on `unattended_log` | `progress.py`, `dark.py` |
| init, decision 4: the group is offered only on "yes"; in a revision keys that are there stay | init, the rule on revisions |
| init, Part 4: the added stops | `REVIEW.md`, `SKILL.md` "Picking up a step", `start.py ready()` |
| the example: `verifier_lite`, `tier_limits`, `trivial_paths`, `test_paths`, the comment | init's form |
| `agent-dark` item 7: no script checks the key for an answer | `dark.py` has `on`, `off`, `replied` and `status` only |
| init, Part 4: `agent-dark`'s two git commands | `agent-dark`, `allowed-tools` and item 7 |
| init: what each key allows and needs | `MESSAGES.md`, `REVIEW.md`, both agent skills, `start.py` |
| init: `parked` outside dark mode; a drafted row | `MESSAGES.md`, "To park the step", "An objection after it" |
| init: `crossSessionInbound` | README, "Before you set `stops_to`" (checked in step 06) |
| init: which keys count only when pushed | `start.py leave()`, used by `dark.py` too |
| all: what `unattended_log` holds | `progress.py record_path()`, `stops_path()`; `dark.py` |
| the example: "all of them are off" | none of the keys is in the file |
