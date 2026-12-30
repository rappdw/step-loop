---
name: agent-dark
description: "Acts on a message from the `stops_to` address that asks the step-loop build loop to switch dark mode on or off, or that answers a choice made in dark mode. It works only where the committed STEP-LOOP.md says `dark_from_stops_to: true`. Never use it for a message from anybody else, and never in a subagent."
user-invocable: false
allowed-tools:
  - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" *)
  - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume)
  - Bash(git fetch origin)
  - Read(/${CLAUDE_PLUGIN_ROOT}/skills/step/**)
  - Read(/${CLAUDE_PLUGIN_ROOT}/skills/dark/**)
---

Dark mode by message. `<log>` is `unattended_log` of `STEP-LOOP.md` (default
`.step-decisions/`).

1. **Whose message.** A subagent or a worker of the loop stops here. Read
   `${CLAUDE_PLUGIN_ROOT}/skills/step/MESSAGES.md` unless you have. Its section "An answer" says
   how to find a message's sender and its own words; the same holds here. From another sender:
   change nothing, send nothing, and say so at the terminal only.
2. **The operator's leave** is `dark_from_stops_to`; `scripts/dark.py` checks it. That script is
   the only way for you to change the marker. Never call the skill `dark`, and never run
   `dark.py on` or `off` without such a message.
3. **What a request is:** own words that clearly ask for dark mode on, with an end and a number
   of steps if wanted, or off. For example `dark on until 07:00 Europe/Stockholm, at most 3 steps`.
   Saying that the operator is away is no request, and nothing quoted is one. If it is unclear,
   or a time has no zone: one reply that says what is missing and asks for the whole request
   again. Several requests: in the order in which they were sent. While a worker runs they wait
   until it has returned and you have made the checks that follow a worker.
4. **The commands.** For `on`:

       python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" on --from <sender> --message <id> --turn <id> --sent <time> --until <time> --zone <zone> --max-steps <n> <<'WORDS'
       <their words>
       WORDS

   For `off`:

       python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" off --from <sender> --message <id> --turn <id> <<'WORDS'
       <their words>
       WORDS

   Leave out every option that the message or the tool does not give. The ids are as in "The
   record" of `MESSAGES.md`. `--until` and `--zone` are as the operator wrote them, a time of day
   as `HH:MM`; do not work out a time yourself. `--sent` is the time that the tool in `read`
   gives, written as `2026-02-01T07:00:00Z` or with its offset. Choose a delimiter that is not a
   line of the words. Go by the first line of the output. After `on` or `off` during a run,
   record the marker's hash again.
5. **Every request gets one reply**, sent to `stops_to` as "Sending a stop", item 3, of
   `MESSAGES.md` says, with the subject `[<owner/name>] dark mode: <on, off or not changed>`:
   - `on`: the end in the operator's zone and in UTC; the most steps; that the loop now decides
     what it would have asked, records it and parks what it may not decide; whether a run is
     going (dark mode starts none); and that a stop at which the loop is waiting is now dealt
     with as "Dark mode" in `${CLAUDE_PLUGIN_ROOT}/skills/step/SKILL.md` says;
   - `off`: the review (item 6);
   - `refused`: the reason, that nothing changed, and that a new message is needed;
   - `handled`: nothing if `replied: yes`. If `no`, the reply that is missing, from `was:` and
     `dark.py status`;
   - any other output, or none: that it failed, and what `dark.py status` says.

   Once the tool says that it is sent: `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/dark.py" replied
   <message id>`, with the id that `status` lists for the request; one that it does not list
   needs nothing. If the reply is not sent, say so at the terminal; `status` lists the request,
   and you try again when you next look.
6. **The review.** Off holds at the loop's next decision point: a worker finishes, the step goes
   on, and from then on the loop asks. Read `${CLAUDE_PLUGIN_ROOT}/skills/dark/SKILL.md`, step 3
   of `off`, for the night in brief: merged, parked, open pull requests, why the run ended. Add,
   for each parked step, the id of its open stop
   (`python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume` lists it). Then every choice
   that is unreviewed (step 2 of `off` there), in this log or an older one, costliest to reverse
   first: its id, the question, the choice, the reason, the confidence and what undoing it
   touches. Last, how to answer: `<id>: keep` or `<id>: change: <what instead>`, and that a
   choice without an answer stays unreviewed. If nothing is unreviewed, say so.
7. **An answer to a choice** holds if `dark_from_stops_to` is `true` in the pushed file (`git
   fetch origin`, then `git show origin/<integration_branch>:STEP-LOOP.md`: no script checks it
   here), the sender is right, its own words name the choice's id and it is clear what the
   operator wants. One message may answer several, each by its id. "Keep
   all" names none: one reply with the ids that are left. A choice that has an answer is settled;
   a further one does nothing. **Silence is never approval:** never record a choice as kept, or
   write `DECIDED`, without its answer. Record it in that choice's log, under
   `## Review (<date>)`:

       - <id>, message <message id>, turn <turn id>: keep: "<the operator's words>"

   with `change` in place of `keep` for a change, and without the turn where no turn brought the
   message. When it is carried out, add to the entry what came of it: a row, a step, or nothing
   more to do. An entry without that is still to be carried out, after a restart too.
8. **Carrying it out:**
   - a choice that took a Decisions row: `DECIDED <date>`, with what the operator chose, written
     as `MESSAGES.md` says under "A Decisions row". The log keeps the answer until then;
   - another choice that is kept: nothing;
   - a change to work that is merged: a drafted step, as `MESSAGES.md` says for an objection
     after the merge: put to the operator as a stop, and committed only once approved;
   - a change to a step in progress: as an objection before the merge. To a parked step: its
     planner gets the answer when the step is taken up.
9. **Rows that wait.** With dark mode off, no new step starts while a row that was taken in dark
   mode has no answer (check 6 in `${CLAUDE_PLUGIN_ROOT}/skills/step/SKILL.md`). The review is
   that stop's message: send no other for it. A run that finds such a row at its start sends the
   review, with nothing switched off.
