#!/usr/bin/env python3
"""COUNT.jsonl for /step-loop:step. The format is in skills/step/COUNT.md.

  count.py record           SubagentStop hook: note a worker's transcript (hook input on stdin)
  count.py tokens [branch]  the `tokens` value for a step, from its workers' transcripts
  count.py check [file]     check every line (default COUNT.jsonl); exit 1 and list the faults
  count.py report [file]    what the lines add up to
"""
import datetime
import json
import os
import re
import subprocess
import sys

ROLES = ("planner", "implementer", "verifier")
TIERS = ("full", "lite", "trivial")
VERIFIER_KINDS = ("full", "recheck", "lite")
ROUND_KINDS = VERIFIER_KINDS + ("review",)
FINDINGS = ("behaviour", "test", "doc", "rule")
VERDICTS = ("PASS", "FAIL")
STOPS = ("decision", "round_cap", "ci_red", "ci_absent", "host_action", "refusal",
         "settings_changed", "unverifiable", "operator", "question_sent", "review_unavailable",
         "publish", "other")
KEYS = ("v", "step", "title", "tier", "escalated", "rounds", "stops", "human_items",
        "dark_items", "started", "finished", "tokens")
OPTIONAL_KEYS = ("ext",)
ROUND_KEYS = ("kind", "verdict", "blocking", "repeats")
TOKEN_KEYS = ("output", "cache_read")
CAP = 4


def git(*args):
    return subprocess.run(("git",) + args, check=True, capture_output=True, text=True).stdout.rstrip("\n")


def current_branch():
    return git("symbolic-ref", "--short", "HEAD")


def workers_file():
    return os.path.join(git("rev-parse", "--absolute-git-dir"), "step-loop", "workers.jsonl")


def record():
    """Never fails the worker: exit 0 and nothing on stdout, whatever happens."""
    try:
        data = json.load(sys.stdin)
        agent = data.get("agent_type")
        if agent not in tuple("step-loop:" + role for role in ROLES):
            return 0
        if data.get("cwd"):
            os.chdir(data["cwd"])
        branch = current_branch()
        if not branch.startswith("step-"):
            return 0
        transcript = data.get("agent_transcript_path")
        if not isinstance(transcript, str) or not transcript:
            transcript = None
        path = workers_file()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a", encoding="utf-8") as out:
            out.write(json.dumps({"branch": branch, "role": agent.split(":")[1],
                                  "transcript": transcript}) + "\n")
    except Exception as error:  # noqa: BLE001
        print(f"step-loop: transcript not recorded: {error}", file=sys.stderr)
    return 0


def is_count(value):
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def transcript_usage(path):
    """(output, cache read) of one transcript; raises rather than return a partial sum.
    A message spans several rows that repeat its usage, so each id is counted once."""
    if not os.path.isfile(path):
        raise ValueError(f"no transcript at {path}")
    seen = {}
    with open(path, encoding="utf-8") as rows:
        for row in rows:
            if not row.strip():
                continue
            entry = json.loads(row)
            if not isinstance(entry, dict):
                raise ValueError(f"a row that is not an object in {path}")
            if entry.get("type") != "assistant":
                continue
            message = entry.get("message")
            usage = message.get("usage") if isinstance(message, dict) else None
            if not isinstance(usage, dict) or not isinstance(message.get("id"), str) or not message["id"]:
                raise ValueError(f"an assistant row without an id or usage in {path}")
            output = usage.get("output_tokens")
            if "cache_read_input_tokens" not in usage:
                raise ValueError(f"usage without cache_read_input_tokens in {path}")
            cached = usage["cache_read_input_tokens"]
            cached = 0 if cached is None else cached
            if not is_count(output) or not is_count(cached):
                raise ValueError(f"a token figure that is not a count in {path}")
            before = seen.get(message["id"], (0, 0))
            seen[message["id"]] = (max(before[0], output), max(before[1], cached))
    if not seen:
        raise ValueError(f"no assistant message in {path}")
    return tuple(sum(column) for column in zip(*seen.values()))


def noted(path, branch):
    """The branch's transcripts by role, each once. Raises if any line cannot be read."""
    found = {role: [] for role in ROLES}
    try:
        rows = open(path, encoding="utf-8")
    except FileNotFoundError:
        return found
    with rows:
        for row in rows:
            if not row.strip():
                continue
            entry = json.loads(row)
            if not (isinstance(entry, dict) and isinstance(entry.get("branch"), str)
                    and entry.get("role") in ROLES and "transcript" in entry
                    and (entry["transcript"] is None or isinstance(entry["transcript"], str))):
                raise ValueError(f"a line that is not a worker's in {path}")
            transcript = entry["transcript"]
            if transcript is not None:
                transcript = os.path.expanduser(transcript)
            if entry["branch"] == branch and transcript not in found[entry["role"]]:
                found[entry["role"]].append(transcript)
    return found


def tokens(branch=None):
    """A role is null if no transcript was noted for it, or any of them cannot be read."""
    branch = branch or current_branch()
    path = workers_file()
    result = dict.fromkeys(ROLES)
    try:
        paths = noted(path, branch)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop: {error}", file=sys.stderr)
        paths = {role: [] for role in ROLES}
    for role in ROLES:
        try:
            if not paths[role]:
                continue
            if None in paths[role]:
                raise ValueError("a worker stopped without a transcript path")
            sums = [transcript_usage(one) for one in paths[role]]
            result[role] = {key: sum(s[i] for s in sums) for i, key in enumerate(TOKEN_KEYS)}
        except Exception as error:  # noqa: BLE001
            print(f"step-loop: {role}: {error}", file=sys.stderr)
    print(json.dumps(result))
    return 0


def show(value):
    """A value from the file, safe to print on one row."""
    if isinstance(value, str) and value.isascii() and value.isprintable():
        return value
    return ascii(value)


def key_faults(value, keys, where, optional=()):
    """Faults unless `value` is an object with all of `keys`, and no others but `optional`."""
    if not isinstance(value, dict):
        return [f"{where}not an object"]
    return ([f"{where}missing key {k}" for k in keys if k not in value]
            + [f"{where}unknown key {show(k)}" for k in value if k not in keys + optional])


def count_faults(value, keys, where):
    found = key_faults(value, keys, where)
    if isinstance(value, dict):
        found += [f"{where}{k} is not a count" for k in keys if k in value and not is_count(value[k])]
    return found


def utc(value):
    if not isinstance(value, str) or not re.fullmatch(r"[0-9]{4}(-[0-9]{2}){2}T[0-9]{2}(:[0-9]{2}){2}Z", value):
        raise ValueError("not a time")
    return datetime.datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ")


def round_faults(number, one):
    where = f"round {number}: "
    found = key_faults(one, ROUND_KEYS, where)
    if found:
        return found
    if one["kind"] not in ROUND_KINDS:
        found.append(f"{where}unknown kind {show(one['kind'])}")
    if one["verdict"] not in VERDICTS:
        found.append(f"{where}unknown verdict {show(one['verdict'])}")
    if not is_count(one["repeats"]):
        found.append(f"{where}repeats is not a count")
    blocking = count_faults(one["blocking"], FINDINGS, f"{where}blocking: ")
    if blocking:
        return found + blocking
    total = sum(one["blocking"].values())
    if is_count(one["repeats"]):
        if one["repeats"] > total:
            found.append(f"{where}more repeats than blocking findings")
        elif number == 1 and one["repeats"]:
            found.append(f"{where}repeats in the first round")
    if one["verdict"] == "PASS" and total:
        found.append(f"{where}a PASS with blocking findings")
    if one["verdict"] == "FAIL" and not total:
        found.append(f"{where}a FAIL with no blocking findings")
    return found


def is_review(one):
    """Whether a round is a review from outside the loop, not the verifier's. Takes any value."""
    return isinstance(one, dict) and one.get("kind") == "review"


def passed(one):
    return isinstance(one, dict) and one.get("verdict") == "PASS"


def faults(line):
    """What is wrong with one version 2 line, apart from a repeated step."""
    found = key_faults(line, KEYS, "", OPTIONAL_KEYS)
    if found:
        return found
    for key in ("step", "title"):
        if not isinstance(line[key], str) or not line[key].strip():
            found.append(f"{key} is not a non-empty string")
    if line["tier"] not in TIERS:
        found.append(f"unknown tier {show(line['tier'])}")
    if line["escalated"] not in (None, "lite", "trivial"):
        found.append("escalated is not null, lite or trivial")
    elif line["escalated"] and line["tier"] != "full":
        found.append("escalated is set but tier is not full")
    for key in ("human_items", "dark_items"):
        if not is_count(line[key]):
            found.append(f"{key} is not a count")
    try:
        if utc(line["finished"]) < utc(line["started"]):
            found.append("finished is before started")
    except ValueError:
        found.append("started or finished is not a time like 2026-01-31T09:00:00Z")

    rounds, fails = line["rounds"], 0
    if not isinstance(rounds, list):
        found.append("rounds is not a list")
    elif not rounds:
        if line["tier"] != "trivial":
            found.append("no rounds, and the tier is not trivial")
    else:
        for number, one in enumerate(rounds, 1):
            found += round_faults(number, one)
            fails += isinstance(one, dict) and one.get("verdict") == "FAIL"
        verifier = [one for one in rounds if not is_review(one)]
        if not verifier and line["tier"] != "trivial":
            found.append("no verifier round, and the tier is not trivial")
        if not passed(rounds[-1]):
            found.append("the last round is not a PASS")
        if is_review(rounds[-1]) and verifier and not passed(verifier[-1]):
            found.append("the last verifier round is not a PASS")

    stops = line["stops"]
    if not isinstance(stops, list):
        found.append("stops is not a list")
    else:
        found += [f"unknown stop reason {show(s)}" for s in stops if s not in STOPS]
        if fails >= CAP and "round_cap" not in stops:
            found.append(f"{fails} failed rounds and no round_cap stop")

    found += key_faults(line["tokens"], ROLES, "tokens: ")
    if isinstance(line["tokens"], dict):
        for role in ROLES:
            if line["tokens"].get(role) is not None:
                found += count_faults(line["tokens"][role], TOKEN_KEYS, f"tokens: {role}: ")
    if "ext" in line and not isinstance(line["ext"], dict):
        found.append("ext is not an object")
    return found


def scan(path):
    """Every non-blank line as (number, object, faults, is version 1)."""
    with open(path, "rb") as file:
        rows = file.read().split(b"\n")
    seen = {}  # step -> (first line, whether any line with it is not version 1)
    result = []
    for number, row in enumerate(rows, 1):
        if not row.strip():
            continue
        try:
            line = json.loads(row.decode("utf-8"))
            if not isinstance(line, dict):
                raise ValueError("not an object")
        except (ValueError, RecursionError) as error:
            result.append((number, None, [f"not a JSON object: {error}"], False))
            continue
        rounds = line.get("rounds")
        old = "v" not in line and isinstance(rounds, int) and not isinstance(rounds, bool)
        if old:
            found = []
        elif "v" not in line:
            found = ["missing key v"]
        elif type(line["v"]) is not int or line["v"] != 2:
            found = [f"unknown version {show(line['v'])}"]
        else:
            found = faults(line)
        step = line.get("step")
        if isinstance(step, str):
            if step in seen:
                first, newer = seen[step]
                if newer or not old:
                    found.append(f"step {show(step)} is also on line {first}")
                seen[step] = (first, newer or not old)
            else:
                seen[step] = (number, not old)
        result.append((number, line, found, old and not found))
    return result


def check(path="COUNT.jsonl"):
    good = bad = old = 0
    for number, _, found, version_1 in scan(path):
        for fault in found:
            print(f"{show(path)}:{number}: {fault}")
        if found:
            bad += 1
        elif version_1:
            old += 1
        else:
            good += 1
    print(f"{good} good, {bad} bad, {old} from version 1 (not checked)")
    return 1 if bad else 0


def share(part, whole):
    return f"{part} of {whole} ({100 * part / whole:.1f}%)" if whole else "none"


def findings(rounds):
    return ("blocking findings: "
            + ", ".join(f"{k} {sum(r['blocking'][k] for r in rounds)}" for k in FINDINGS)
            + f"; repeats {sum(r['repeats'] for r in rounds)}")


def report(path="COUNT.jsonl"):
    scanned = scan(path)
    lines = [line for _, line, found, version_1 in scanned if not found and not version_1]
    old = sum(version_1 for *_, version_1 in scanned)
    bad = sum(bool(found) for _, _, found, _ in scanned)
    by_step = [[one for one in line["rounds"] if not is_review(one)] for line in lines]
    verified = [mine for mine in by_step if mine]
    first = [mine[0] for mine in verified]
    rounds = [one for mine in verified for one in mine]
    reviews = [one for line in lines for one in line["rounds"] if is_review(one)]
    test_alone = sum(r["verdict"] == "FAIL" and [k for k in FINDINGS if r["blocking"][k]] == ["test"]
                     for r in first)
    print(f"steps counted: {len(lines)} (left out: {old} from version 1, {bad} with faults)")
    print(f"passed round 1: {share(sum(r['verdict'] == 'PASS' for r in first), len(first))}")
    print(f"failed round 1 on test findings alone: {share(test_alone, len(first))}")
    print("verify rounds per step: " + (f"{len(rounds) / len(verified):.2f}" if verified else "none"))
    print("rounds: " + ", ".join(f"{k} {sum(r['kind'] == k for r in rounds)}" for k in VERIFIER_KINDS))
    print(findings(rounds))
    if reviews:
        print(f"reviews: {len(reviews)}, {sum(r['verdict'] == 'FAIL' for r in reviews)} failed; "
              + findings(reviews))
    for role in ROLES:
        known = [line["tokens"][role] for line in lines if line["tokens"][role] is not None]
        output, cached = (sum(k[key] for k in known) if known else "none" for key in TOKEN_KEYS)
        print(f"{role} tokens: output {output}, cache reads {cached} "
              f"(known for {len(known)} of {len(lines)} steps)")
    return 0


def main(argv):
    verbs = {"record": (record, 0), "tokens": (tokens, 1), "check": (check, 1), "report": (report, 1)}
    if not argv or argv[0] not in verbs or len(argv) - 1 > verbs[argv[0]][1]:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        return verbs[argv[0]][0](*argv[1:])
    except subprocess.CalledProcessError as error:
        reason = (error.stderr or "").strip().split("\n")[0] or str(error)
        print(f"step-loop: {reason}", file=sys.stderr)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop: {error}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
