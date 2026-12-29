---
name: dark
description: Turn dark mode on or off for the step-loop build loop, or show its state. In dark mode the operator is away; /step-loop:step decides the choices it would otherwise put to them by taking the recommended option and recording why, parks a step that hits a hard stop and moves on to the next one, and keeps every rail. Turning it off walks the operator through what was decided, one decision at a time.
argument-hint: "on [--until HH:MM] [--max-steps N] | off | status"
disable-model-invocation: true
---

Dark mode for `/step-loop:step`, with the argument `$ARGUMENTS`. Read the argument
as one of `on`, `off` or `status`. Accept `--on`, `-on`, `--off`, `-off` and
`--status` as the same words. With no argument, do `status`. With anything else,
say what this skill accepts and do nothing.

Only the operator starts this skill, by typing it. Claude never runs it, and nothing
creates, edits or removes the dark-mode marker except this skill and, where
`dark_from_stops_to` is `true`, `scripts/dark.py` for a message from `stops_to` (the
skill `agent-dark`).

## Where dark mode lives

Read `STEP-LOOP.md` at the repository root for `unattended_log` (default
`.step-decisions/`). If there is no `STEP-LOOP.md`, tell the operator to run
`/step-loop:init` first and do nothing. Below, `<log>` is that directory.

- **The marker:** `<log>DARK`, a small file of `key: value` lines:

      started: <UTC time, ISO 8601>
      until: <UTC time, ISO 8601>
      max_steps: <N or none>
      log: <log>dark-<started, as YYYYMMDD-HHMMZ>.md

  A line `message: <id>` follows if a message switched it on. `<log>dark.json` holds
  the requests that came by message; leave it alone.

- **The decision log:** the file `log:` names, one per dark session.

`<log>` must be gitignored: `git check-ignore -q <log>DARK` succeeds. If it does
not, stop and tell the operator to add `<log>` to `.gitignore` (`/step-loop:init`
writes that line). The marker and the log are never committed.

## `on`

1. If a marker exists and has not expired, say so, show it, and ask whether to
   replace it. Do nothing until the operator answers.
2. Work out `until`:
   - `--until HH:MM` is the operator's local time. If this machine's time zone
     might not be theirs (a container often runs in UTC), ask which time zone they
     mean. The time is the next one to come: 07:00 typed at 23:00 is tomorrow.
   - Without `--until`, dark mode ends twelve hours after it starts, so that a
     marker the operator forgets cannot make tomorrow's run dark.
   - Store `until` in UTC.
3. `--max-steps N`: the most steps the loop starts while dark. Without it, `none`.
4. Create `<log>` if missing, write the marker, and start the log with a heading:
   `# Dark run, <started> to <until>`, the limits, and the branch and commit
   `<integration_branch>` is at.
5. Tell the operator, briefly:
   - when it ends, in their time zone and in UTC, and the step cap;
   - that `/step-loop:step` now takes the recommended option where it would have
     asked, records each choice, parks a step that hits a hard stop and moves on;
   - what still ends the run: see "What ends a dark run" in `/step-loop:step`;
   - that a permission prompt in the session still waits for someone to answer it,
     so the session's permission settings must already allow what the loop runs;
   - that `/step-loop:dark off` ends it and starts the review.

   If `/step-loop:step` is already running in this session, it picks the marker up
   at its next decision point. Otherwise the operator types `/step-loop:step` next.

## `status`

Show whether dark mode is on: the marker (or that there is none, or that it has
expired), the time left, and, from the log so far, the steps merged, the steps
parked and why, and how many decisions were taken. Change nothing.

## `off`

1. Remove the marker, if there is one. Dark mode is off from here: a loop still
   running in this session stops at its next decision point and asks, as usual.
2. Find the log: the one the marker named, or, if there was no marker, the newest
   `<log>dark-*.md` with a choice that no "Review" section settles. Such a section
   settles the choices that it names by id (a review by message may have settled only
   some); in a log from before the choices had ids, it settles all. If there is no
   such log, say that there is nothing to review and stop.
3. **The night in brief.** From the log, `PLAN.md` and `gh pr list -R "$REPO"`
   (`REPO` is the `owner/name` of `origin`):
   the steps merged (with their pull requests), the steps parked (why, and what
   each needs from the operator), the pull requests left open, why the run ended,
   and how many decisions were taken. Keep it short.
4. **The decisions, one at a time.** Order them by the cost of reversing them,
   highest first, leaving out what is settled. For each, show the record as logged:
   the question, the options and their trade-offs, the choice, why, the confidence,
   and what reversing it would touch. Then ask the operator one question: keep it or
   change it. Never put more than one decision in a single question-tool call. Wait
   for each answer before showing the next.
5. **Write the review into the log** under a "Review (<date>)" heading: for each
   decision, by its id, kept or changed, and for a change, what the operator chose
   instead.
6. **Carry it into `PLAN.md`,** with the operator's OK, on a branch
   `dark-review-<YYYYMMDD>` from `<integration_branch>`:
   - each `DARK` row of the Decisions table that was kept becomes
     `DECIDED <date>`; a row that was changed gets the operator's decision and
     `DECIDED <date>`;
   - each change that undoes work already merged becomes a new `todo` step,
     inserted with a letter suffix after the step that made the choice (`18a`),
     with a short brief that names the decision, the operator's choice, and what
     must change. Draft it; the operator approves it before it is committed.

   Carry also what a message settled and nobody carried out yet.

   Show the diff, then ask before you commit, push
   (`git push origin <branch>:<branch>`) or open the pull request against
   `<integration_branch>`. Merging it is the operator's word too. Follow every rule
   of `/step-loop:step`: never `<protected_branch>`, never a force-push.
7. Say what is next: parked steps that need a host action or a decision, and
   whether `/step-loop:step` can resume.
