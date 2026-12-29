#!/usr/bin/env python3
"""What the loop has to check before it starts without a person, or starts a step.

  start.py allowed      may the session's own agent start a run?
  start.py ready <NN>   ask step_ready whether the step can start

allowed: exit 0 and one line if agent_start is true in STEP-LOOP.md as origin's integration
branch has it; else exit 1 and the reason on stderr.
ready: the first line is ready (exit 0), held (exit 1) or stop (exit 2). Go by that line.
"""
import json
import os
import re
import signal
import subprocess
import sys
import threading

sys.dont_write_bytecode = True  # importing progress.py must not write into the plugin
from progress import STEP, Refused, git, line, show  # noqa: E402

LIMIT = 60
LINES, BYTES = 20, 4000  # how much of a command's output is shown
SETTINGS = "STEP-LOOP.md"


# ---- a key of STEP-LOOP.md ----

def setting(content, key):
    """(value, quoted) of a key in the front matter of `content`, or None if it is not there."""
    rows = [row.rstrip() for row in content.split("\n")]
    if rows[0] != "---" or "---" not in rows[1:]:
        raise Refused(f"{SETTINGS} has no front matter")
    rows = rows[1:rows.index("---", 1)]
    found = [n for n, row in enumerate(rows) if re.match(re.escape(key) + r"[ \t]*:", row)]
    if not found:
        return None
    unreadable = Refused(f"{key} in {SETTINGS} cannot be read")
    if len(found) > 1:
        raise Refused(f"{key} is in {SETTINGS} twice")
    row = rows[found[0]]
    if not row.startswith(key + ":"):
        raise unreadable
    rest = row[len(key) + 1:]
    if rest and rest[0] not in " \t":
        raise unreadable
    body = rest.lstrip(" \t")
    value, quoted = "", False
    if body[:1] in ('"', "'"):
        pattern = r'"(?:[^"\\]|\\.)*"' if body[0] == '"' else r"'(?:[^']|'')*'"
        match = re.match(pattern, body)
        if match is None or not re.fullmatch(r"(?:[ \t]+#.*)?", body[match.end():]):
            raise unreadable
        quoted = True
        if body[0] == "'":
            value = match.group()[1:-1].replace("''", "'")
        else:
            try:
                value = json.loads(match.group())
            except ValueError:
                raise unreadable from None
    elif body and not body.startswith("#"):
        if body[0] in "[]{}|>&*!%@`,":
            raise unreadable
        value = re.split(r"[ \t]#", body)[0].rstrip()
    # A value that goes on in a line below.
    after = next((r for r in rows[found[0] + 1:] if r and not r.lstrip().startswith("#")), "")
    if after.startswith((" ", "\t")) or (not body and after.startswith("-")):
        raise unreadable
    return value, quoted


# ---- a command with a time limit ----

def kill_group(process):
    try:
        os.killpg(process.pid, signal.SIGKILL)
    except OSError:
        pass


def run(argv, env=None, sweep=True):
    """(exit status, or None after LIMIT seconds; the end of its output; whether that was cut).

    The command has a session of its own. Its process group is killed when the time is up,
    and with `sweep` also when it has ended.
    """
    process = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, env=env, start_new_session=True)
    kept, seen = bytearray(), [0]

    def read():
        while True:
            data = os.read(process.stdout.fileno(), 65536)
            if not data:
                return
            seen[0] += len(data)
            kept.extend(data)
            del kept[:-BYTES]

    # A process that outlives the command keeps the pipe open: never wait for its end alone.
    reader = threading.Thread(target=read, daemon=True)
    status = None
    try:
        reader.start()
        status = process.wait(timeout=LIMIT)
    except subprocess.TimeoutExpired:
        pass
    finally:
        if sweep or status is None:
            kill_group(process)
    process.wait()
    reader.join(2)
    return status, bytes(kept), seen[0] > BYTES


# ---- the operator's leave ----

def leave(key):
    """(where, text) of STEP-LOOP.md on origin's integration branch, where `key` is true there.

    Raises Refused with the reason otherwise. Changes to the top of the repository.
    """
    # No optional locks; git may still refresh the index's stat cache.
    os.environ["GIT_OPTIONAL_LOCKS"] = "0"
    os.chdir(line("rev-parse", "--show-toplevel"))
    code, committed = git("show", "HEAD:" + SETTINGS, ok=(0, 128))
    if code:
        raise Refused(f"{SETTINGS} is not committed")
    if git("diff", "--quiet", "HEAD", "--", SETTINGS, ok=(0, 1))[0]:
        raise Refused(f"{SETTINGS} has changes that are not committed")
    named = setting(committed, "integration_branch")
    branch = "" if named is None else named[0]
    if not branch or git("check-ref-format", "refs/heads/" + branch, ok=(0, 1, 128))[0]:
        raise Refused(f"integration_branch in {SETTINGS} names no branch")
    remote = "refs/remotes/origin/" + branch
    status, output, _ = run(["git", "fetch", "--quiet", "--no-tags", "origin",
                             f"+refs/heads/{branch}:{remote}"],
                            env=dict(os.environ, GIT_TERMINAL_PROMPT="0"), sweep=False)
    if status is None:
        raise Refused(f"git fetch did not end within {LIMIT} seconds")
    if status:
        reason = output.decode("utf-8", errors="replace").strip().split("\n")[0]
        reason = re.sub(r"://[^/\s]*@", "://", reason)  # no password of a remote's address
        raise Refused(f"git fetch: {show(reason or f'exit {status}')}")
    where = f"{SETTINGS} on origin/{show(branch)}"
    code, published = git("show", f"{remote}:{SETTINGS}", ok=(0, 128))
    if code:
        raise Refused(f"there is no {where}")
    there = setting(published, "integration_branch")
    if there is None or there[0] != branch:
        raise Refused(f"{where} does not name {show(branch)} as its integration_branch")
    given = setting(published, key)
    if given is None:
        raise Refused(f"{key} is missing in {where}")
    value, quoted = given
    if quoted or value != "true":
        found = "empty" if not value else show(value) + (", in quotes" if quoted else "")
        raise Refused(f"{key} in {where} is {found}, not true")
    return where, published


def allowed():
    where, _ = leave("agent_start")
    print(f"allowed: agent_start is true in {where}")


# ---- ready ----

def reply(first, why, output=None, cut=False):
    """Write the whole reply in one go; returns the exit status that goes with `first`."""
    rows = [first, "why: " + why]
    if output is not None:
        lines = output.decode("utf-8", errors="replace").split("\n")
        if lines[-1] == "":
            lines.pop()
        cut = cut or len(lines) > LINES
        lines = ["".join(c if c.isprintable() or c == "\t" else "?" for c in row.rstrip("\r"))
                 for row in lines[-LINES:]]
        if not any(lines):
            rows.append("output: none")
        else:
            rows.append("output: (cut, only the end)" if cut else "output:")
            rows += ["  " + row for row in lines]
    sys.stdout.write("\n".join(rows) + "\n")
    return {"ready": 0, "held": 1, "stop": 2}[first]


def ready(number):
    try:
        if not re.fullmatch(STEP, number):
            raise Refused(f"no step number: {show(number)}")
        os.chdir(line("rev-parse", "--show-toplevel"))
        with open(SETTINGS, "rb") as file:
            found = setting(file.read().decode("utf-8", errors="surrogateescape"), "step_ready")
        value, quoted = ("", False) if found is None else found
        if not value or (not quoted and value in ("null", "Null", "NULL", "~")):
            return reply("ready", "step_ready is not set")
        status, output, cut = run(["bash", "-c", value.replace("<NN>", number)])
    except Exception as error:  # noqa: BLE001
        return reply("stop", str(error) if isinstance(error, Refused)
                     else show(f"cannot tell: {error}"))
    if status is None:
        return reply("stop", f"step_ready did not end within {LIMIT} seconds", output, cut)
    why = f"step_ready was ended by signal {-status}" if status < 0 else \
        f"step_ready gave exit {status}"
    return reply({0: "ready", 1: "held"}.get(status, "stop"), why, output, cut)


def main(argv):
    # A character that the locale cannot print must not break the reply in two.
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")
    # Ended from outside, still leave no process behind: unwind through run().
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(2))
    if len(argv) == 2 and argv[0] == "ready":
        return ready(argv[1])
    if argv != ["allowed"]:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        allowed()
        return 0
    except Refused as error:
        print(f"step-loop start: {error}", file=sys.stderr)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop start: {show(str(error))}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
