# Step 01a: Room in COUNT.jsonl for reviews and a repository's own facts

No question for the operator, no change to a Decisions row, no patch file. One check
goes further than the acceptance list, to keep the brief's words "never in place of
one"; see "Deviations and choices".

## 1. Outcome

`scripts/count.py check` accepts, in version 2 lines, a round kind `review`, three new
stop reasons and an optional `ext` object, and still rejects everything else it
rejected. `report` keeps reviews out of the verifier's figures and gives them a row of
their own. `skills/step/COUNT.md` defines the additions, says that the loop writes none
of them yet, and says how to record a verify round that never finished.

## 2. Findings

Checked on Linux, 2026-12-28, by building the change on a copy in a scratch directory
(deleted since).

- The gate passes on this branch before the change (`gate: 4 run`).
- `tests/count.sh` passes **unedited** against the changed script, so no existing case
  needs a change. Its `report` case compares the whole output, so `report` must print
  exactly what it prints now when a file has no reviews: the new row appears only when
  there is a review.
- Today `check` answers `unknown kind review`, `unknown stop reason ...` and `unknown key
  ext`.
- All of a round's rules are in `round_faults` and do not look at the kind, so they hold
  for a review with no edit. The same goes for the last round and the cap in `faults`.
- **A trap in the tests:** the old script also rejects a bad `review` round, and prints the
  expected fault next to `unknown kind review`. Those `rejects` cases pass before the
  change, so only a mutation shows that they work (section 7).
- `report` takes `rounds[0]` as round 1. With a review first in the list, that is wrong.
- The round-cap hook counts verifier dispatches, not reviews. It needs no change here.
- Nothing in the checker's handling of an unfinished round needs to change: a `FAIL` with
  one `rule` finding is already valid, and counts towards the four.

## 3. Files

| File | Change |
|---|---|
| `scripts/count.py` | the kind, the reasons, `ext`, the verifier-round check, `report` |
| `tests/count.sh` | add cases; edit and remove none (the brief names this edit) |
| `skills/step/COUNT.md` | the additions, what is not written yet, a round that never finished |
| `README.md` | one sentence in "The count" about `ext` |

Nothing to regenerate. Do not edit `COUNT.jsonl`, `PLAN.md` (its uncommitted change is
the orchestrator's), `skills/step/SKILL.md`, `scripts/round-cap.sh` or `hooks/`.

## 4. Interfaces

### `scripts/count.py`

- `VERIFIER_KINDS = ("full", "recheck", "lite")` and
  `ROUND_KINDS = VERIFIER_KINDS + ("review",)`.
- `STOPS` gains `question_sent`, `review_unavailable` and `publish`, before `other`.
- `OPTIONAL_KEYS = ("ext",)`, accepted at the top level of a line only. `KEYS` stays the
  list of required keys. `key_faults` takes the optional keys as a last parameter,
  default `()`.

New faults from `check`, in the existing form `<file>:<line>: <fault>`:

| Fault | When |
|---|---|
| `ext is not an object` | `ext` is present and not a JSON object, `null` included |
| `no verifier round, and the tier is not trivial` | `rounds` is not empty, and all of it is reviews |
| `the last verifier round is not a PASS` | the last round is a review, and the last round that is not one did not pass |

`no rounds, and the tier is not trivial` and `the last round is not a PASS` stay as they
are. When the last round is itself a verifier round that failed, print only the latter.

`report`: "round 1" is the first round that is not a review. `passed round 1`, the D4
share, rounds per step, the `rounds:` row (still `full`, `recheck`, `lite`) and the
`blocking findings:` row cover verifier rounds only, over the steps that have one.
Directly after `blocking findings:`, and only if there is at least one review:

    reviews: 4, 2 failed; blocking findings: behaviour 2, test 1, doc 0, rule 0; repeats 1

### `skills/step/COUNT.md`

Leave the example as it is (a test runs it). Change:

- After the example: every key shown is required; `ext` may be added; no other key is
  allowed.
- `rounds`: "every round in order" in place of "every verify round in order". The last
  one is a `PASS`, and so is the last of the verifier's.
- `kind`: add `review` (a review from outside the loop, with its own verdict and
  findings, beside the verifier's rounds and never in place of one).
- `verdict`: add that a round that never finished (its verifier gave no verdict) is a
  `FAIL` with one `rule` finding and `repeats` 0. See "Orchestrator additions".
- `stops`: four or more failed rounds, reviews included, need `round_cap`.
- `ext`: optional; an object for facts of the repository's own. `check` accepts whatever
  is in it and `report` ignores it.
- The table: `round_cap` says "four rounds that failed or never finished" (not "verify
  rounds"), and three new rows:

  | Stop reason | The loop stopped for |
  |---|---|
  | `question_sent` | nothing: a question was sent to the operator and the loop went on |
  | `review_unavailable` | an outside review that could not be had |
  | `publish` | something that would be published outward |

- After the table, one short paragraph: the loop itself does not write these yet: the
  kind `review`, the reasons `question_sent`, `review_unavailable` and `publish`, and
  `ext`. Until it does, a stop that one of these reasons would fit is `other`. The
  orchestrator reads this file when it writes a line, so this must be an instruction, not
  only a remark.

### `README.md`

In "The count", after the sentence on what a line holds, one sentence: a line may also
have an `ext` object for the repository's own facts, which `check` accepts as it is. Do
not describe reviews or the new reasons there: nothing a user runs writes them.

## 5. Behaviour and edge cases

- `ext` is never looked into: keys named `v` or `rounds`, `null` values and nested lists
  inside it are fine. Test for the key's presence, not its truth: `null`, `[]`, `0` and
  `""` are faults.
- `ext` inside a round, `blocking` or `tokens` is still an unknown key.
- A round that is not an object must still give a fault and no traceback when a review
  follows it, so the code that sorts reviews from verifier rounds has to accept any value.
- A failed review counts towards the four that need `round_cap`, mixed with failed
  verifier rounds in any order.
- A `trivial` step has no verifier, so it may have reviews alone. `report` then counts
  the step, but not in the shares or the rounds per step, as for a step with no rounds.
- "Repeats in the first round" is about the first entry of `rounds`, whatever its kind. A
  verifier round after a review may repeat the review's findings.
- Version 1 lines: nothing changes.

## 6. Tests

Add to `tests/count.sh`, with its own helpers (`accepts`, `rejects`, `line`, `R(...)`,
which already takes `kind='review'`). No new fakes. All proofs run the real script on
hand-written lines, except the readings.

| # | Criterion | Checks |
|---|---|---|
| 1 | reviews and new reasons accepted | `accepts`: PASS, `review` FAIL, PASS, `review` PASS; one for each of the three reasons |
| 2 | every rule holds for a `review` round | `rejects`: a review PASS with a finding, a review FAIL with none, a failed review as the last round; three failed verifier rounds and one failed review without `round_cap`, and `accepts` the same with it |
| 3 | never in place of a verifier round (added) | `rejects`: a `full` step with a review alone; a verifier FAIL followed by a review PASS; `rounds` of `[5, <review PASS>]` gives `round 1: not an object`. `accepts`: a `trivial` step with a review alone |
| 4 | `ext` | `accepts`: `{}`, and an object with nested values and keys named `v` and `rounds`. `rejects`: `None`, `[]`, `'x'`, `0`, `True`; an unknown key beside an `ext`; `ext` in a round. The existing good line covers a line without it |
| 5 | `report` counts reviews apart | Two files that differ only in added reviews: one before the first verifier round, failed on `test` alone; one failed on `behaviour` with a repeat; one on a `trivial` step that has no other round. The outputs are equal once the `reviews: ` row is removed, and that row is exactly as expected |
| 6 | lines valid before are still valid | the existing cases, unedited |
| 7 | the record of an unfinished round is valid (added) | `accepts`: `R(rule=1)`, then a PASS |
| 8 | *(reading)* the loop writes none of these yet | the verifier quotes the paragraph after the table, and finds nothing in `skills/`, `agents/` or `README.md` that says otherwise |
| 9 | *(reading, added)* an unfinished round | the verifier quotes the sentence in `verdict`, and finds it consistent with item 4 of `skills/step/SKILL.md` ("a round that never finished counts as failed") |

## 7. Verification

    bash tests/count.sh        # focused
    bash tests/run.sh          # the gate: 4 run
    python3 -c "import ast; ast.parse(open('scripts/count.py').read(), feature_version=(3, 9))"
    git diff tests/count.sh    # additions only
    git status --short         # the files in section 3, PLAN.md and this plan

Also run `HEAD`'s `tests/count.sh` against the new script, on a copy: it must pass.

Mutations worth trying, on a copy; each must turn `tests/count.sh` red (I tried all of
them against draft cases like those in section 6, and each was caught):

1. A `review` PASS with blocking findings is allowed.
2. A `review` FAIL with none is allowed.
3. A failed `review` as the last round is allowed.
4. Failed reviews are not counted towards the four.
5. The "no verifier round" check removed.
6. The "last verifier round" check removed.
7. The type check on `ext` removed.
8. `ext: null` treated as absent.
9. `ext` allowed in a round as well.
10. Any unknown key allowed when `ext` is present.
11. `report` takes `rounds[0]` as round 1.
12. `report` counts reviews in the rounds per step and the findings row.
13. `report` always prints the `reviews:` row.

Not verifiable here: macOS and Python 3.9 at run time (the `macos` workflow runs after
the merge to `build`), and how an orchestrator acts on `COUNT.md` in a live session (D10).

## 8. Deviations and choices

- **A check beyond the acceptance list.** The brief says a review is "never in place of"
  a verifier's round, but its criteria would accept a `full` step with a review alone, or a
  failed verifier round followed by a review PASS. `check` rejects both. No line valid
  today is affected. Dropping the check later is a small edit; adding it later could make
  lines already written invalid.
- `report` prints a `reviews:` row only when there are reviews, so its output for today's
  files does not change.
- `README.md` is not in the brief's build list. The sentence is there because a user can
  use `ext`, and documentation moves with the code.
- `question_sent` is not a stop, but D11 puts it among the stop reasons, so the table says
  that the loop went on.

## 9. Out of scope

Writing any of the additions, or running a review (a later version). Whether a failed
review should count in the round-cap hook, and tokens used by a reviewer: neither is
recorded or decided here. Kinds of finding in the verifier's report (step 03). Moving this
repository's own `COUNT.jsonl` to version 2.

## Orchestrator additions

- **How to record a verify round that never finished.** Since step 02 the `round_cap`
  reason covers such rounds, but `COUNT.md` does not say what their entry in `rounds` is.
  `COUNT.md` now says: a `FAIL` with one `rule` finding and `repeats` 0, under the kind of
  round it was dispatched as. There is no new key or verdict. Why `rule`: it is what a
  changed or unknown fingerprint already counts as, which is also a round without a usable
  verdict. `test` would distort the D4 share, and `behaviour` would look like the findings
  that send a step back to the planner (D5). The step then counts as having failed round 1
  if it was that round, but not on `test` alone.
