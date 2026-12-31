# Step 13: `/step-loop:whats-new` and version 0.5.1

The brief can be met. No Decisions row changes and there is no patch file. Two small questions for the
operator (Q1, Q2), each planned as recommended; neither blocks the build. Line numbers are those of `5b1d98a`.

## Questions for the operator

**Q1. What remembers that a change was turned down?** The brief says that it "is not offered again for that
version", and also that the version line is written only with the operator's yes.

- A: the version line alone. With it, the next run begins after that version, so nothing from before comes
  back. If the operator says no to the line, everything comes again, and the command says so when it asks.
- B: a second record of what was turned down, in `STEP-LOOP.md` or under `unattended_log`.

Recommended: **A**. B is a second thing to keep right, and D27 speaks of one line. Confidence: high. Reversing
it: a paragraph in the new skill, a part of the script and its test.

**Q2. Must every release have upgrade notes from now on?** The test on the real README is red if the version in
`plugin.json` has no section "Upgrading to X.Y.Z".

- A: yes, if only a line that says that nothing changed.
- B: no. The script says `no notes for: X.Y.Z` either way, and nobody is told before a release that they were
  forgotten.

Recommended: **A**. The command is worth as much as the notes. The cost: a release with a new version number
needs a section in the README, or the gate is red. Confidence: high. Reversing it: one check in
`tests/whats-new.sh` and a sentence in the README.

## 1. Outcome

After an update of the plugin the operator types `/step-loop:whats-new`. A script compares the line `set_up_for`
in `STEP-LOOP.md` with the installed version and prints the upgrade notes between the two from the installed
README. The skill tells what is new, checks what has to be put right, offers changes one at a time, and at the
end writes the line, all of it only with a yes. Init writes the same line. The loop never reads it. The plugin is
at 0.5.1.

## 2. Findings

Checked on Linux, 2026-12-31, with Claude Code 2.1.358, Python 3.13 and scratch copies since deleted. I built the script
(110 lines) and a test (33 checks, 2.3 seconds) as a prototype; the design below is that prototype.

- **`start.py` can read the line.** `setting(text, key)` reads the front matter only, takes a remark after the
  value and quotes round it, and refuses a key that is there twice. `progress.py`'s `setting` also reads the prose; do not
  use it. Importing `start.py` runs nothing.
- **An installed plugin has the README.** The cache of a marketplace install holds the whole repository, `README.md`
  and `.claude-plugin/plugin.json` included.
- **Notes exist for 0.5.0 and 0.4.0 only** (README 790 and 824). `### Upgrading to X.Y.Z` is the heading, the
  newest stands first, and the next `## ` ends the last one. README has no `#` heading inside them, but a code block
  could, so the script skips code blocks.
- **The script cannot know that a version between two others has no notes**, since there is no list of versions. It can
  say so for the installed one.
- **`progress.py resume`** changes nothing and always exits 0. Its first line is `place: <word>`. Tried: `none` on a clean
  integration branch, and with untracked files only; `ask` with a changed tracked file and no step; `plan` on a fresh `step-*`
  branch. A parked step gives `none` once the integration branch is checked out.
- **A file without the line was set up by 0.5.0 or an older version**, or written by hand. Keys that tell the version, from
  the forms at the tags: 0.4.0 brought `full_recheck_paths`; 0.5.0 only the optional group. The notes and init's text name them,
  so the skill needs no list.
- **No rule stops the loop at a key that it does not know**, in 0.5.0 either: `skills/step/SKILL.md` 31-35 is about required keys
  and wrong values. So the line harms nobody who runs an older plugin on the same repository.
- **The CLI, with a scripted stand-in for the model.** With `disable-model-invocation: true`, `claude -p "/step-loop:whats-new"`
  loads the skill and fills in `${CLAUDE_PLUGIN_ROOT}`; the Skill tool refuses `step-loop:whats-new`, and the skill is
  not in the list that the model gets. With prompts off the script ran and init's file could be read. In the mode `default`
  running the script needs approval, which is fine: somebody is at the terminal.
- `claude plugin update --help`: "Update a plugin to the latest version (restart required to apply)". So a session goes on with the
  version it started with, and the command run there compares with the old one. The skill has to say that.
- `claude plugin validate .` passes with the new skill and version.
- The installed plugin here is 0.4.0, so the README's sentence that 0.5.0's instructions have not run in a live loop stays true
  while this step is built. From `d110cde` to `5b1d98a` only `README.md` and `PLAN.md` changed.
- Dead end: a fixture README whose versions stand newest first. A script that never sorts passes on it.

Not checkable here: how a session follows the new text (D10); bash 3.2, BSD tools, gawk and Python 3.9 (this machine has mawk and
Python 3.13).

### Every place that the command, the line or 0.5.1 makes incomplete or false

| Where | Now | What it is to say |
|---|---|---|
| `README.md` 15 | "The commands are `init`, `step` and `dark`" | `/step-loop:whats-new` too |
| `README.md` 30-36 | four commands in the block | a line for `/step-loop:whats-new` |
| `README.md` 38 | "Those three skills run only when you type them" | four |
| `README.md` 46-63 | the table of components | a row for the skill and one for `scripts/whats-new.py` |
| `README.md` 67-69 | "written by `/step-loop:init` ... none of them writes it" | `whats-new` writes there what the operator accepts |
| `README.md` 71-98 | the key table | a row `set_up_for`, **first**: 818-820 say that the new keys of 0.5.0 stand "from `stops_to` down" |
| `README.md` 365-373 | what needs `python3` | `/step-loop:whats-new` too |
| `README.md` 783-789 | versions | the command, and that every version has notes here |
| `README.md` 818 | "`/step-loop:init` offers the new keys as one group" | `whats-new` offers them too |
| `README.md` 848 | "`/step-loop:init` proposes the first two" | `whats-new` too |
| `README.md` 944 | "For 0.5.0, at commit `d110cde`, since which only this README has changed" | false with 0.5.1; see 4.5 |
| `README.md` 954-979 | what was not tried live | the new skill |
| `README.md` 981-1021 | the tests | `tests/whats-new.sh` |
| `skills/init/SKILL.md` 3 | when to run it | after an update there is `whats-new` |
| `skills/init/SKILL.md` 20-25 | a revision | the line in a revision; `whats-new` first |
| `skills/init/SKILL.md` 145-190 | the form | the line, below `step_loop` |
| `skills/init/SKILL.md` 217 | after the form and the paragraph on sandbox rules | what the line is: the one place for both skills |
| `skills/agent-start/SKILL.md` 23-24 | "Never call `step`, `dark` or `init` with the Skill tool" | `whats-new` too |
| `examples/sandy.STEP-LOOP.md` 4 | the form without the line | the line, `0.5.1` |
| `.claude-plugin/plugin.json` 3 | `0.5.0` | `0.5.1` |

Right as they are: `README.md` 105-113, 799, 801-802, 808, 861-878, 904-905 and 907-942 (925 and 935 tell what was tried then);
`skills/dark/SKILL.md`; `skills/agent-dark/SKILL.md`; all of `skills/step/` and `agents/`.

## 3. Files

| File | Purpose |
|---|---|
| `scripts/whats-new.py` | new: picks the notes |
| `tests/whats-new.sh` | new; `tests/run.sh` finds it by itself |
| `skills/whats-new/SKILL.md` | new: the command |
| `skills/init/SKILL.md` | the version line |
| `skills/agent-start/SKILL.md` | one word (table above) |
| `README.md`, `examples/sandy.STEP-LOOP.md`, `.claude-plugin/plugin.json` | as in the table |

Nothing to regenerate. Leave alone: the other scripts, `skills/step/`, `skills/dark/`, `skills/agent-dark/`, `agents/`, `hooks/`,
the existing tests and fakes, `STEP-LOOP.md`, `.github/`. `PLAN.md` and `COUNT.jsonl` are the orchestrator's. This repository's own
`STEP-LOOP.md` gets no line from this step: it is the operator's.

## 4. Interfaces

### 4.1 The line

A key in the front matter of `STEP-LOOP.md`, directly below `step_loop`:

    set_up_for: 0.5.1                # the plugin version this file was last set up for

`X.Y.Z`, three whole numbers without a leading zero; quotes and a remark are allowed.

### 4.2 `scripts/whats-new.py`

    whats-new.py [--since X.Y.Z]

Python 3.9, no packages. Set `sys.dont_write_bytecode` first, then take `setting` and `SETTINGS` from `start.py`, and `Refused`, `line` and
`show` from `progress.py`. It writes nothing. The plugin is the directory above the script's own (`realpath`), and `plugin.json` and
`README.md` come from there, never from the current directory. `STEP-LOOP.md` is the one in the working tree at the top of the
current repository.

Output: header lines, a blank line, then the sections, one blank line between them.

    new
    from: 0.4.0
    installed: 0.5.1
    notes: 0.5.1, 0.5.0
    in: <plugin>/README.md

    ### Upgrading to 0.5.1
    ...

| First line | When | Header lines after it | Sections |
|---|---|---|---|
| `new` | the first version is before the installed one | `from`, `installed`, `notes`, `in` | after `from`, up to `installed` |
| `unknown` | the line is missing, there twice, unreadable or no version, and there is no `--since` | `why` in place of `from`, then as above | all up to `installed` |
| `same` | equal | `installed` | none |
| `older` | the installed one is before it | `from`, `installed` | none |

- `from` is `--since` if given, else the line. `--since` goes before the line.
- Newest first, sorted as versions, whatever the order in the README. `notes: none` if there are none.
- If the installed version has no section, `no notes for: <installed>` stands after `notes`.
- `why`: `set_up_for is missing in STEP-LOOP.md`, `set_up_for in STEP-LOOP.md is no version: <value>`, or `setting`'s own reason
  (`set_up_for is in STEP-LOOP.md twice`).
- A section begins at a line `### Upgrading to X.Y.Z` and ends before the next heading of level 1 to 3. `####` belongs to it. No line in a
  code block (between lines that begin with ```` ``` ````, indented or not) is a heading. A heading with something that is no `X.Y.Z`
  begins no section.
- Exit 0 with one of the four first lines. Exit 1, nothing on stdout and `step-loop whats-new: <reason>` on stderr otherwise: `there is no
  STEP-LOOP.md here`, `the plugin's version is no X.Y.Z: <value>`, git's reason, or `cannot tell: <error>`. Any other arguments, a
  `--since` that is no version included: usage on stderr, exit 2.
- As in `start.py`, `reconfigure(errors="backslashreplace")` on both streams.

### 4.3 `skills/whats-new/SKILL.md`

Front matter: `name`, `description` and `disable-model-invocation: true`; no arguments, no `allowed-tools`. Wrap at 96 characters. This text, or one as short that
says the same:

> ---
> name: whats-new
> description: For after an update of the step-loop plugin. Shows what is new since the version that this repository's STEP-LOOP.md was last set up for and what is there but off, checks what has to be put right, and offers changes one at a time. It does not update the plugin, and it commits nothing.
> disable-model-invocation: true
> ---
>
> You show the operator what has changed in the step-loop plugin since this repository was last set up for it, and
> write only the changes they accept. Do not update the plugin, and never commit or push: that is theirs to do.
>
> 1. **Which versions.** Run
>
>        python3 "${CLAUDE_PLUGIN_ROOT}/scripts/whats-new.py"
>
>    and go by its first line. The upgrade notes stand below the header.
>    - `new`: go on with 2.
>    - `same`: say that the repository is set up for the installed version, and name it. Give the command that updates the plugin,
>      `claude plugin update step-loop@sandy-plugins`, and say that a new session has to follow: this one keeps the
>      version it started with, so it does not see an update made since. Stop.
>    - `older`: `STEP-LOOP.md` was last set up for a newer plugin than this session has. Say so, give the same command, and stop.
>    - `unknown`: say why, and ask which version to start from. Propose the newest version of which the file has a key that is new in its notes:
>      the file was set up for that version or a later one. If it has none, propose `0.0.0`, which means all the notes. Give your
>      reason, and say that an older start shows more and misses nothing. Then run the script again with `--since <the answer>` and go by its first
>      line; if that is `same`, only 6 is left.
>    - anything else: give the reason and stop. Without a `STEP-LOOP.md`, `/step-loop:init` comes first.
> 2. **Tell it** in your own words, short, over all the versions together: first what now happens by itself, then what is there but off until it is
>    set. Where a newer version changed what an older one brought, say only how it is now. Say it if a line `no notes for:` is there. A
>    link `#...` in the notes leads into the README that `in:` names.
> 3. **Check** what the notes ask of a repository, here and only by reading: for the line in `.gitignore`, say, whether
>    `git check-ignore -q <unattended_log>DARK` succeeds. Report what is not right, and in one line what you cannot see from here.
> 4. **Is a step in progress?** Run `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/progress.py" resume`. Unless it begins with `place: none`, or if a run of
>    the loop is going on in this session, change nothing and offer nothing. Give its `why`, and say to come back and type this command again once the step
>    is merged or parked, or, if there is no step, once the changes are committed. If a branch other than `integration_branch` is checked out, say
>    before the first change that the loop reads its settings there.
> 5. **Offer the changes, one at a time.** First read `${CLAUDE_PLUGIN_ROOT}/skills/init/SKILL.md`. It says what a key allows and needs, its form,
>    and how to choose a value; do not go through its parts as a setup. The two rules at its top hold here too, and so does its rule on
>    whose words addresses, tools and commands come from (Part 2, item 4). Begin with what 3 found, then take what these notes
>    brought that is off here. For each, say what it changes and what you recommend, ask that one question, wait for the answer, and write the
>    change only on a yes. Keys that need each other are one change. Before the first key of the optional group, ask item 4's own question; a
>    no turns down the whole group. Do not offer again what was turned down. Never change a row of the Decisions table.
> 6. **At the very end, the version line.** Ask whether to set `set_up_for` to the `installed:` version ("The line `set_up_for`" in Part 3 of that
>    file). Say what it does: this command then begins after that version, so what was turned down today is not offered again; without it,
>    everything comes again. Write it only on a yes, also when nothing else was changed. Then show `git diff` and tell the operator what is left
>    for them: the host actions of the keys they took (Part 4, item 3), and to commit the changed files to `integration_branch` and push
>    it. The loop does not start while `STEP-LOOP.md` is uncommitted.

### 4.4 `skills/init/SKILL.md`

- Description, last sentence: "Run once per repository, or again to revise the settings; after an update of the plugin there is
  /step-loop:whats-new."
- The second rule at the top, after "write only what they accept.": "If its `set_up_for` is missing or older than this plugin, say first that
  `/step-loop:whats-new` shows what is new since, and no longer does once a revision has brought the line up to date."
- The form, below `step_loop: 1`: `set_up_for: 1.2.3                # the plugin version this file was last set up for`. A number that is plainly an
  example: "Replace each example value" covers it, and angle brackets would not, because init leaves those.
- After the paragraph on sandbox rules, before the optional group:

  > #### The line `set_up_for`
  >
  > The version of this plugin that the file was last set up for: `version` in `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`, on
  > one line below `step_loop`. `/step-loop:whats-new` begins there, and nothing in the loop needs it. In a revision, write it last, and like any
  > other change only if the operator accepts it.

### 4.5 `README.md`

As the table in section 2, with these texts:

- Component rows. Skill: "For after an update of the plugin. Shows what is new since the version `STEP-LOOP.md` was last set up for, checks what has
  to be put right, and offers changes one at a time. Does not update the plugin, and commits nothing." Script: "Compares `set_up_for` with the installed
  version, and prints the upgrade notes between the two from the installed README."
- Key row: "The plugin version this file was last set up for, written by `/step-loop:init` and `/step-loop:whats-new`. Only the latter goes by it;
  the loop works the same without it."
- "Upgrading and versions", before the first notes:

  > After an update, start a new session and type `/step-loop:whats-new` in each repository that uses the loop. It shows the notes below for every
  > version after the one in `set_up_for`, says what happens by itself and what is there but off, checks what has to be put right, and offers
  > changes one at a time. It writes only what you accept, and leaves the commit to you. While a step is in progress it changes
  > nothing. What you turn down is not offered again once you let it bring `set_up_for` up to date. Each version from 0.4.0 on has a section
  > here, and the command reads them from the installed plugin.

- "### Upgrading to 0.5.1", first of the notes. It must stand by itself, because the command shows it alone:
  - update between steps; the command in a code block; then a new session;
  - **Nothing has to change.** The loop does what 0.5.0 does;
  - "What is new without any change:" the command, and a line `set_up_for` that init writes in a new `STEP-LOOP.md`;
  - nothing new can be turned on;
  - "What to do:" type `/step-loop:whats-new` once. A file from before 0.5.1 has no line, so it asks which version to start from, and writes the
    line at the end if you say yes.
- "What has been checked":
  - 944: "For 0.5.0, at commit `d110cde`; until its release only this README changed after that:". Its two bullets stay.
  - After them, a paragraph on 0.5.1: it adds `/step-loop:whats-new` with its script, a line that init writes and a word in `agent-start`. Nothing in
    `skills/step/`, `skills/dark/`, `skills/agent-dark/`, `agents/`, `hooks/` or the scripts that were there has changed since
    `d110cde`, and the operator's trials were not run again.
  - What was tried of the new skill with the stand-in, if the implementer repeats it on the final text (section 7), with the CLI's version.
  - A list "Of 0.5.1" under "Not tried live": how a session follows `/step-loop:whats-new` (what it proposes, checks, offers and writes), and init's
    new line.
- "Tests": "`bash tests/whats-new.sh`: `scripts/whats-new.py`, which picks the upgrade notes to show, on a made-up plugin and repository, and on this
  README, with the line as init's form has it. No model calls."

## 5. Behaviour and edge cases

- **0.10.0 is after 0.9.0.** Compare tuples of numbers everywhere, for equality too.
- **Notes newer than the installed version** are not shown: a README may already have them.
- **The repository under test may be this one.** It has a `README.md` with the same headings and a `plugin.json` of its own. Only the plugin's count.
- **A missing line is no error.** All the notes are printed with `unknown`, because the proposal needs them; after the answer the script picks again, not
  the agent.
- **`older` writes nothing.** It must not lower the line. This is what somebody sees whose colleague updated first.
- **A checkout with changes to tracked files** gives `place: ask` without a step. The skill then changes nothing either: the diff at the end
  must be its own. The operator commits and types the command again.
- **Broken off in the middle:** the line is written last, so the next run begins at the same version.
- **Nothing accepted** still ends with the question about the line; that is how "turned down" is remembered (Q1).
- **`set_up_for` on a run of the loop:** `skills/step/SKILL.md` stays word for word. Do not add the key to its list of defaults: it would be read on every
  run for nothing.
- **No second copy (D27).** The new skill names no key but `set_up_for`, `unattended_log` and `integration_branch`, says nothing of what a key of the group
  allows, and tells nothing that a version brought.

## 6. Tests

`tests/whats-new.sh`, built like `tests/start.sh` (a temp directory, a `HOME` of its own, `ok`/`FAIL` lines, names with a prefix `W1` to `W10`). The
made-up plugin is a copy of `scripts/` with a `plugin.json` at `0.10.0` and a README whose sections stand **out of order** (0.4.0, 0.10.0, 0.5.0,
0.9.0, `0.6`, 0.11.0), one with a code block that has `## no heading` and `### Upgrading to 0.9.9` in it and with a `####` part, then a `## Another part`. The
made-up repository has its own `README.md` with `### Upgrading to 0.9.5` and its own `plugin.json` at `9.9.9`, and `set_up_for: 0.1.0` in the prose
of `STEP-LOOP.md`. Compare the whole output, not words in it.

| Criterion | Checks | Fake or real |
|---|---|---|
| 1a. Every version after the first up to the second, newest first, as versions | W1: from 0.4.0; from a subdirectory; through a symlink to the script; from `"0.9.0"`, quoted; from 0.5.1, which has no notes | real script and git, made-up plugin |
| 1b. The same version | W2: exactly `same` and `installed` | the same |
| 1c. An older plugin than recorded | W3: 0.11.0, 0.10.1, 1.0.0 | the same |
| 1d. A line missing or no version | W4: missing, empty, `latest`, `0.10`, `0.10.0.1`, `v0.10.0`, twice; each with its `why` and all notes up to 0.10.0 | the same |
| 1e. Notes missing for a version | W6: installed 0.10.1: from 0.9.0 the notes of 0.10.0 and `no notes for`; from 0.10.0 `notes: none` | the same |
| 1f. The notes come from the installed plugin's README | W1 (the repository's own README and `plugin.json` differ) | the same |
| 1g. On the real one | W10: `--since 0.0.0` on this checkout gives every section of `README.md` (compared with a slice made by `sed`, from the first `### Upgrading to` to the next `## `), the first being the version in `plugin.json`; `--since 0.4.0` has 0.5.0's and not 0.4.0's | real README and `plugin.json` |
| 1h. (added) `--since` | W5: goes before the line; the installed version gives `same`; five wrong uses give exit 2, usage and no output | real script |
| 1i. (added) Refusals | W7: no `STEP-LOOP.md`; a plugin version `1.0`; a plugin without `README.md` (`cannot tell:`); exit 1, no output, the reason | real script |
| 1m. (added) An unprintable character does not stop the output | W11: with an ASCII stream, a note with `\u2192` in it comes out as an escape; the same for stderr, which only a caller of `main` can make strict | real script |
| 1j. (added) It writes nothing | W8: `git status` of the repository and the files of the plugin are the same after all cases, no `__pycache__` | real script |
| 1k. (added) What init and the example write is what the script reads | W9: the one line `set_up_for:` in init's form, with 1.2.3 replaced by the real version, gives `same`; with `examples/sandy.STEP-LOOP.md` as `STEP-LOOP.md` the first line is neither `unknown` nor missing | text of the skill, real script |
| 1l. (added) The command in the skill works | W9: the one indented line with `whats-new.py`, taken from `skills/whats-new/SKILL.md` and run with `CLAUDE_PLUGIN_ROOT` set to this checkout, exits 0 | the same |
| 2. Only typed; the description | *(reading)* the front matter; the trial in section 7 | real CLI, stand-in model |
| 3. The same version; a missing line | *(reading)* item 1 | text; unverified live |
| 4. By itself apart from off; checks; only what is not right | *(reading)* items 2 and 3 | text |
| 5. One change at a time, only what is accepted, not offered again, whose words, the line at the end, no commit | *(reading)* the first paragraph, items 5 and 6; init's Part 2, item 4 | text |
| 6. Nothing during a step | *(reading)* item 4; `progress.py resume` as in section 2 | text; the script is real |
| 7. Init writes the line; the loop does not need it | *(reading)* 4.4; `grep -rn set_up_for skills/step skills/dark skills/agent-dark skills/agent-start agents hooks scripts` finds `scripts/whats-new.py` alone | text |
| 8. No second copy | *(reading)* the new skill against section 5's last item; "what the line is" stands in init alone | text |
| 9. 0.5.1, and `validate` passes | `plugin.json`; `claude plugin validate .`; W10 | real |
| 10. The README | *(reading)* 4.5 and the table in section 2, line by line; `git diff d110cde` for the claim on what has not changed | text and real data |

No test that searches for wording. No existing test changes.

## 7. Verification

    bash tests/whats-new.sh         # focused, 2 to 3 seconds
    bash tests/run.sh               # the gate: 13 run
    claude plugin validate .
    git diff 5b1d98a --stat         # section 3's files, this plan, and the orchestrator's PLAN.md and COUNT.jsonl
    git diff --stat d110cde -- skills/step skills/dark skills/agent-dark agents hooks scripts tests   # the two new files alone
    grep -rn '0\.5\.\|three skills\|step-loop:init' README.md skills agents examples .claude-plugin
    awk 'length > 96 && !/^\|/' README.md skills/whats-new/SKILL.md      # the description alone

The trial with the real CLI, about a minute, on a copy: serve a fixed list of tool calls with the HTTP part of
`tests/fakes/model.py` (load it as a module and replace its `play`), and run `claude -p --plugin-dir <copy>` with `env -i`, a `HOME` and `TMPDIR` in the
scratch directory, `ANTHROPIC_BASE_URL=http://127.0.0.1:<port>` and `ANTHROPIC_API_KEY=x`. Never pass the session's own credentials. Cases: the prompt
`/step-loop:whats-new` loads the skill with the path filled in, the script runs, and the Skill tool refuses `step-loop:whats-new`.

macOS shows only after the merge; give the latest `macos` result in the step's report.

## 8. Mutations

On copies. All but M19 and M27 were tried on the prototype and were red.

In `scripts/whats-new.py`:

- M1. compare versions as text: W1
- M2. drop the upper bound (0.11.0 is shown): W1
- M3. leave out the installed version itself: W1
- M4. drop the lower bound: W1
- M5. count the first version in: W1
- M6. oldest first: W1
- M7. the README's order in place of sorting: W1 and W4 (needs the fixture out of order)
- M8. no `older`: W3
- M9. no `same`: W2
- M10. do not check the form of the line: W4
- M11. `re.match` in place of `re.fullmatch` for it: W4, `0.10.0.1`
- M12. a missing line counts as up to date: W4, missing
- M13. leave out `why`: W4
- M14. leave out `no notes for`: W6
- M15. read `README.md` from the current directory: W1
- M16. read `plugin.json` from the current directory: W1
- M17. do not skip code blocks: W1
- M18. a section ends only at the next `### `: W1; or already at `####`: W1
- M19. read the line with `progress.py`'s `setting`, which sees the prose: W4, missing
- M20. ignore `--since`, or take it only when the line is missing: W5
- M21. do not check `--since`: W5
- M22. do not go to the top of the repository: W1, from a subdirectory
- M23. do not look for `STEP-LOOP.md`: W7
- M24. do not check the plugin's version: W7
- M25. leave out `sys.dont_write_bytecode`: W8

Elsewhere:

- M26. another key name in init's form, or in the example: W9
- M27. another script name or path in the command of `skills/whats-new/SKILL.md`: W9
- M28. `plugin.json` still at `0.5.0`: W10
- M29. no section for 0.5.1 in the README, or a heading in another form, for 0.4.0 too: W10

The text of the two skills and the README is instruction or documentation: nothing to mutate.

### Frozen after round 1, tree 5b1699092e90cb665592f74ff694f5957ea0d40b

All were run with `bash tests/whats-new.sh` on a copy. 62 generated, 62 run, 52 killed, 10 survived. In M1 to M25 and M30 to M55 the file is `scripts/whats-new.py` unless another is named.
  M1. `version()` returns the text parts, not ints: killed by W1
  M2. upper bound `one[0] <= installed` dropped: killed by W1
  M3. `<= installed` made `< installed`: killed by W1
  M4. lower bound dropped: killed by W1
  M5. `one[0] > first` made `>=`: killed by W1
  M6. `reverse=True` made `False`: killed by W1
  M7. sort key made a constant (README order): killed by W1, W4
  M8. `older` branch made `if False`: killed by W3
  M9. `same` branch made `if False`: killed by W2, W5
  M10. `recorded()` does not check the version's form: killed by W4
  M11. `re.match` for `re.fullmatch` in `version()`, first three parts taken: killed by W4 `0.10.0.1`
  M12. a missing line returns `same`: killed by W4 missing
  M13. `why:` left out of the `unknown` header: killed by W4
  M14. `no notes for:` not printed: killed by W6
  M15. README.md read from the current directory: killed by W1
  M15b. README.md read from the top of the repository: killed by W1
  M16. `plugin.json` read from the current directory: killed by W1
  M17. `code` always False (code blocks not skipped): killed by W1
  M18a. a section ends only at a level 3 heading: killed by W1
  M18b. a section ends at level 1 to 4: killed by W1
  M19. the line read with `progress.py`'s `setting`: killed by W4 missing, empty, twice
  M20a. `--since` ignored: killed by W5
  M20b. `--since` used only where the line is missing: killed by W5
  M21. `--since` value not checked: killed by W5 usage
  M22. `STEP-LOOP.md` looked for in the current directory, not at the top: killed by W1 subdirectory, W7
  M23. check that `STEP-LOOP.md` exists made `if False`: killed by W7
  M24. check of the plugin's version made `if False`: killed by W7
  M25. `sys.dont_write_bytecode` line removed: killed by W8
  M26a. `skills/init/SKILL.md`, key in the form renamed `set_up_to`: killed by W9
  M26b. `examples/sandy.STEP-LOOP.md`, key renamed `set_up_to`: killed by W9
  M27a. `skills/whats-new/SKILL.md`, script named `whatsnew.py`: killed by W9
  M27b. `skills/whats-new/SKILL.md`, directory `script/`: killed by W9
  M28. `.claude-plugin/plugin.json` back at 0.5.0: killed by W9, W10
  M29a. `README.md`, heading "Going to 0.5.1": killed by W10
  M29b. `README.md`, the 0.4.0 heading at level 2: killed by W10
  M29c. `README.md`, heading "Upgrading to v0.5.0": killed by W10
  M30. `KEY = "setup_for"`: killed by W1
  M31. code fence test without `lstrip()` (indented fence missed): killed by W1
  M32. no blank line before each section (`out += rows`): killed by W1
  M33. `NUMBER = r"[0-9]+"` (leading zeros allowed): killed by W4 `0.010.0`
  M34. `return 1` in `main` made `return 0`: killed by W7
  M35. usage `return 2` made `return 1`: killed by W5
  M36. the `in:` line not printed: killed by W1
  M37. heading matched with `re.match`, not `re.fullmatch`: killed by W1
  M38. any `#` to `###` ends a section, without a space or end of line after it: killed by W1
  M39. `row = row.rstrip()` removed in `sections()`: survived (note; the plan does not promise it)
  M40. `stream.reconfigure(errors="backslashreplace")` made `pass`: survived (BLOCKING 2)
  M41. `os.path.realpath(__file__)` made `abspath`: survived (BLOCKING 4)
  M42. `from:` left out of the `older` header: killed by W3
  M43. `show(value)` made `value` in the `is no version` reason: survived (note)
  M44. `installed:` left out of `same`: killed by W2, W5
  M45. after a successful report, a newline is appended to `STEP-LOOP.md`: killed by W8
  M46. trailing blank rows of a section kept: killed by W1
  M47. a missing plugin README read as empty text, not refused: survived (the same gap as BLOCKING 3)
  M48. `examples/sandy.STEP-LOOP.md`, value `0.4.0`: survived (note; W9 allows `new` on purpose)
  M49. `skills/init/SKILL.md`, the line there twice in the form: killed by W9
  M50. `skills/whats-new/SKILL.md`, `${PLUGIN_ROOT}` for `${CLAUDE_PLUGIN_ROOT}` in the script's command: killed by W9
  M51. `except Exception` in `main` made `except Refused`: survived (BLOCKING 3)
  M52. `errors="replace"` removed from `read()`: survived (note; the plan does not promise it)
  M53. `show(f"cannot tell: {error}")` made `"failed"`: survived (BLOCKING 3)
  M54. code fence only where the row is exactly three backticks (`row.strip() == "```"`): survived (BLOCKING 1)
  M55. `from:` in the `new` header not the version: killed by W1

## 9. Deviations

- **Changes that are not committed also hold the command back** (item 4), not only a step in progress. The brief asks for the latter; `resume` answers both in
  one word, and a mixed diff would make it hard to see what was accepted.
- `skills/agent-start/SKILL.md` is not in the brief's Build list. One word there would be incomplete.
- The test makes notes for every new version a duty (Q2).
- Nothing is recorded besides the version line (Q1).

Made while building:

- Skill item 1: after `--since`, a `same` leaves items 4 and 6, not 6 alone, or the line could be written
  while a step is in progress. Item 6 therefore names init's file by its path.
- Skill item 1: `older` is worded by `from:`, so it also fits an answer to "which version" that is newer
  than the plugin. The proposal says where to read which keys are new.
- Skill item 4: "do not go on to 5 or 6" is said outright, and the sentence is reworded.
- The script's `why` for an empty line ends `is no version: it is empty`.
- `tests/whats-new.sh`: the made-up README has `0.9.0` directly before `## Another part` (with the plan's order, a
  script that ends a section only at `###` stays green), and also a level-1 heading, `0.7.0.1` and an indented
  code block. W4 also tries `0.010.0`, W7 a directory that is no repository.
- W10 also checks that the list of notes ends with 0.5.0 and 0.4.0: with the 0.4.0 heading at level 2 (M29),
  the script and the `sed` slice stop at the same line, and nothing was red.
- README: "What has been checked" also says that `tests/whats-new.sh` was not among the tests of `d110cde`;
  "Upgrading and versions" also names uncommitted changes to tracked files; the paragraph on `python3` is
  rewrapped.
- After verify round 1: the made-up README has a fence with a language and a `#` line; W1 runs the script through
  a symlink; W7 runs it without the plugin's `README.md`; W11 is new. Its stderr half calls `main` with a strict
  stderr, because Python gives stderr `backslashreplace` itself and no command line can show the difference.

## Document claims

`README.md`:

- Introduction (quoted block): the commands include `/step-loop:whats-new`.
- "Install": `/step-loop:whats-new` is "after an update: what is new, and what to change"; four skills run only
  when typed.
- "What is in it": the rows for `/step-loop:whats-new` and `scripts/whats-new.py`.
- "Per-repository settings": the loop's skill and the agents do not write `STEP-LOOP.md`; `/step-loop:whats-new`
  writes there only what you accept; the row `set_up_for`.
- "The count" (the last paragraph, on `python3`): `/step-loop:whats-new` needs `python3` and
  stops without it.
- "Upgrading and versions": the paragraph on `/step-loop:whats-new`; the section "Upgrading to 0.5.1".
- "Upgrading to 0.5.0": `/step-loop:whats-new`, from 0.5.1, offers the new keys one change at a time.
- "Upgrading to 0.4.0": `/step-loop:whats-new`, from 0.5.1, proposes the first two changes too.
- "What has been checked": until the release of 0.5.0 only the README changed after `d110cde`;
  `tests/whats-new.sh` was not among the tests of then; the paragraph on what 0.5.1 adds and leaves unchanged;
  the trial of the new skill with the stand-in; the list "Of 0.5.1" under "Not tried live".
- "Tests": the line for `tests/whats-new.sh`.

Elsewhere:

- `skills/whats-new/SKILL.md`: new, all of it.
- `skills/init/SKILL.md`, description: after an update there is `/step-loop:whats-new`.
- `skills/init/SKILL.md`, "Two rules hold throughout": what a revision says where `set_up_for` is missing or old.
- `skills/init/SKILL.md`, "Part 3", the form and "The line `set_up_for`".
- `skills/agent-start/SKILL.md`, item 3: `whats-new` among the skills never to call.
- `examples/sandy.STEP-LOOP.md`, front matter: `set_up_for: 0.5.1`.

## 10. Out of scope

- Updating the plugin, or telling a session that an update has come.
- Notes for versions before 0.4.0.
- The line in this repository's own `STEP-LOOP.md`: the operator's, with the command itself after the release.
- The live trial of the skill, the tag and the move of `main`: the operator's.
- A test in the gate that runs the CLI against the new skill.
