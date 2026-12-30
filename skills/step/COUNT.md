# `COUNT.jsonl`, version 2

One line per step, written on one line of the file (wrapped here to be read):

    {"v": 2, "step": "07", "title": "Export", "tier": "full", "escalated": null,
     "rounds": [
       {"kind": "full", "verdict": "FAIL",
        "blocking": {"behaviour": 1, "test": 2, "doc": 0, "rule": 0}, "repeats": 0},
       {"kind": "full", "verdict": "PASS",
        "blocking": {"behaviour": 0, "test": 0, "doc": 0, "rule": 0}, "repeats": 0}],
     "stops": ["ci_red"], "human_items": 1, "dark_items": 0,
     "started": "2026-01-31T09:00:00Z", "finished": "2026-01-31T11:30:00Z",
     "tokens": {"planner": {"output": 16818, "cache_read": 372862},
                "implementer": null, "verifier": null}}

Every key shown is required. `ext` may be added, and no other key is allowed. A count
is a whole number, 0 or more. Times are UTC, written exactly as above.

- `step`: the number in the status table, as a string. `title`: the step's title.
- `tier`: the tier the step finished in. `escalated`: the tier it started in if it
  moved to `full`, otherwise `null`.
- `rounds`: every round in order, including those of a lighter attempt that
  escalated and those after red CI. Empty only for a `trivial` step. The last one is
  a `PASS`, and so is the last of the verifier's. A step that is not `trivial` has at
  least one round of the verifier's.
- `kind`: `full`; `lite` (the reduced verifier); `recheck` (a narrow recheck);
  `review` (a review from outside the loop, with its own verdict and findings, beside
  the verifier's rounds and never in place of one). The loop writes only a review that
  failed.
- `verdict`: `PASS` or `FAIL`, the outcome of the round and not the verifier's word:
  a PASS with a changed or unknown fingerprint is a `FAIL` with one `rule` finding.
  A round that never finished (its verifier gave no verdict) is a `FAIL` with one
  `rule` finding and `repeats` 0, under the kind of round it was dispatched as.
- `blocking`: the number of blocking findings of each kind. `behaviour`: the step does
  the wrong thing, or the gate is red. `test`: a check is missing, weak or dishonest.
  `doc`: a document is false or silent about a change. `rule`: a rule of the
  repository or the loop is broken, or the fingerprint changed or is unknown. Take the
  kind from the verifier's report; where it gives none, sort the finding by this list.
  What the orchestrator sends back after a PASS (item 5 of the skill) makes that round
  a `FAIL` too, with its findings counted.
- `repeats`: how many of the round's blocking findings repeat one from an earlier round.
- `stops`: one reason from the table below for each time the loop stopped; a reason
  may appear twice. Four or more failed rounds, reviews included, need `round_cap`.
- `human_items`: everything that went to the operator for the step, including stops
  after the pull request is open (red CI, a host check).
- `dark_items`: the choices the loop took for the step in dark mode.
- `started`, `finished`: when the step began and ended. A fix after red CI or a failed review
  updates the line, its finish time included, in its own commit.
- `tokens`: for each role, the output and cache-read tokens summed over its workers
  and rounds, as `count.py tokens` prints them; `null` when they cannot be read. Never
  the figure the runtime shows for a worker: that is a final context size, not spend.
  Tokens used by agents that a worker started itself are not included.
- `ext`: optional; an object for facts of the repository's own. `check` accepts
  whatever is in it and `report` ignores it.

| Stop reason | The loop stopped for |
|---|---|
| `decision` | a choice that was the operator's: a planner's question, a changed decision |
| `round_cap` | the round cap: four rounds that failed or never finished |
| `ci_red` | a failed CI run |
| `ci_absent` | no CI run for the commit |
| `host_action` | something only the operator can apply |
| `refusal` | a model's refusal |
| `settings_changed` | a worker changed `STEP-LOOP.md` or the dark-mode marker |
| `unverifiable` | a step this machine cannot verify and the plan does not cover |
| `operator` | the operator asked to stop |
| `question_sent` | nothing: a question was sent to the operator and the loop went on |
| `review_unavailable` | an outside review that could not be had |
| `publish` | something that would be published outward |
| `other` | any other stop |

With `review` set, a stop after the step's last commit is in neither `stops` nor
`human_items` of the line, but in the step's report, because a new commit would need a new
approval.

The loop itself does not write these yet: the reason `publish`, and `ext`. Do not write
them; a stop that this reason would fit is `other`.

Version 1 lines have no `v`, and their `rounds` is a number. They stay as they are.
