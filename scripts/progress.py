#!/usr/bin/env python3
"""The step in progress, for a /step-loop:step session that has to pick it up.

  progress.py resume                    where to go on: plan, build, verify, pr, ask or none
  progress.py start <NN> <tier>         begin the record of the step on the current branch
  progress.py at <stage> [full]         what comes next: plan, build, verify, passed or pr
  progress.py round <full|lite|recheck> a verifier is about to go out
  progress.py verdict <PASS|FAIL>       the last round's outcome; FAIL reads the findings on stdin
  progress.py stop <reason>             record a stop, its text on stdin; prints its id
  progress.py sent <id>                 the stop was sent
  progress.py answer <id> [--message <id>] [--turn <id>]   the operator's words on stdin
  progress.py clear                     remove the record

The record is <unattended_log>progress.json. It is never proof: resume compares it with git.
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
    keys(record, KEYS, "the record")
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
    for one in record["rounds"]:
        keys(one, ROUND_KEYS, "a round")
        need(one["kind"] in VERIFIER_KINDS and matches(oid, one["tree"]), "a round")
        need(one["verdict"] is None or one["verdict"] in VERDICTS, "a verdict")
        need(text(one["blocking"]) if one["verdict"] == "FAIL" else one["blocking"] is None,
             "a round's findings")
    ids = set()
    for one in record["stops"]:
        keys(one, STOP_KEYS, "a stop")
        need(matches(re.escape(record["step"]) + r"-[0-9]{8}T[0-9]{6}Z", one["id"])
             and one["id"] not in ids, "a stop's id")
        ids.add(one["id"])
        need(one["reason"] in STOPS and text(one["text"]) and type(one["sent"]) is bool, "a stop")
        answer = one["answer"]
        if answer is not None:
            keys(answer, ANSWER_KEYS, "an answer")
            need(text(answer["words"]), "an answer's words")
            need(all(answer[k] is None or text(answer[k]) for k in ("message", "turn")), "an answer's ids")
            need(answer["turn"] is None or answer["message"] is not None, "a turn without a message")
            utc(answer["time"])


def load(path):
    """The record, or None if there is none. Raises Refused if the file is damaged."""
    try:
        mode = os.lstat(path).st_mode
    except (FileNotFoundError, NotADirectoryError):
        return None
    try:
        need(stat.S_ISREG(mode), "not a regular file")
        with open(path, "rb") as file:
            record = json.loads(file.read().decode("ascii"))
        validate(record)
    except Exception as error:  # noqa: BLE001
        raise Refused(f"the record {show(path)} is damaged: {show(str(error))}")
    return record


def save(path, record):
    """Replace the file in one move, and only where git ignores it."""
    validate(record)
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

    built = beyond(step, differ(head, tree), True)
    built_then = beyond(step, differ(head, record["tree"]), True)
    plan = has_plan(tree, fork, step)
    if (built_then and not built) or (not plan and has_plan(record["tree"], fork, step)):
        return "ask", "recorded work is no longer in the tree; look in `git stash list`"
    if tip != head:
        if (at == "passed" and built_then and clean
                and line("rev-list", "--parents", "-n1", tip).split()[1:] == [head]
                and not beyond(step, differ(record["tree"], tree), True)
                and not re.match(r"step [^:]*: parked: ",
                                 line("log", "-1", "--no-show-signature", "--format=%s", tip))):
            return "pr", "what passed is committed"
        return "ask", (f"{show(branch)} is not at the recorded commit; differing from the record: "
                       + (named(differ(record["tree"], tree)) or "no path"))
    if at == "pr":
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
        return "verify", "built work that is not committed: a full round"
    if at in ("verify", "passed") and clean and own:
        return "pr", "nothing to verify, and the branch has a commit of its own"
    if plan or record["tier"] != "full":
        return "build", "nothing is built yet"
    return "plan", "nothing is built and there is no plan"


def resume():
    record, place, why = None, "ask", ""
    try:
        os.chdir(line("rev-parse", "--show-toplevel"))
        record = load(record_path())
        place, why = without_record() if record is None else with_record(record)
    except Exception as error:  # noqa: BLE001
        why = str(error) if isinstance(error, Refused) else show(f"cannot tell: {error}")
    print(f"place: {place}")
    print(f"why: {why}")
    if record is not None:
        for one in record["stops"]:
            if one["answer"] is None:
                print(f"open stop: {one['id']} ({one['reason']}), {'sent' if one['sent'] else 'not sent'}")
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


def open_stop(record, wanted):
    for one in record["stops"]:
        if one["id"] == wanted:
            if one["answer"] is not None:
                raise Refused(f"the stop {show(wanted)} has an answer already")
            return one
    raise Refused(f"no stop {show(wanted)}")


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
    save(path, record)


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


def stop(path, reason):
    if reason not in STOPS:
        raise Usage
    record = existing(path)
    what = stdin_text("text for the stop")
    when = now()
    taken = {one["id"] for one in record["stops"]}
    while f"{record['step']}-{when:%Y%m%dT%H%M%SZ}" in taken:
        when += datetime.timedelta(seconds=1)
    new = f"{record['step']}-{when:%Y%m%dT%H%M%SZ}"
    record["stops"].append({"id": new, "reason": reason, "text": what, "sent": False, "answer": None})
    save(path, record)
    print(new)


def sent(path, wanted):
    record = existing(path)
    open_stop(record, wanted)["sent"] = True
    save(path, record)


def answer(path, wanted, *options):
    ids = {}
    for name, value in zip(options[::2], options[1::2]):
        if name not in ("--message", "--turn") or name[2:] in ids or not value.strip():
            raise Usage
        ids[name[2:]] = value
    if len(options) % 2 or ("turn" in ids and "message" not in ids):
        raise Usage
    record = existing(path)
    one = open_stop(record, wanted)
    one["answer"] = {"words": stdin_text("words of the operator"), "message": ids.get("message"),
                     "turn": ids.get("turn"), "time": stamp(now())}
    save(path, record)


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
            "verdict": (verdict, 1, 1), "stop": (stop, 1, 1), "sent": (sent, 1, 1),
            "answer": (answer, 1, 5), "clear": (clear, 0, 0)}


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
