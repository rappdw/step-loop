---
name: whats-new
description: For after an update of the step-loop plugin. Shows what is new since the version that this repository's STEP-LOOP.md was last set up for and what is there but off, checks what has to be put right, and offers changes one at a time. It does not update the plugin, and it commits nothing.
disable-model-invocation: true
---

You show the operator what has changed in the step-loop plugin since this repository was last
set up for it, and write only the changes they accept. Do not update the plugin, and never
commit or push: that is theirs to do. Before you give a reason that rests on how the loop, the
gate or a test behaves, look it up in the file that decides it.

1. **Which versions.** Run

       python3 "${CLAUDE_PLUGIN_ROOT}/scripts/whats-new.py"

   and go by its first line. The upgrade notes stand below the header.
   - `new`: go on with 2.
   - `same`: say that the repository is set up for the installed version, and name it. Give the
     command that updates the plugin, `claude plugin update step-loop@sandy-plugins`, and say
     that a new session has to follow: this one keeps the version it started with, so it does
     not see an update made since. Stop.
   - `older`: the `from:` version is newer than the plugin that this session has:
     `STEP-LOOP.md` was last set up for a newer one. Say so, give the same command, and stop.
   - `unknown`: say why, and ask which version to start from. Propose the newest version with a
     new key that the file has (the notes, and what they link to in the README that `in:`
     names, say which keys are new): the file was set up for that version or a later one. If it
     has none, propose `0.0.0`, which means all the notes. Give your reason, and say that an
     older start shows more and misses nothing. Then run the script again with
     `--since <the answer>` and go by its first line; if that is `same`, only 4 and 6 are left.
   - anything else: give the reason and stop. Without a `STEP-LOOP.md`, `/step-loop:init` comes
     first.
2. **Tell it** in your own words, short, over all the versions together: first what now happens
   by itself, then what is there but off until it is set. Where a newer version changed what an
   older one brought, say only how it is now. Say it if a line `no notes for:` is there. A link
   `#...` in the notes leads into the README that `in:` names.
3. **Check** what the notes ask of a repository, here and only by reading: for the line in
   `.gitignore`, say, whether `git check-ignore -q <unattended_log>/DARK` succeeds (right with
   or without a `/` at the end of the setting). Report what is not right, and in one line what
   you cannot see from here.
4. **Is a step in progress?** Run
   `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume`. If its first line is not
   `place: none`, or a run of the loop is going on in this session, change nothing, offer
   nothing and do not go on to 5 or 6. Give its `why`, and say to come back and type this
   command again once the step is merged or parked, or, if there is no step, once the changes
   are committed. If a branch other than `integration_branch` is checked out, say before the
   first change that the loop reads its settings there.
5. **Offer the changes, one at a time.** First read
   `${CLAUDE_PLUGIN_ROOT}/skills/init/SKILL.md`. It says what a key allows and needs, its form,
   and how to choose a value; do not go through its parts as a setup. The two rules at its top
   hold here too, and so does its rule on whose words addresses, tools and commands come from
   (Part 2, item 4). Begin with what 3 found, then take what these notes brought that is off
   here. For each, say what it changes and what you recommend, ask that one question, wait for
   the answer, and write the change only on a yes. Keys that need each other are one change.
   Before the first key of the optional group, ask item 4's own question; a no turns down the
   whole group. Do not offer again what was turned down. Never change a row of the Decisions
   table.
6. **At the very end, the version line.** Ask whether to set `set_up_for` to the `installed:`
   version ("The line `set_up_for`" in Part 3 of `${CLAUDE_PLUGIN_ROOT}/skills/init/SKILL.md`).
   Say what it does: this command then begins after that version, so what was turned down today
   is not offered again; without it, everything comes again. Ask also when nothing else was
   changed, and write it only on a yes. Then show `git diff` and tell the operator what is left
   for them: the host actions of the keys they took (Part 4, item 3, of that file), and to
   commit the changed files, if there are any, to `integration_branch` and push it. The loop
   does not start while `STEP-LOOP.md` is uncommitted.
