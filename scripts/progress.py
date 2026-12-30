#!/usr/bin/env python3
"""The step in progress, for a /step-loop:step session that has to pick it up.

  progress.py resume                    where to go on: plan, build, verify, pr, ask or none
  progress.py start <NN> <tier>         begin the record of the step on the current branch
  progress.py at <stage> [full]         what comes next: plan, build, verify, passed or pr
  progress.py round <full|lite|recheck> a verifier is about to go out
  progress.py verdict <PASS|FAIL>       the last round's outcome; FAIL reads the findings on stdin
  progress.py review <asked|reminded|failed>   an outside review of the committed work, at pr:
                                        when it was asked for, or a round that failed (findings on stdin)
  progress.py stop <reason> [--step <NN>]   record a stop, its text on stdin; prints its id
  progress.py sent <id>                 the stop was sent
  progress.py answer <id> [--message <id>] [--turn <id>]   the operator's words on stdin
  progress.py drop <id>                 remove an open kept stop
  progress.py park                      the step is parked: keep its stops, remove the record
  progress.py clear                     remove the record

The record is <unattended_log>progress.json. It is never proof: resume compares it with git.
With split_commit: true in STEP-LOOP.md a step is committed twice, and resume knows the place
count, between the two.
A stop that belongs to no record (--step, or a parked step's) is kept in stops.json beside it.
"""
import datetime
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # importing count.py must not write into the plugin
from count import STOPS, TIERS, VERDICTS, VERIFIER_KINDS, show, utc  # noqa: E402

STAGES = ("plan", "build", "verify", "passed", "pr")
KEYS = ("v", "step", "branch", "tier", "escalated", "started", "at", "head", "tree", "rounds", "stops")
ROUND_KEYS = ("kind", "tree", "verdict", "blocking")
STOP_KEYS = ("id", "reason", "text", "sent", "answer")
ANSWER_KEYS = ("words", "message", "turn", "time")
BOOKS = ("PLAN.md", "COUNT.jsonl")  # the orchestrator's own; no worker edits them
REVIEW_KEYS = ("commit", "asked", "reminded")
STEP = r"[0-9]+[a-z]?"


class Refused(Exception):
    """Nothing was recorded."""


class Usage(Exception):
    pass


def git(*args, ok=(0,), env=None):
    """(exit status, stdout). Any other exit status than those in `ok` is a refusal."""
    run = subprocess.run(("git",) + args, capture_output=True, env=env)
    if run.returncode not in ok:
        reason = os.fsdecode(run.stderr).strip().split("\n")[0] or f"exit {run.returncode}"
        raise Refused(f"git {args[0]}: {show(reason)}")
    return run.returncode, os.fsdecode(run.stdout)


def line(*args):
    return git(*args)[1].rstrip("\n")


def setting(key, default=""):
    """A key of STEP-LOOP.md, read as round-cap.sh reads unattended_log."""
    try:
        with open("STEP-LOOP.md", "rb") as file:
            rows = os.fsdecode(file.read()).split("\n")
    except FileNotFoundError:
        return default
    for row in rows:
        if row.startswith(key + ":"):
            value = row[len(key) + 1:].replace("\r", "")
            value = re.split(r"[ \t\v\f]#", value)[0]
            return value.replace('"', "").replace("'", "").strip(" \t\v\f") or default
    return default


def record_path():
    return os.path.join(setting("unattended_log", ".step-decisions/"), "progress.json")


def stops_path(path):
    """The file of kept stops, beside the record."""
    return os.path.join(os.path.dirname(path), "stops.json")


def current_branch():
    """The branch checked out, or None with a detached HEAD."""
    code, out = git("symbolic-ref", "--quiet", "HEAD", ok=(0, 1))
    ref = out.rstrip("\n")
    return ref[len("refs/heads/"):] if code == 0 and ref.startswith("refs/heads/") else None


def snapshot():
    """The id of a tree with all that is not ignored, made with an index of its own."""
    directory = tempfile.mkdtemp()
    try:
        env = dict(os.environ, GIT_INDEX_FILE=os.path.join(directory, "index"))
        git("read-tree", "HEAD", env=env)
        git("add", "-A", env=env)
        return git("write-tree", env=env)[1].strip()
    finally:
        shutil.rmtree(directory, ignore_errors=True)


# ---- the file ----

def need(condition, what):
    if not condition:
        raise ValueError(what)


def keys(value, wanted, what):
    need(isinstance(value, dict) and sorted(value) == sorted(wanted), f"the keys of {what}")


def matches(pattern, value):
    return isinstance(value, str) and re.fullmatch(pattern, value) is not None


def text(value):
    return isinstance(value, str) and value.strip() != ""


def validate(record):
    oid = r"[0-9a-f]{40}|[0-9a-f]{64}"
    asked = isinstance(record, dict) and "review" in record
    keys(record, KEYS + ("review",) if asked else KEYS, "the record")
    need(type(record["v"]) is int and record["v"] == 1, "v")
    need(matches(STEP, record["step"]), "step")
    # Nothing that would make refs/heads/<branch> name something else than a branch.
    need(matches(r"[^\s~^:?*\[\\]+", record["branch"]) and ".." not in record["branch"]
         and "@{" not in record["branch"]
         and record["branch"].startswith(f"step-{record['step']}-"), "branch")
    need(record["tier"] in TIERS, "tier")
    need(record["escalated"] in (None, "lite", "trivial"), "escalated")
    utc(record["started"])
    need(record["at"] in STAGES, "at")
    need(matches(oid, record["head"]) and matches(oid, record["tree"]), "head or tree")
    need(isinstance(record["rounds"], list) and isinstance(record["stops"], list), "rounds or stops")
    before = None
    for one in record["rounds"]:
        keys(one, ROUND_KEYS, "a round")
        need(one["kind"] in VERIFIER_KINDS + ("review",) and matches(oid, one["tree"]), "a round")
        if one["kind"] == "review":
            need(one["verdict"] == "FAIL" and (before is None or before["verdict"] == "PASS"),
                 "a review that does not follow a PASS, or is no FAIL")
        if before is not None and before["kind"] == "review":
            need(one["kind"] == "full", "the round after a failed review is a full one")
        before = one
        need(one["verdict"] is None or one["verdict"] in VERDICTS, "a verdict")
        need(text(one["blocking"]) if one["verdict"] == "FAIL" else one["blocking"] is None,
             "a round's findings")
    ids = set()
    for one in record["stops"]:
        validate_stop(one, re.escape(record["step"]), ids)
    if asked:
        one = record["review"]
        keys(one, REVIEW_KEYS, "the review")
        need(matches(oid, one["commit"]), "the review's commit")
        utc(one["asked"])
        if one["reminded"] is not None:
            utc(one["reminded"])


def validate_stop(one, step, ids):
    """One stop, its id being of a step that matches `step` and not yet in `ids`."""
    keys(one, STOP_KEYS, "a stop")
    need(matches(step + r"-[0-9]{8}T[0-9]{6}Z", one["id"]) and one["id"] not in ids, "a stop's id")
    ids.add(one["id"])
    need(one["reason"] in STOPS and text(one["text"]) and type(one["sent"]) is bool, "a stop")
    answer = one["answer"]
    if answer is not None:
        keys(answer, ANSWER_KEYS, "an answer")
        need(text(answer["words"]), "an answer's words")
        need(all(answer[k] is None or text(answer[k]) for k in ("message", "turn")), "an answer's ids")
        need(answer["turn"] is None or answer["message"] is not None, "a turn without a message")
        utc(answer["time"])


def validate_kept(kept):
    keys(kept, ("v", "stops"), "the file")
    need(type(kept["v"]) is int and kept["v"] == 1, "v")
    need(isinstance(kept["stops"], list), "stops")
    ids = set()
    for one in kept["stops"]:
        validate_stop(one, STEP, ids)


def load(path, check=validate, what="the record"):
    """The file's content, or None if there is none. Raises Refused if the file is damaged."""
    try:
        mode = os.lstat(path).st_mode
    except (FileNotFoundError, NotADirectoryError):
        return None
    try:
        need(stat.S_ISREG(mode), "not a regular file")
        with open(path, "rb") as file:
            value = json.loads(file.read().decode("ascii"))
        check(value)
    except Exception as error:  # noqa: BLE001
        raise Refused(f"{what} {show(path)} is damaged: {show(str(error))}")
    return value


def load_kept(path):
    """The kept stops of the file beside the record at `path`; none if there is no file."""
    kept = load(stops_path(path), validate_kept, "the file of kept stops")
    return {"v": 1, "stops": []} if kept is None else kept


def save(path, record, check=validate):
    """Replace the file in one move, and only where git ignores it."""
    check(record)
    neighbour = path + ".tmp"
    for one in (path, neighbour):
        if git("check-ignore", "-q", "--", one, ok=(0, 1, 128))[0] != 0:
            raise Refused(f"{show(one)} is not ignored by git, so nothing is written")
    data = (json.dumps(record, indent=1) + "\n").encode("ascii")
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    if os.path.lexists(neighbour):
        os.unlink(neighbour)
    try:
        with open(neighbour, "xb") as file:
            file.write(data)
        os.replace(neighbour, path)
    except BaseException:
        if os.path.lexists(neighbour):
            os.unlink(neighbour)
        raise


# ---- resume ----

def differ(one, other):
    """The paths that differ between two trees or commits."""
    out = git("diff-tree", "-r", "--name-only", "--no-renames", "--ignore-submodules=none",
              "-z", one, other)[1]
    return [name for name in out.split("\0") if name]


def is_plan(step, name):
    return re.fullmatch(rf"steps/{step}-[^/]*\.md", name, re.DOTALL) is not None


def beyond(step, names, books):
    """The paths other than the step's plan files and, with `books`, PLAN.md and COUNT.jsonl."""
    return [n for n in names if not is_plan(step, n) and not (books and n in BOOKS)]


def plans(tree, step):
    """{path: (id, size)} of the plan files in a tree."""
    found = {}
    for entry in git("ls-tree", "-r", "-z", "-l", tree, "--", "steps/")[1].split("\0"):
        if not entry:
            continue
        meta, name = entry.split("\t", 1)
        _, kind, oid, size = meta.split()
        if kind == "blob" and is_plan(step, name):
            found[name] = (oid, int(size))
    return found


def has_plan(tree, fork, step):
    before = plans(fork, step)
    return any(size and before.get(name, (None,))[0] != oid
               for name, (oid, size) in plans(tree, step).items())


def named(names):
    return ", ".join(show(n) for n in names[:5]) + (", ..." if len(names) > 5 else "")


def dirty(*args):
    return git("status", "--porcelain", "-z", *args)[1] != ""


def own_commits(tip):
    base = "refs/heads/" + setting("integration_branch")
    return git("rev-list", "-n1", f"{base}..{tip}")[1].strip() != ""


def without_record():
    branch = current_branch()
    if branch is None or not branch.startswith("step-"):
        if dirty("--untracked-files=no"):
            return "ask", "no record, not on a step branch, and a tracked file is changed"
        return "none", "no record and no tracked file is changed"
    own = own_commits("HEAD")
    changed = dirty("--untracked-files=all", "--ignore-submodules=none")
    if not changed and not own:
        return "plan", f"no record, and nothing on {show(branch)} yet"
    return "ask", (f"no record, but {show(branch)} has "
                   + ("changed or untracked files" if changed else "commits of its own"))


def parking(commit):
    """Whether the commit parks its step: nothing under it counts as passed."""
    title = line("log", "-1", "--no-show-signature", "--format=%s", commit)
    return re.match(r"step [^:]*: parked: ", title) is not None


def parents(commit):
    return line("rev-list", "--parents", "-n1", commit).split()[1:]


def split_place(record, tip, tree, built_then):
    """With split_commit, the place of a step that passed and has commits since; else None.
    `built_then` is the built work of the record, counted as with_record counts it."""
    step, head = record["step"], record["head"]
    first, second = tip, None
    if parents(tip) != [head]:
        second, above = tip, parents(tip)
        if len(above) != 1 or parents(above[0]) != [head]:
            return None
        first = above[0]
    if (parking(tip) or parking(first) or not built_then
            or beyond(step, differ(record["tree"], first + "^{tree}"), True)):
        return None
    changed = differ(tip, tree)
    if second is None:
        if all(name in BOOKS for name in changed):
            return "count", "what passed is committed, and the status row and count line are not"
        return None
    both = differ(first, second)
    if not changed and both and all(name in BOOKS for name in both):
        return "pr", "what passed, the status row and the count line are committed"
    return None


def with_record(record):
    step, branch, at, head = record["step"], record["branch"], record["at"], record["head"]
    ref = "refs/heads/" + branch
    code, tip = git("rev-parse", "--verify", "--quiet", ref + "^{commit}", ok=(0, 1))
    if code:
        return "ask", f"the recorded branch {show(branch)} is gone"
    tip = tip.strip()
    tip_tree = line("rev-parse", tip + "^{tree}")
    if current_branch() == branch:
        tree = snapshot()
    elif dirty("--untracked-files=all", "--ignore-submodules=none"):
        return "ask", f"{show(branch)} is not checked out, and there are changed or untracked files"
    else:
        tree = tip_tree
    own = own_commits(tip)
    clean = tree == tip_tree
    fork = line("merge-base", "refs/heads/" + setting("integration_branch"), tip)

    # A parking commit holds work that nothing passed: count what is built from the fork point.
    base = fork if parking(head) else head
    built = beyond(step, differ(base, tree), True)
    built_then = beyond(step, differ(base, record["tree"]), True)
    parked = parking(tip)
    plan = has_plan(tree, fork, step)
    if (built_then and not built) or (not plan and has_plan(record["tree"], fork, step)):
        return "ask", "recorded work is no longer in the tree; look in `git stash list`"
    if tip != head:
        if at == "passed" and setting("split_commit") == "true":
            place = split_place(record, tip, tree, built_then)
            if place:
                return place
        elif (at == "passed" and built_then and clean
                and parents(tip) == [head]
                and not beyond(step, differ(record["tree"], tree), True)
                and not parked):
            return "pr", "what passed is committed"
        return "ask", (f"{show(branch)} is not at the recorded commit; differing from the record: "
                       + (named(differ(record["tree"], tree)) or "no path"))
    if at == "pr":
        if clean and parked:
            return "ask", "committed by the record, but the newest commit is a parking commit"
        if clean and own:
            return "pr", "committed, and nothing has changed since"
        return "ask", ("committed by the record, but " +
                       ("the tree has changed: " + named(differ(tip, tree)) if not clean
                        else "the branch has no commit of its own"))
    if at == "plan":
        other = beyond(step, differ(record["tree"], tree), False)
        if other:
            return "ask", "changed during planning: " + named(other)
        return "plan", "only the plan changed since the record"
    if at in ("verify", "passed"):
        other = beyond(step, differ(record["tree"], tree), at == "passed")
        if other:
            return "ask", "changed since the record: " + named(other)
    if built:
        if record["tier"] == "full" and not plan:
            return "ask", "there is built work, and no plan for it"
        if at == "build":
            return "build", "built work during a build"
        return "verify", ("built work under a parking commit: a full round" if clean and parked
                          else "built work that is not committed: a full round")
    if at in ("verify", "passed") and clean and any(
            one["kind"] == "review" and one["tree"] == tip_tree for one in record["rounds"]):
        return "verify", "nothing changed since a failed review: a full round"
    if at in ("verify", "passed") and clean and own and not parked:
        return "pr", "nothing to verify, and the branch has a commit of its own"
    if plan or record["tier"] != "full":
        return "build", "nothing is built yet"
    return "plan", "nothing is built and there is no plan"


def stop_line(one, more=""):
    return f"open stop: {one['id']} ({one['reason']}), {'sent' if one['sent'] else 'not sent'}{more}"


def resume():
    record, kept, place, why = None, [], "ask", ""
    try:
        os.chdir(line("rev-parse", "--show-toplevel"))
        path, damage = record_path(), None
        try:
            kept = load_kept(path)["stops"]
        except Refused as error:
            damage = error
        record = load(path)
        if damage is not None:
            raise damage
        place, why = without_record() if record is None else with_record(record)
    except Exception as error:  # noqa: BLE001
        why = str(error) if isinstance(error, Refused) else show(f"cannot tell: {error}")
    print(f"place: {place}")
    print(f"why: {why}")
    stops = [] if record is None else record["stops"]
    # An id that is in both files is the record's.
    kept = [one for one in kept if one["id"] not in {s["id"] for s in stops}]
    for one in stops:
        if one["answer"] is None:
            print(stop_line(one))
    for one in kept:
        if one["answer"] is None:
            print(stop_line(one, ", kept"))
    if kept:
        print("kept stops: " + json.dumps(kept))
    if record is not None:
        print("record: " + json.dumps(record, indent=2))
    return 0


# ---- writing ----

def stdin_text(what):
    value = sys.stdin.buffer.read().decode("utf-8", errors="replace")
    if not value.strip():
        raise Refused(f"no {what} on stdin")
    return value.rstrip("\n")


def now():
    return datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0, tzinfo=None)


def stamp(when):
    return when.strftime("%Y-%m-%dT%H:%M:%SZ")


def existing(path):
    record = load(path)
    if record is None:
        raise Refused("there is no record")
    return record


def mark(record):
    """Note HEAD and the tree as they are, on the step's branch only."""
    if current_branch() != record["branch"]:
        raise Refused(f"{show(record['branch'])} is not checked out")
    record["head"] = line("rev-parse", "HEAD")
    record["tree"] = snapshot()
    if "review" in record and record["review"]["commit"] != record["head"]:
        del record["review"]


def step_of(stop_id):
    return stop_id.rsplit("-", 1)[0]


def among(stops, wanted):
    return next((one for one in stops if one["id"] == wanted), None)


def open_stop(path, wanted):
    """(the open stop, a function that saves it). The record's stops first, then the kept ones."""
    try:
        record, damage = load(path), None
    except Refused as error:
        record, damage = None, error
    one = None if record is None else among(record["stops"], wanted)
    if one is not None:
        write = lambda: save(path, record)  # noqa: E731
    else:
        kept = load_kept(path)
        one = among(kept["stops"], wanted)
        if one is None:
            raise damage or Refused(f"no stop {show(wanted)}")
        write = lambda: save(stops_path(path), kept, validate_kept)  # noqa: E731
    if one["answer"] is not None:
        raise Refused(f"the stop {show(wanted)} has an answer already")
    return one, write


def start(path, step, tier):
    if not re.fullmatch(STEP, step) or tier not in TIERS:
        raise Usage
    if os.path.lexists(path):
        raise Refused("there is a record already; clear it first")
    branch = current_branch()
    if branch is None or not branch.startswith(f"step-{step}-"):
        raise Refused(f"the current branch is not step-{step}-<slug>")
    record = {"v": 1, "step": step, "branch": branch, "tier": tier, "escalated": None,
              "started": stamp(now()), "at": "plan" if tier == "full" else "build",
              "head": "", "tree": "", "rounds": [], "stops": []}
    mark(record)
    kept = load_kept(path)
    record["stops"] = [one for one in kept["stops"] if step_of(one["id"]) == step]
    save(path, record)
    # In this order: a run that dies in between leaves an id in both files, never in none.
    if record["stops"]:
        kept["stops"] = [one for one in kept["stops"] if step_of(one["id"]) != step]
        save(stops_path(path), kept, validate_kept)
    for one in record["stops"]:
        if one["answer"] is None:
            print(stop_line(one))


def at(path, stage, full=None):
    if stage not in STAGES or full not in (None, "full"):
        raise Usage
    record = existing(path)
    record["at"] = stage
    if full and record["tier"] != "full":
        record["escalated"], record["tier"] = record["tier"], "full"
    mark(record)
    save(path, record)


def round_(path, kind):
    if kind not in VERIFIER_KINDS:
        raise Usage
    record = existing(path)
    mark(record)
    record["at"] = "verify"
    record["rounds"].append({"kind": kind, "tree": record["tree"], "verdict": None, "blocking": None})
    save(path, record)


def verdict(path, outcome):
    if outcome not in VERDICTS:
        raise Usage
    record = existing(path)
    if not record["rounds"] or record["rounds"][-1]["verdict"] is not None:
        raise Refused("there is no round without a verdict")
    mark(record)
    last = record["rounds"][-1]
    last["verdict"] = outcome
    if outcome == "FAIL":
        last["blocking"] = stdin_text("BLOCKING list")
    record["at"] = "passed" if outcome == "PASS" else "build"
    save(path, record)


def review(path, what):
    if what not in ("asked", "reminded", "failed"):
        raise Usage
    record = existing(path)
    if record["at"] != "pr":
        raise Refused("the record is not at pr")
    if current_branch() != record["branch"]:
        raise Refused(f"{show(record['branch'])} is not checked out")
    if line("rev-parse", "HEAD") != record["head"]:
        raise Refused("HEAD is not the recorded commit")
    if what == "failed":
        if record["rounds"] and record["rounds"][-1]["verdict"] != "PASS":
            raise Refused("the last round is not a PASS")
        findings = stdin_text("findings of the review")
        mark(record)
        record["rounds"].append({"kind": "review", "tree": line("rev-parse", "HEAD^{tree}"),
                                 "verdict": "FAIL", "blocking": findings})
        record["at"] = "build"
        record.pop("review", None)
        save(path, record)
        return
    when = stamp(now())
    if what == "asked":
        record["review"] = {"commit": record["head"], "asked": when, "reminded": None}
    elif record.get("review", {}).get("commit") != record["head"]:
        raise Refused("no review was asked for")
    else:
        record["review"]["reminded"] = when
    save(path, record)
    print(when)


def stop(path, reason, *options):
    if reason not in STOPS:
        raise Usage
    if options:
        if len(options) != 2 or options[0] != "--step" or not re.fullmatch(STEP, options[1]):
            raise Usage
        step = options[1]
        try:
            record = load(path)
        except Refused:
            record = None
        if record is not None and record["step"] == step:
            raise Refused(f"step {step} has a record; leave out --step")
        data, write = load_kept(path), lambda d: save(stops_path(path), d, validate_kept)
    else:
        data, write = existing(path), lambda d: save(path, d)
        step = data["step"]
    what = stdin_text("text for the stop")
    when = now()
    taken = {one["id"] for one in data["stops"]}
    while f"{step}-{when:%Y%m%dT%H%M%SZ}" in taken:
        when += datetime.timedelta(seconds=1)
    new = f"{step}-{when:%Y%m%dT%H%M%SZ}"
    data["stops"].append({"id": new, "reason": reason, "text": what, "sent": False, "answer": None})
    write(data)
    print(new)


def sent(path, wanted):
    one, write = open_stop(path, wanted)
    one["sent"] = True
    write()


def answer(path, wanted, *options):
    ids = {}
    for name, value in zip(options[::2], options[1::2]):
        if name not in ("--message", "--turn") or name[2:] in ids or not value.strip():
            raise Usage
        ids[name[2:]] = value
    if len(options) % 2 or ("turn" in ids and "message" not in ids):
        raise Usage
    one, write = open_stop(path, wanted)
    one["answer"] = {"words": stdin_text("words of the operator"), "message": ids.get("message"),
                     "turn": ids.get("turn"), "time": stamp(now())}
    write()


def drop(path, wanted):
    try:
        record = load(path)
    except Refused:
        record = None
    if record is not None and among(record["stops"], wanted) is not None:
        raise Refused(f"the stop {show(wanted)} is in the record")
    kept = load_kept(path)
    one = among(kept["stops"], wanted)
    if one is None:
        raise Refused(f"no kept stop {show(wanted)}")
    if one["answer"] is not None:
        raise Refused(f"the stop {show(wanted)} has an answer already")
    kept["stops"].remove(one)
    save(stops_path(path), kept, validate_kept)


def park(path):
    record = existing(path)
    if record["stops"]:
        kept = load_kept(path)
        ids = {one["id"] for one in record["stops"]}
        kept["stops"] = [one for one in kept["stops"] if one["id"] not in ids] + record["stops"]
        # Saved before the record goes, so that no stop is ever in neither file.
        save(stops_path(path), kept, validate_kept)
    clear(path)


def clear(path):
    try:
        if os.path.isdir(path) and not os.path.islink(path):
            os.rmdir(path)
        else:
            os.unlink(path)
    except (FileNotFoundError, NotADirectoryError):
        pass


# command -> (function, fewest and most arguments)
COMMANDS = {"start": (start, 2, 2), "at": (at, 1, 2), "round": (round_, 1, 1),
            "verdict": (verdict, 1, 1), "review": (review, 1, 1), "stop": (stop, 1, 3), "sent": (sent, 1, 1),
            "answer": (answer, 1, 5), "drop": (drop, 1, 1), "park": (park, 0, 0),
            "clear": (clear, 0, 0)}


def main(argv):
    os.environ["GIT_OPTIONAL_LOCKS"] = "0"  # reading must not write the index
    try:
        if argv == ["resume"]:
            return resume()
        if not argv or argv[0] not in COMMANDS:
            raise Usage
        function, fewest, most = COMMANDS[argv[0]]
        if not fewest <= len(argv) - 1 <= most:
            raise Usage
        os.chdir(line("rev-parse", "--show-toplevel"))
        function(record_path(), *argv[1:])
        return 0
    except Usage:
        print(__doc__, file=sys.stderr)
        return 2
    except Refused as error:
        print(f"step-loop progress: {error}", file=sys.stderr)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop progress: {show(str(error))}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
