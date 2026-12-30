#!/usr/bin/env python3
"""What the checks of one commit say about an outside review, and the wait for them.

  review.py <owner/name> <pull request> <commit> <check>           one look
  review.py <owner/name> <pull request> <commit> <check> <wait> [--since <time>]
                                                                  look every minute

<wait> is a number and m, h or d, counted from <time> (UTC, 2026-01-31T09:00:00Z; default: now).
The first line of the output is green, review, pending, red, absent, moved or error, the second
"why: ...". Only green exits 0; wrong arguments exit 2. Go by the first line.
A wait ends on another head only when two looks running see it: just after a push GitHub can
still name the old one. A single look, and a pull request that is not open, say moved at once.
"""
import datetime
import json
import os
import re
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True  # importing progress.py must not write into the plugin
from count import show, utc  # noqa: E402
from progress import line, setting  # noqa: E402

LIMIT = 60
EVERY = 60
ERRORS = 5
SHOWN = 10
CHECK_KEYS = ("name", "workflow", "bucket", "state", "link", "startedAt")
RUN_KEYS = ("workflowName", "status", "conclusion", "url")
FINE_RUNS = ("success", "skipped", "neutral")


class Failed(Exception):
    """gh failed, or gave something that cannot be read."""


def gh(*args):
    """(exit status, stdout, stderr). Output goes to files, so that nothing it starts can hold us."""
    env = dict(os.environ)
    env.pop("GH_FORCE_TTY", None)
    with tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
        try:
            run = subprocess.run(("gh",) + args, stdin=subprocess.DEVNULL, stdout=out, stderr=err,
                                 env=env, timeout=LIMIT)
        except subprocess.TimeoutExpired:
            raise Failed(f"gh {args[0]} {args[1]} did not end in {LIMIT} seconds")
        except OSError as error:
            raise Failed(f"gh cannot be run: {error.strerror}")
        out.seek(0)
        err.seek(0)
        return run.returncode, out.read().decode("utf-8", "replace"), err.read().decode("utf-8", "replace")


def failure(args, status, err):
    reason = err.strip().split("\n")[0] or f"exit {status}"
    return Failed(f"gh {args[0]} {args[1]}: {reason}")


def rows(args, out, names):
    """The list of objects with a text (or null, taken as empty) under each name."""
    try:
        value = json.loads(out)
        found = [{name: "" if one[name] is None else one[name] for name in names} for one in value]
        if not isinstance(value, list) or not all(isinstance(v, str) for one in found for v in one.values()):
            raise ValueError
    except (ValueError, KeyError, TypeError, RecursionError):
        raise Failed(f"gh {args[0]} {args[1]} gave something that cannot be read")
    return found


def head(repo, number):
    """(state, head commit) of the pull request."""
    args = ("pr", "view", number, "-R", repo, "--json", "state,headRefOid")
    status, out, err = gh(*args)
    if status:
        raise failure(args, status, err)
    try:
        value = json.loads(out)
        found = value["state"], value["headRefOid"]
        if not all(isinstance(one, str) for one in found):
            raise ValueError
    except (ValueError, KeyError, TypeError, RecursionError):
        raise Failed("gh pr view gave something that cannot be read")
    return found


def checks(repo, number):
    args = ("pr", "checks", number, "-R", repo, "--json", ",".join(CHECK_KEYS))
    status, out, err = gh(*args)
    if status:
        if "no checks reported on" in err:
            return []
        raise failure(args, status, err)
    return rows(args, out, CHECK_KEYS)


def runs(repo, commit):
    args = ("run", "list", "-R", repo, "--commit", commit, "--limit", "100", "--json", ",".join(RUN_KEYS))
    status, out, err = gh(*args)
    if status:
        raise failure(args, status, err)
    return rows(args, out, RUN_KEYS)


def moved(found, commit):
    state, oid = found
    if state != "OPEN":
        return f"the pull request is {state.lower()}"
    return None if oid == commit else f"the head of the pull request is {oid}"


def judge(check, found, all_runs, ci):
    """(first line, why, listed rows) for the check rows and the workflow runs of the commit."""
    ours = [one for one in found if one["name"] == check]
    others = [one for one in found if one["name"] != check]
    waiting = any(one["bucket"] == "pending" for one in ours)
    if ci:
        with_check = {one["workflow"] for one in ours}
        expected = {one["workflow"] for one in ours if one["bucket"] == "pending"} - {""}
        pending = [(one["name"], one["state"], one["link"]) for one in others if one["bucket"] == "pending"]
        pending += [(one["workflowName"], one["status"], one["url"]) for one in all_runs
                    if one["status"] != "completed" and one["workflowName"] not in expected]
        if pending:
            return "pending", "CI has not ended", pending
        red = [(one["name"], one["state"], one["link"]) for one in others
               if one["bucket"] not in ("pass", "skipping")]
        outside = [one for one in all_runs if one["workflowName"] not in with_check]
        red += [(one["workflowName"], one["conclusion"], one["url"]) for one in outside
                if one["status"] == "completed" and one["conclusion"] not in FINE_RUNS]
        if red:
            return "red", "CI failed", red
        if not others and not outside:
            return "absent", "no workflow ran for the commit", []
    if not ours:
        return "review", f"the check {check} is missing", []
    if waiting:
        return "review", f"the check {check} is pending", []
    for workflow in sorted({one["workflow"] for one in ours}):
        same = [one for one in ours if one["workflow"] == workflow]
        newest = max(one["startedAt"] for one in same)
        for one in same:
            if one["startedAt"] == newest and one["bucket"] != "pass":
                return "review", f"the check {check} is {one['state'] or one['bucket']}", []
    return "green", f"the check {check} is green", []


def look(repo, number, commit, check):
    """(first line, why, listed rows). "head" is moved for another head alone, which may not last."""
    try:
        ci = setting("ci") != "none"
        first = head(repo, number)
        away = moved(first, commit)
        if away:
            return "head" if first[0] == "OPEN" else "moved", away, []
        found = checks(repo, number)
        all_runs = runs(repo, commit) if ci else []
        second = head(repo, number)
        if second != first:
            why = moved(second, commit) or "the pull request changed while it was read"
            return "head" if second[0] == "OPEN" else "moved", why, []
        return judge(check, found, all_runs, ci)
    except Failed as error:
        return "error", str(error), []
    except Exception as error:  # noqa: BLE001
        return "error", f"cannot tell: {error}", []


def now():
    return datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)


def parse(argv):
    """(repo, number, commit, check, the time the wait ends or None), or None for wrong arguments."""
    if len(argv) not in (4, 5, 7) or (len(argv) == 7 and argv[5] != "--since"):
        return None
    repo, number, commit, check = argv[:4]
    if not (re.fullmatch(r"[^-\s][^\s]*/[^\s]+", repo) and re.fullmatch(r"[1-9][0-9]*", number)
            and re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", commit) and check.strip()):
        return None
    end = None
    if len(argv) > 4:
        match = re.fullmatch(r"([1-9][0-9]*)([mhd])", argv[4])
        if match is None:
            return None
        unit = {"m": "minutes", "h": "hours", "d": "days"}[match.group(2)]
        try:
            since = utc(argv[6]) if len(argv) == 7 else now()
            end = since + datetime.timedelta(**{unit: int(match.group(1))})
        except (ValueError, OverflowError):
            return None
    return repo, number, commit, check, end


def wait(repo, number, commit, check, end):
    """Look until the outcome is settled; with no end, or with one that has passed, once."""
    once = end is None or now() >= end
    errors = 0
    away = False  # the last look saw another head
    while True:
        verdict, why, listed = look(repo, number, commit, check)
        errors = errors + 1 if verdict == "error" else 0
        again = verdict == "head" and not once and not away
        away = verdict == "head"
        outcome = "moved" if away else verdict, why, listed
        if not again:
            if once or outcome[0] in ("green", "red", "moved"):
                return outcome
            if now() >= end and (verdict in ("absent", "review") or errors >= ERRORS):
                return outcome
        time.sleep(EVERY)


def main(argv):
    wanted = parse(argv)
    if wanted is None:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        os.chdir(line("rev-parse", "--show-toplevel"))
    except Exception:  # noqa: BLE001
        pass  # STEP-LOOP.md is then looked for here, and without it CI counts
    verdict, why, listed = wait(*wanted)
    print(verdict)
    print(f"why: {show(why)}")
    for name, state, link in listed[:SHOWN]:
        print(f"  {show(name)} {show(state)} {show(link)}")
    return 0 if verdict == "green" else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
