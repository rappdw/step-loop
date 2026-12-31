# Step 13a: What the first live try of whats-new showed

Tier: lite.

## Goal

Before 0.5.1 is released: the skill looks a reason up before it gives it, its `.gitignore`
check is right for an `unattended_log` without a slash at its end, the README's notes for 0.4.0
say which documents still get a narrow recheck, and "What has been checked" records the
operator's live try.

## Files

- `skills/whats-new/SKILL.md`: a sentence in the introduction; the command in item 3.
- `README.md`: "Upgrading to 0.4.0" and "What has been checked".

## Acceptance checks

- *(reading)* The skill's introduction says that a reason about how the loop, the gate or a test
  behaves is looked up in the file that decides it, before it is given.
- *(reading)* "Upgrading to 0.4.0" names `trivial_paths`, `docs_that_move` and `steps/`, as
  `narrow` in `skills/step/SKILL.md` and "Narrow rechecks" do, and says that instructions for
  agents in none of them do not count.
- *(reading, and tried with git 2.47.3 in a throwaway repository)* Item 3's command is
  `git check-ignore -q <unattended_log>/DARK`. With `.step-decisions/` in `.gitignore` it
  succeeds for `.step-decisions/DARK` and `.step-decisions//DARK`, with and without the
  directory; the old form for a setting without the slash, `.step-decisionsDARK`, fails.
- *(reading)* "What has been checked" gives the commit and what the live try covered; the list
  "Of 0.5.1" under "Not tried live" gives what it did not.
- `tests/whats-new.sh` passes unchanged.

## Out of scope

- Other places that write `<log>DARK` or `<unattended_log>DARK` (`skills/dark/`,
  `skills/step/`).
- `scripts/`, `tests/`, `skills/step/`, `skills/init/`.

## Document claims

`README.md`:

- "Upgrading to 0.4.0", the second item of "What is new without any change": which paths count
  as documents for a narrow recheck, and that instructions for agents in none of them do not.
- "What has been checked": the paragraph on the operator's live run of `/step-loop:whats-new`.
- "What has been checked", "Not tried live", "Of 0.5.1": what of `/step-loop:whats-new` has not
  been tried, the text of the skill changed since the run included.

`skills/whats-new/SKILL.md`:

- introduction: a reason about the loop, the gate or a test is looked up first.
- item 3: the form of the `git check-ignore` command, right with or without a `/` at the end of
  the setting.
