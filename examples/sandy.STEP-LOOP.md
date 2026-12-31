---
# step-loop settings for this repository. This is the operator's file: no step,
# and no agent of the loop, edits it. /step-loop:step stops if it changes during a run.
step_loop: 1
set_up_for: 0.5.1                # the plugin version this file was last set up for
gate: "bash test/run-tests.sh --host-only"
focused_test: "bash test/run-tests.sh --only host --sections '<sections>'"
integration_branch: build
protected_branch: main
ci: required
issues: true
commit_title: "step <NN>: <Title> (#<issue>)"
pr_title: "step <NN>: <Title> (#<issue>)"
issue_trailer: "Fixes #<issue>"  # PLAN.md's "Which step closes which issue" table decides Fixes or Part of
read_only_paths:
  - .github/
  - .gitmodules
rules_file: CLAUDE.md
docs_that_move:
  - SPECIFICATION.md (and its appendices)
  - SPEC_INTROSPECTION.md
  - docs/guide/ (for what a user sees; a new key or flag needs a row in docs/guide/configuration.md)
regenerate:
  - test/regen-config-docs.sh
  - test/regen-template.sh
  - test/regen-doctor.sh
operator_decisions:
  - CLAUDE.md "Security invariants"
  - CLAUDE.md "Compatibility and versioning"
  - decisions/
process_limit: 512
suite_end_markers:
  - SUITE PASSED
  - SUITE FAILED
  - SUITE COMPLETE WITH SKIPS
models:
  planner: opus
  implementer: sonnet
  verifier: opus
  verifier_lite: sonnet          # the reduced verifier for lite steps
tier_limits: {lines: 150, files: 6}  # a lite step bigger than this runs the full loop
trivial_paths: ["docs/**"]       # a trivial step (no verifier) may change only these
test_paths: ["test/**"]          # editing an existing test here escalates a lite/trivial step
# A step that changes one of these, whatever its tier, runs the full loop, with no
# narrow recheck after that.
full_recheck_paths: []
fingerprint_ignored_paths: []
unattended_log: .step-decisions/  # gitignored: the loop's record, the dark-mode marker, decision logs
# The optional keys for a run without a person are not set here, so all of them are off.
---

# Step loop: settings for this repository

These settings are read by the `step-loop` plugin's `/step-loop:step` skill and its
planner, implementer and verifier. They can add rules to the loop, never loosen it.

## Sandbox rules

This machine is a sandy sandbox.

- Never run `tmux`, `docker`, or `sandy --start`, `--stop` or `--attach`: they share
  the live session's tmux server and kill it. A test that needs them uses the
  suite's stubs.
- One test suite at a time, and no `xargs -P` fan-out: the sandbox has a process
  limit (512 is the figure to plan for, though a given launch may set a different one).
  Do not pass the suite a larger `--jobs` than `auto` chooses.
- `.git/config`, `packed-refs`, `hooks/`, `info/`, `.gitmodules` and
  `.github/workflows/` are read-only here. Push with `git push origin <b>:<b>`
  (`-u` fails on `.git/config`). Do not create git worktrees.
- `/tmp`, and the session scratch directory on it, is a 1 GB tmpfs shared by every
  worker. Check free space (`df -h /tmp`) before copying the tree, and delete only
  your own files.
- If checking out `build` fails on a read-only file, stop and give the operator this
  host command: `git checkout HEAD -- .gitmodules .github/workflows`.

## Platform caveats

- macOS (bash 5 with BSD userland, APFS, `chflags`): this machine and CI are Linux.
  Host-side shell must still be right for macOS (the portability table in
  `CLAUDE.md`), and whatever could behave differently there is listed as unverified.
- A real Docker daemon, a real tmux session, and a real agent login are not
  available here.
- The operator promotes `build` to `main` after their own macOS run of the host
  suite at the head of `build`. Each step's report carries its unverified items for
  that run.

## Notes

- `docs/DESIGN-NOTES.md` holds the reasons behind the rules in `CLAUDE.md`; read the
  relevant part before planning a change to one of them.
- `PLAN.md`'s "Loop settings" table predates this file; this file holds those
  values now.
