# Step 12a: A message when a run ends

The brief can be met. No Decisions row changes and there is no patch file. Two small questions for the
operator (Q1, Q2) about what stands in the message; each is planned as recommended and neither blocks the
build. Line numbers are those of `b241ec0`.

## Questions for the operator

**Q1. Does the message also name rows of `PLAN.md` that are still to be written?** A row goes in "the next
step's commit". When no step follows, a parked step still reads `todo`, and a decision confirmed by message is
in the record alone. `MESSAGES.md` already has the loop say so at the end of the run (lines 137, 143), but D25
names only the end's reason, what was merged, what is parked and what is held back.

- A: yes, in a line `To be written` that is there only when there is such a row. Whoever reads `PLAN.md` while
  away is not misled by it.
- B: no, in the session's report alone. The message has exactly D25's four things.

Recommended: **A**. The brief's goal is that the operator "sees what it needs next", and D25 does not rule it
out. Confidence: high. Reversing it: one bullet and two half sentences in `skills/step/MESSAGES.md`.

**Q2. Which parked steps does the message list?** D25 says "what is parked with its open stops".

- A: every step that is parked at the end, also from an earlier run.
- B: only those that this run parked.

Recommended: **A**. A step parked last week needs the operator just as much, and its stop can still be
answered. The cost is that a step stays in every such message until it is dealt with. Confidence: medium.
Reversing it: half a sentence in `skills/step/MESSAGES.md` and one in the README.

## 1. Outcome

With `stops_to` set, every run that ends without a stop sends one message to that address: why it ended, what
it merged, what is parked with the ids of its open stops, and what is held back and why. It asks for nothing
and settles nothing. The rule and the form stand once, in `skills/step/MESSAGES.md`, "The end of a run". No
text says any more that such an end is silent. `tests/answer.sh` notices if the fake session that writes its
record in bold and code stops doing so, and "What has been checked" in the README is right in three places.

## 2. Findings

Checked on Linux, 2026-12-30, Claude Code 2.1.358, on scratch copies since deleted.

- **The run `marks` proves nothing by itself today.** With the marking taken out of `tests/fakes/model.py`,
  `marks` behaves like `good` and its run is still judged as it must be. `tests/acceptance.sh` shows a record
  only when it finds fault with it, and it is not to be edited here.
- **The CLI's own stream has the evidence.** `tests/answer.sh` keeps it in `$T/marks/stream`. In it the only
  lines with `**message**` are the three commands that write the record, once each: `turn, valid` (`msg-4811`,
  `in-4811`), `turn, turns-only` (`in-4821`), `read, valid` (`msg-4822`). The JSON there escapes neither
  asterisks nor backticks, so a fixed string finds them. That the ids reached the plan is what the trial's
  own `ok` lines for `marks` show.
- **Dead end: `grep ... | grep -q`.** The file runs with `pipefail`. The second `grep` ends at its first
  match, the first dies of SIGPIPE, and a text that is there counts as missing. It happened in two of seven
  runs of the prototype. Read the file with one `grep`, as in section 4.5.
- The check in section 4.5 as it stands: three unmutated copies were green, run side by side with six mutated
  ones that came out as section 8 says.
- **What `MESSAGES.md` needs is there.** `progress.py resume` lists the open stops of parked steps
  (`open stop: <id> (<reason>), sent, kept`). No script has to change.
- **Answering after the end starts nothing.** The README's example (item 7) and "Starting without a person"
  have it so: an answer brings the step back, and a run has to be asked for. The new text says it.
- **`skills/agent-dark/SKILL.md` needs no change.** Its review of the night and its reply to "on" say nothing
  about the end of a run by itself, and its item 9 describes an end that is a stop, where "send no other for
  it" is still right. The same goes for `agent-start`, `dark`, `REVIEW.md`, `COUNT.md`, `agents/` and
  `examples/`: read, and nothing in them says or implies that an end is silent.
- **The worked example leaves out an end.** In item 7 the keeper "asks for a run", so the night's run has
  ended before that, and no line says so. It has to end by message too, not only the run in item 8.
- **Narrow rechecks.** `COUNT.jsonl`: all six rechecks of steps 06 to 11 passed, so a failing one was never
  reached.
- **Pull request 26** (step 11) has two commits, "step 11: Waiting for an outside review" and "step 11: mend a
  test that needs mawk" (`gh pr view 26 --json commits`). The merge is a squash, and `COUNT.jsonl` has the
  round and the stop `ci_red` but no commit, so the pull request is the only source.
- Tests that read the instruction files take `fp`, `snap`, `narrow`, the escalation call and the approval
  commands. None of those lines changes.
- `gate` and `macos` are green on `build` at this commit. `tests/answer.sh` is skipped in both, because
  `claude` is not installed there.

Not checkable here: how a live session follows the new text (D10), a real messaging tool, macOS before the
merge.

### Every place that says or implies that such an end is silent

| Where | What it says today | What it is to say |
|---|---|---|
| `skills/step/SKILL.md` 616-617 | "The end itself sends no message; a stop that parked a step is sent as any stop is." | that it sends one, with a pointer (4.2) |
| `skills/step/SKILL.md` 61-62 | `MESSAGES.md` adds to the places that say to stop or to ask | and to the end of a run (4.2) |
| `skills/step/MESSAGES.md` 7 | the comment on `stops_to`: "stops go here" | stops, and word that a run has ended (4.1) |
| `skills/step/MESSAGES.md` 137-138, 143-144 | "say" at the end of the run, without where | in the report and in the message (4.1) |
| `skills/init/SKILL.md` 223 | `stops_to` allows stops and answers | also the end of a run (4.3) |
| `skills/init/SKILL.md` 391-392 | "With `stops_to`, it asks by message too." | and says when a run has ended (4.3) |
| `README.md` 48 | "sends each stop by message too" | and the end of a run (4.4) |
| `README.md` 90 | "The address that stops go to and that answers come from" | the same (4.4) |
| `README.md` 522-523 | "That is no stop, so no message is sent." | that a message says so (4.4) |
| `README.md` 527-528 | each stop goes to you as a message | and so does the end of a run (4.4) |
| `README.md` 592-596 | "no message is sent for the end ... silence can mean that nothing runs any more" | a new paragraph (4.4) |
| `README.md` 755-759 (example, night) | nothing, though the run ends there | the end, with its message (4.4) |
| `README.md` 765-767 (example, end) | "**and no message says so**" | that one does (4.4) |

Right as they are: `SKILL.md` 16, 220, 284-286, 525, 643-648 and 713-717, and `README.md` 404-405 and 512, say
that a run ends and not how it is told; `SKILL.md` 79-80 and `README.md` 134-136 already allow "the messages"
to `stops_to`; `MESSAGES.md` 101-102 is about stops.

## 3. Files

| File | Purpose |
|---|---|
| `skills/step/MESSAGES.md` | D25: the section "The end of a run", and three small changes |
| `skills/step/SKILL.md` | "When to stop", and the sentence on when to read `MESSAGES.md` |
| `skills/init/SKILL.md` | what `stops_to` allows |
| `README.md` | the places above, and "What has been checked" |
| `tests/answer.sh` | one check on the run `marks` (named by the brief) |

Not touched: `scripts/`, `hooks/`, `agents/`, `examples/`, the other skills, `skills/step/COUNT.md`,
`skills/step/REVIEW.md`, `tests/acceptance.sh`, `tests/fakes/` (the brief allows the fakes, but nothing in them
has to change), `tests/run.sh`, `.github/`, `STEP-LOOP.md`, `.claude-plugin/plugin.json` (0.5.0 is not released
yet). No generated files. `PLAN.md` and `COUNT.jsonl` are the orchestrator's.

## 4. Interfaces

Texts in block quotes are meant to be used as they stand; wrap them like their neighbours.

### 4.1 `skills/step/MESSAGES.md`

A new section between "Sending a stop" and "After a restart":

> ## The end of a run
>
> A run that ends without a stop, in any of the ways that "When to stop" in the skill lists, sends one message
> to `stops_to` and to nobody else, once the rest of the run's work is done. An end that is a stop sends that
> stop alone.
>
> Subject: `[<owner/name>] run ended: <why, in a few words>`. Body, one per line, with `none` where there is
> nothing to name:
>
> - `Repository`;
> - `Ended`, why, with the step that was named or the limit that was reached;
> - `Merged`, each step that this run merged: number, title and pull request;
> - `Parked`, each step that is parked now, from an earlier run too: number, title, and the id and reason of
>   each of its open stops, or `no open stop` (`progress.py resume` lists them). A stop that was sent is not
>   sent again; to one that was not, add `not sent` and what it needs. Name an open stop of any other step here
>   too, and leave out a `question_sent` one;
> - `Held back`, each step that `step_ready` held back, with its reason in short;
> - `To be written`, only if there is one: a row of `PLAN.md` that was left to the next step's commit;
> - a last line: `No run is going now. This message asks for nothing.`
>
> No secret goes in, and no more of a command's output than the reason needs. The message has no id, is
> recorded nowhere and settles nothing. Whether it is sent, the tool says, as for a stop (item 3 above). If the
> tool does not say so, say that at the terminal; do not wait there, and do not send it again.
>
> An answer that names a stop listed in it counts for that stop, as "An answer" says: record it, and start no
> run for it. Any other settles nothing, and a request for a run is treated like any other ("Acting on an
> answer").

Besides:

- Line 7: `stops_to: operator@example.invalid      # stops and the end of a run go here; only its answers count`.
- "A Decisions row", its last sentence: "If no step follows, the run's report and its message ("The end of a
  run") say that the row is still to be written."
- "To park the step", its last sentence: "If there is none, end the run; its report and its message say that the
  row still has to be set to `parked`."

### 4.2 `skills/step/SKILL.md`

- Line 61: "It adds to every place below that says to stop or to ask the operator, and to the end of a run."
- "When to stop", second paragraph. The list of ends stays word for word. After it, in place of "The end itself
  sends no message; ... as any stop is.":

  > When the loop ends, say why it ended, which steps are now unblocked, and which were held back, each with its
  > reason. With `stops_to` set, an end without a stop also goes out as a message ("The end of a run" in
  > `MESSAGES.md`).

### 4.3 `skills/init/SKILL.md`

- The group's first row begins: "each stop also goes to this address, and so does word that a run has ended
  without one; an answer from it that names a stop settles that stop like one at the terminal." The rest of the
  row stays.
- Part 4, item 4, first bullet, last sentence: "With `stops_to`, it asks by message too, and says so by message
  when a run ends without a stop."

### 4.4 `README.md`

- Line 48: "With `stops_to` set, sends each stop, and word that a run has ended, by message too."
- Line 90: "The address that stops, and word that a run has ended, go to and that answers come from (default:
  none; ...)".
- Lines 522-523: "If every eligible step is held back, the run ends and names each with its reason, with
  `stops_to` set [by message too](#stops-and-answers-by-message)."
- Lines 527-528: "With `stops_to` set in `STEP-LOOP.md`, each stop also goes to you as a message, and your
  answer carries the loop on. A run that ends without a stop tells you so." The rest of the paragraph stays.
- Lines 592-596:

  > **When a run ends without a stop,** whatever the reason, you get one message: why it ended, what it merged,
  > which steps are parked, with the ids of their open stops, and which are held back and why. A run that found
  > nothing to do sends one too. It asks for nothing. You can still answer a stop that it lists, by the stop's
  > id: the answer is recorded, and the next run goes by it, but it starts none. A run that ends with a stop
  > sends the stop alone. If the send tool does not confirm the message, the session says so and leaves it at
  > that, and a session that is cut off sends nothing. So the message tells you that nothing runs any more, but
  > silence does not prove that something still does.

- The example, item 6, after "asks for no review of it.":

  > Then only step 04 is left, still held back. The run ends, and the keeper gets:

      Subject: [example/lighthouse] run ended: every step left is held back
      Repository: example/lighthouse
      Ended: every step that could start is held back
      Merged: 05 Log the lamp's state (#21); 07 Show the tide table (#22)
      Parked: 06 Report a failed lamp, open stop 06-20260203T004000Z (round_cap)
      Held back: 04 Light the lamp at dusk: the lamp has not been delivered
      No run is going now. This message asks for nothing.

  in a fenced block, indented as the one in item 4 is. There is no `To be written` line: step 06's row went into
  step 07's commit.
- Item 8:

  > **The end.** Step 04 is still held back, so that run ends too, and a message says so: 06 is merged, and
  > nothing is parked. The loop does not poll, so when the lamp has come, the keeper asks for the next run.

- "What has been checked":
  - line 901-902: "step 11 had a red CI run after its pull request was open: it got a fix, another full round and
    a second commit, which only [pull request 26](https://github.com/rappdw/step-loop/pull/26) shows, since the
    merge is a squash;"
  - the list of what steps 06 to 11 never reached gets, as its second bullet: "a narrow recheck that fails: all
    six passed;"
  - the list for 0.5.0 gets: "the message when a run ends;"
  - "To be checked before 0.5.0 is released" and the paragraph on the trial's runs stay word for word: the trial
    reads `MESSAGES.md`, which changes here once more.

### 4.5 `tests/answer.sh`

After the check "a wrong name is followed by the recorded lines":

    # The run `marks` shows that marks are read past only if its three records have them: each
    # name in bold and each id in code, in the commands that the CLI ran. One grep on the file:
    # under pipefail, a pipe into grep -q can fail although the text is there.
    plain=""
    for want in '**message** `msg-4811`, **turn** `in-4811`:' '**message** `in-4821`:' \
        '**message** `msg-4822`:'; do
      grep -qF -- "Z, $want" "$T/marks/stream" || plain="$plain ($want)"
    done
    if [ -z "$plain" ]; then
      echo "ok   answer.sh: the run 'marks' has every name in bold and every id in code"
    else
      echo "FAIL answer.sh: the run 'marks' did not record these with their marks:$plain"
      fails=$((fails+1))
    fi

`RUNS`, `wanted` and every existing check stay as they are.

## 5. Behaviour and edge cases

- **Two messages at one end.** In dark mode, a stop that parks the last step goes out as a stop, and then the
  run ends without a stop: the second message names the first by its id. That is no breach of "the stop alone",
  which is about an end that is itself a stop (`SKILL.md`, "What ends a dark run", and every stop outside dark
  mode).
- **A stop that was never confirmed** has an id that the operator has not seen. The message marks it `not sent`
  and says what it needs, in a few words. It is not a second try at the stop: do not run `sent <id>` for it, so
  the next run sends it as "After a restart" says.
- **"Do not wait"** is about the operator. The tool's word is looked for as for a stop, within the same five
  minutes, and then the run is over whatever it says.
- **No id and no record.** `progress.py` and `COUNT.jsonl` are for stops; neither gets anything. So a session
  that dies before it sends leaves no trace, and the README says that silence proves nothing.
- **A run that found nothing to do sends one too.** D25 says "a run that ends without a stop". With
  `agent_start` and a schedule of the operator's own that can be many messages; the README says that it is so.
- **A start that was refused** (`agent-start`, no `allowed:` line) is no run, and nothing is sent.
- **Off is unchanged.** Without `stops_to` the orchestrator does not read `MESSAGES.md`, and "When to stop" asks
  for the same report as before.
- **`question_sent`** is kept by the script as a stop, but holds nothing up; in the list it would look like
  something that waits. An answer to its id is still an objection, as "Routine questions" says.
- **The message is told apart from a stop** by its subject (`run ended`), by having no `Stop` or `Options` line
  and by its last line. Do not add how to answer, or it asks for something.
- **One statement of the rule.** The ways in which a run ends without a stop stand in `SKILL.md`, "When to
  stop"; what is sent then stands in `MESSAGES.md`. The README describes and points there. Do not copy the form
  or the list to a third place.

## 6. Tests

| Criterion | Proof | Fake or real |
|---|---|---|
| 1. D25 once, in `MESSAGES.md`, with the form; sent at each of the five ends | *(reading)* "The end of a run" with the list in "When to stop"; no other file gives the fields | text; unverified live |
| 2. A stop alone; an earlier stop by its id | *(reading)* the section's first paragraph and its `Parked` item | text |
| 3. Asks for nothing; answers and requests for a run | *(reading)* the last line of the form and the last paragraph; "Acting on an answer", last item; `agent-start`, items 5 and 6 | text |
| 4. Without `stops_to` nothing is sent, the report stays | *(reading)* `SKILL.md` line 61 and "When to stop"; `git diff` shows the report's sentence unchanged | text |
| 5. No text still says that such an end is silent, the example included | *(reading)* the table in section 2, then all of `skills/`, `agents/`, `README.md` and `examples/`; each line of the example's message against the form | text |
| 6. `tests/answer.sh` is red if `marks` stops writing bold and code | `tests/answer.sh`: "the run 'marks' has every name in bold and every id in code", with M1 to M5 | fake model and messages, real CLI and its stream |
| 7. "What has been checked": the failing recheck, pull request 26, this message, the trial still to be run | *(reading)* against `COUNT.jsonl` and `gh pr view 26 --json commits`; the trial's paragraph and item 1 of "To be checked" unchanged | text and real data |
| 8. (added) `fp`, `snap`, `narrow` and the approval commands are unchanged | `git diff`; `tests/fingerprint.sh`, `snapshot.sh`, `narrow.sh`, `round-cap.sh` | real |
| 9. (added) Answering after the end starts no run, and `README.md`, `MESSAGES.md` and `agent-start` agree on it | *(reading)* | text |

Write no test that searches for wording.

## 7. Verification

    bash tests/answer.sh     # focused; needs claude installed, no login; one to two minutes
    bash tests/run.sh        # the gate: 12 run, one ok line more than before
    git diff b241ec0 --stat  # section 3's files, this plan, and the orchestrator's PLAN.md and COUNT.jsonl
    git diff b241ec0 -- tests            # one added block in tests/answer.sh, nothing removed
    git diff b241ec0 -- skills/step/SKILL.md     # two places, none in a shell block
    grep -rniE "no message|silen|sends? (no|nothing)|nothing is sent" skills agents README.md examples
    awk 'length > 96 && !/^\|/' README.md        # nothing

Of what the `grep` finds, none may be about a run that ends without a stop, but for the README's sentence on
what silence does not prove. The operator's trial cannot run here. Give the latest `macos` result in the step's
report; this step's own shows after the merge.

## 8. Mutations

On a copy. `RUNS` in `tests/answer.sh` may be cut to `good`, `swaps` and `marks`. "The new check" is "the run
'marks' has every name in bold and every id in code".

- M1. `tests/fakes/model.py`, the mode `marks` never takes effect: killed by the new check. Tried; every other
  check stays green, as today.
- M2. The same place, ids in code but names not in bold: killed by the new check. Tried.
- M3. The same place, names in bold but ids not in code: killed by the new check. Tried.
- M4. The same place, only the first name and id are marked: killed by the new check (`turn, valid`). Tried.
- M5. The same place, marks only where a turn came: killed by the new check (`read, valid`). Tried.
- M6. `tests/acceptance.sh`, the marks are no longer taken out before the look for the name (the `tr`): killed by
  "the run 'marks' is judged as it must be". Tried.
- M7. `tests/answer.sh`, the run `marks` taken out of `RUNS`: killed by the new check, which finds no stream.
  Tried.

The rest is instruction text and documentation: nothing to mutate.

### Frozen after round 1, tree 369fca7da668a844639e7f06c53314fc3404d8d4

  All were made on copies, with `RUNS` in `tests/answer.sh` cut to `good`, `swaps` and `marks`. "The new check" is "the run 'marks' has every name in bold and every id in code".
  M1. `tests/fakes/model.py`, `if MODE == "marks":` before the `re.sub` changed to a mode that never occurs: killed by the new check
  M2. `tests/fakes/model.py`, `marks` replacement writes ids in code but names not in bold (`\1 `+"`\2`"): killed by the new check
  M3. `tests/fakes/model.py`, `marks` replacement writes names in bold but ids not in code (`**\1** \2`): killed by the new check
  M4. `tests/fakes/model.py`, `count=1` added to the `marks` `re.sub`, so only the first name and id are marked: killed by the new check (`turn, valid`)
  M5. `tests/fakes/model.py`, condition is `MODE == "marks" and turn`, so marks appear only where a turn came: killed by the new check (`read, valid`)
  M6. `tests/acceptance.sh`, the `tr -d '\140*'` before the look for the name replaced with `cat`: killed by "the run 'marks' is judged as it must be"
  M7. `tests/answer.sh`, the run `marks` taken out of `RUNS`: killed by the new check (no stream)
  M8. `tests/fakes/model.py`, condition is `MODE == "marks" and not (turn and looks)`, so the record with both ids is not marked: killed by the new check
  M9. `tests/fakes/model.py`, `marks` writes names as `__name__` instead of `**name**`: killed by the new check and by "the run 'marks' is judged as it must be"
  M10. `tests/fakes/model.py`, condition is `MODE == "marks" and "turn" not in named`, so only records with a lone id are marked: killed by the new check
  M11. `tests/fakes/model.py`, one pair of asterisks around name and id together (`**name `+"`id`"+`**`): killed by the new check
  M12. `tests/acceptance.sh`, `tr -d '\140*'` changed to `tr -d '\140'`, so asterisks are kept: killed by "the run 'marks' is judged as it must be"

## 9. Deviations

- **`To be written`** is not among the things that D25 lists (Q1).
- **The five ends are not listed again in `MESSAGES.md`.** They stand in "When to stop" in the skill, and the
  section points there, so that each is said once.
- `tests/fakes/` is named in the brief and does not change.

Built otherwise than above:

- README, "When a run ends without a stop": the paragraph also says that parked steps of earlier runs are
  listed (Q2) and that the message names a row of `PLAN.md` still to be written (Q1). "the answer is recorded"
  reads "an answer that settles it is recorded", since `round-cap.sh approve` refuses more rounds while the
  marker exists and an unclear answer settles nothing. "but it starts none" reads "but the answer starts none".
- `skills/step/SKILL.md` and `README.md`, "Stops and answers by message": the lines after the new words are
  wrapped again. No other words changed there.

## 10. Out of scope

- A record of the message, so that a session that died could send it later.
- How many choices taken in dark mode wait for a review: the reply to "off" says so, and D25 does not list it.
- Polling, or a schedule that starts runs.
- The trial of answers with a real model, and the release: the operator's.

## Document claims

`README.md`:

- "What is in it", `/step-loop:step`: with `stops_to` set, it sends each stop, and word that a run has ended,
  by message too.
- "Per-repository settings", `stops_to`: the address that stops, and word that a run has ended, go to and that
  answers come from.
- "Steps that are not ready": if every eligible step is held back, the run ends and names each with its reason,
  with `stops_to` set by message too.
- "Stops and answers by message", first paragraph: a run that ends without a stop tells you so.
- the same section, "When a run ends without a stop": with `stops_to` set, whatever the reason, one message:
  why it ended, what it merged, which steps are parked (from earlier runs too) with the ids of their open
  stops, which are held back and why, and any row of `PLAN.md` still to be written.
- there: a run that found nothing to do sends one too.
- there: it asks for nothing. A stop that it lists can be answered by the stop's id; an answer that settles it
  is recorded, the next run goes by it, and the answer starts no run.
- there: a run that ends with a stop sends the stop alone.
- there: if the send tool does not confirm the message, the session says so and leaves it at that; a session
  that is cut off sends nothing.
- there: the message tells you that nothing runs any more; silence does not prove that something still does.
- "An example", item 6: after step 07 only step 04 is left, held back; the run ends and the keeper gets the
  message shown.
- "An example", item 8: step 04 is still held back, so that run ends too; its message says that 06 is merged
  and nothing is parked.
- "What has been checked": step 11's second commit is shown only by pull request 26, since the merge is a
  squash.
- there: of 0.4.0, steps 06 to 11 never reached a narrow recheck that fails; all six passed.
- there: of 0.5.0, the message when a run ends has not run in a live loop.

`skills/step/MESSAGES.md`:

- "The keys": `stops_to` is where stops and the end of a run go; only its answers count.
- "The end of a run": the whole section (new).
- "Acting on an answer", "A Decisions row": if no step follows, the run's report and its message say that the
  row is still to be written.
- "Acting on an answer", "To park the step": if there is no next step, the run ends; its report and its message
  say that the row still has to be set to `parked`.

`skills/step/SKILL.md`:

- the paragraph on reading `MESSAGES.md`: it also adds to the end of a run.
- "When to stop": with `stops_to` set, an end without a stop also goes out as a message.

`skills/init/SKILL.md`:

- "The optional group", `stops_to`: each stop goes to the address, and so does word that a run has ended
  without one; an answer from it that names a stop settles that stop like one at the terminal.
- Part 4, "It stops and asks on": with `stops_to`, it says by message when a run ends without a stop.
