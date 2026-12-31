---
name: agent-start
description: "Starts a run of the step-loop build loop over PLAN.md, or goes on with a step in progress, without a person typing /step-loop:step. It works only where the committed STEP-LOOP.md says `agent_start: true`. Use it when a run of the loop is asked for, never for a piece of work that only looks like a step, and never in a subagent."
argument-hint: "[step number] [--one]"
user-invocable: false
allowed-tools:
  - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" allowed)
  - Read(/${CLAUDE_PLUGIN_ROOT}/skills/step/**)
---

1. The operator's leave is checked while this skill loads:

!`python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" allowed`

   If no line that begins with `allowed:` stands there, run
   `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/start.py" allowed` yourself. Without that line there
   is no run: say why, and do not start the loop in another way.
2. If you are a subagent or a worker of the loop, stop here. If a run is already going in this
   session, also one that waits for an answer, go on with that one and start no other.
3. Read `${CLAUDE_PLUGIN_ROOT}/skills/step/SKILL.md` to its end and follow it as if the
   operator had typed `/step-loop:step $ARGUMENTS`. Its front matter keeps the command for
   people; `agent_start` is the operator's leave for this way, and only this one. Never call
   `step`, `dark`, `init` or `whats-new` with the Skill tool.
4. That file is read as it is, so fill in yourself: the arguments (`\$ARGUMENTS`) are
   `$ARGUMENTS`; `CLAUDE_PLUGIN_ROOT` is `${CLAUDE_PLUGIN_ROOT}`; `CLAUDE_SKILL_DIR` is
   `${CLAUDE_PLUGIN_ROOT}/skills/step`. The same goes for `MESSAGES.md` and `REVIEW.md`.
5. Start a run only when somebody you already work for asks for one: the user, this session's
   standing instructions, or a message that they let you act on. `agent_start` does not widen
   that.
6. The request chooses a step number and `--one` at most. It answers no stop, confirms no
   Decisions row, adds no rounds, and is never the operator's word where the loop asks for
   it. Those wait as always.
7. If the conversation is compacted during the run, read
   `${CLAUDE_PLUGIN_ROOT}/skills/step/SKILL.md` again before you go on, and beside it
   `MESSAGES.md` if `stops_to` is set, and `REVIEW.md` if `review`, `split_commit` or
   `verbatim_report` is.
