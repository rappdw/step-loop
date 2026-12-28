---
# step-loop settings for this repository. This is the operator's file: no step,
# and no agent of the loop, edits it. /step-loop:step stops if it changes during a run.
step_loop: 1
gate: "bash tests/run.sh"
focused_test: "bash tests/<name>.sh"
integration_branch: build
protected_branch: main
ci: required                     # required | none
issues: false                    # true: each step names an issue in PLAN.md
commit_title: "step <NN>: <Title>"
pr_title: "step <NN>: <Title>"
issue_trailer: ""
read_only_paths:                 # never edited by a step; .claude/ and STEP-LOOP.md always are
  - .github/
  - tests/run.sh
rules_file: ""
docs_that_move:
  - README.md
regenerate: []
operator_decisions: []           # besides PLAN.md's Decisions table
process_limit: null
suite_end_markers:
  - "gate: all checks passed"
models:
  planner: opus
  implementer: sonnet
  verifier: opus
  verifier_lite: sonnet          # the reduced verifier for lite steps
tier_limits: {lines: 150, files: 6}
trivial_paths: ["README.md", "examples/**"]   # skill and agent files are Markdown too, but they are the product
test_paths: ["tests/**"]
fingerprint_ignored_paths: []
unattended_log: .step-decisions/  # gitignored: the dark-mode marker and decision logs
---

# Step loop: settings for this repository

These settings are read by the `step-loop` plugin's `/step-loop:step` skill and its
planner, implementer and verifier. They can add rules to the loop, never loosen it.

## Sandbox rules

- The loop that builds this repository is the installed plugin under
  `~/.claude/plugins/`. Never edit it, and never take it for the code being changed:
  the code is in this checkout.
- `.git/config`, `.git/hooks/` and `.git/info/` are read-only here. Push with
  `git push origin <b>:<b>`, without `-u`. Tests that need git configuration set it
  in a throwaway repository.
- `/tmp` is held in memory and limited to 1 GB. Work in the session's scratch
  directory and delete what you made.
- `tests/run.sh` finds new `tests/*.sh` and `tests/*.py` files by itself, so a step
  that adds a test does not need to change it.

## Platform caveats

- `claude -p` is not logged in here, so `tests/acceptance.sh` cannot run, and neither
  can any live check of how a skill, an agent or a hook behaves in Claude Code.
- macOS cannot be tested here. The `macos` workflow runs the gate there, with its
  bash 3.2 and BSD tools, only after a merge to `build`, and does not hold up a merge.
  Write scripts and tests that work on both, list macOS as unverified, and give the
  latest finished `macos` result in each step's report. It must be green on `build`
  before a release.

## Notes

- This repository is public. Nothing committed names a private project or repeats
  what was found in one.
- `tests/fingerprint.sh` prints two `fatal:` lines on purpose, from its fail-closed
  cases.
- The marketplace follows `main`, so what reaches `main` reaches users. Steps stop at
  `build`; the operator releases.
