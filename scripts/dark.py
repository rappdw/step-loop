#!/usr/bin/env python3
"""Dark mode switched by a message of the operator's, for the skill agent-dark.

  dark.py on  --from <address> --message <id> [--turn <id>] [--sent <time>]
              [--until <time> [--zone <zone>]] [--max-steps <n>]      the operator's words on stdin
  dark.py off --from <address> --message <id> [--turn <id>]           the operator's words on stdin
  dark.py replied <message id>      the reply to that request is sent
  dark.py status                    the marker, and the requests without a reply

--until is HH:MM, with --zone, or 2026-02-01T07:00 followed by Z or an offset such as +01:00;
--sent is the second of these. --zone is Z, UTC, an offset or a name such as Europe/Stockholm.

on and off do something only if dark_from_stops_to is true in STEP-LOOP.md as origin's
integration branch has it, and --from is exactly its stops_to. The first line of the reply is
on or off (exit 0), refused or handled (exit 1); go by that line. Wrong arguments give exit 2
and record nothing. The requests are kept in <unattended_log>dark.json: a message works once.
"""
import datetime
import os
import re
import signal
import stat
import sys

sys.dont_write_bytecode = True  # importing the other scripts must not write into the plugin
from progress import (Refused, Usage, git, keys, line, load, need, now, save,  # noqa: E402
                      setting as working_setting, show, stamp, stdin_text, text, utc)
from start import leave, setting  # noqa: E402

KEY = "dark_from_stops_to"
HOURS = datetime.timedelta(hours=12)
LONGEST = datetime.timedelta(hours=24)
DAY = datetime.timedelta(days=1)
OFFSET = r"[+-](?:[01][0-9]|2[0-3]):[0-5][0-9]"
FULL = rf"([0-9]{{4}}-[0-9]{{2}}-[0-9]{{2}}T[0-9]{{2}}:[0-9]{{2}}(?::[0-9]{{2}})?)(Z|{OFFSET})"
CLOCK = r"([01][0-9]|2[0-3]):([0-5][0-9])"
REQUEST_KEYS = ("kind", "message", "turn", "words", "time", "result", "replied")


# ---- times ----

def offset(value):
    """A timezone for Z or +hh:mm."""
    if value == "Z":
        return datetime.timezone.utc
    minutes = int(value[1:3]) * 60 + int(value[4:6])
    return datetime.timezone(datetime.timedelta(minutes=-minutes if value[0] == "-" else minutes))


def naive_utc(aware):
    """Times are compared in UTC: two of one zone would be compared by the clock on the wall."""
    return aware.astimezone(datetime.timezone.utc).replace(tzinfo=None)


def full_time(value):
    """The naive UTC time of 2026-02-01T07:00[:00] with Z or an offset. Raises ValueError."""
    match = re.fullmatch(FULL, value)
    if match is None:
        raise ValueError("not a time")
    local, zone = match.groups()
    form = "%Y-%m-%dT%H:%M:%S" if len(local) == 19 else "%Y-%m-%dT%H:%M"
    try:
        return naive_utc(datetime.datetime.strptime(local, form).replace(tzinfo=offset(zone)))
    except OverflowError:
        raise ValueError("not a time") from None


def zone_of(name):
    if name in ("Z", "UTC"):
        return datetime.timezone.utc
    if re.fullmatch(OFFSET, name):
        return offset(name)
    try:
        import zoneinfo
        return zoneinfo.ZoneInfo(name)
    except Exception:  # noqa: BLE001
        raise Refused(f"unknown time zone {show(name)}; give an offset such as +01:00, "
                      "or a name such as Europe/Stockholm") from None


def ends(until, zone, sent, start):
    """When dark mode ends. `sent` (or None) and `start` are naive UTC, as is the result.

    A time without a date, and the default, count from when the message was sent.
    """
    base = start if sent is None else min(sent, start)
    if until is None:
        if base + HOURS <= start:
            raise Refused(f"the message was sent at {stamp(base)}, and the 12 hours from then "
                          "have passed")
        return start + HOURS
    clock = re.fullmatch(CLOCK, until)
    if clock is None:
        end = full_time(until)
        if end <= start:
            raise Refused(f"{stamp(end)} has passed")
        if end - start > LONGEST:
            raise Refused(f"{stamp(end)} is more than 24 hours away")
        return end
    there = zone_of(zone)
    today = base.replace(tzinfo=datetime.timezone.utc).astimezone(there).date()
    wall = datetime.time(int(clock.group(1)), int(clock.group(2)))
    # Both folds: an hour that the clock shows twice comes first with fold 0.
    times = [naive_utc(datetime.datetime.combine(today + DAY * days, wall, there).replace(fold=fold))
             for days in (-1, 0, 1, 2) for fold in (0, 1)]
    end = min(one for one in times if one > base)
    if end <= start:
        raise Refused(f"the message was sent at {stamp(base)}, and the next {until} after that "
                      f"was {stamp(end)}, which has passed")
    return end


# ---- the file of requests ----

def is_id(value):
    return isinstance(value, str) and value != "" and \
        all(c.isprintable() and not c.isspace() for c in value)


def validate(data):
    keys(data, ("v", "requests"), "the file")
    need(type(data["v"]) is int and data["v"] == 1, "v")
    need(isinstance(data["requests"], list), "requests")
    for one in data["requests"]:
        keys(one, REQUEST_KEYS, "a request")
        need(one["kind"] in ("on", "off"), "kind")
        need(is_id(one["message"]) and (one["turn"] is None or is_id(one["turn"])), "an id")
        need(text(one["words"]), "words")
        utc(one["time"])
        need(one["result"] is None or text(one["result"]), "result")
        need(type(one["replied"]) is bool, "replied")


def log_directory():
    return working_setting("unattended_log", ".step-decisions/")


def requests_of(log):
    """(the file's path, its content)."""
    path = os.path.join(log, "dark.json")
    data = load(path, validate, "the file of requests")
    return path, {"v": 1, "requests": []} if data is None else data


# ---- the marker ----

def markers(log):
    """Where a marker is: the second form is <unattended_log>DARK taken literally."""
    places = [os.path.join(log, "DARK"), log + "DARK"]
    return [p for n, p in enumerate(places) if p not in places[:n] and os.path.lexists(p)]


def read_marker(path):
    """{path, state: on, expired or unreadable, rows, until, log}."""
    rows = []
    try:
        if stat.S_ISREG(os.stat(path).st_mode):  # never wait on a pipe
            with open(path, "rb") as file:
                rows = file.read(65536).decode("utf-8", errors="replace").splitlines()
    except OSError:
        pass

    def values(name):
        return [r[len(name) + 1:].strip() for r in rows if r.startswith(name + ":")]

    state, until, found = "unreadable", None, values("until")
    if len(found) == 1:
        try:
            until = full_time(found[0])
            state = "on" if until > now() else "expired"
        except ValueError:
            pass
    return {"path": path, "state": state, "rows": rows, "until": until,
            "log": next((v for v in values("log") if v), None)}


def strongest(found):
    """The marker that says what the state is, or None."""
    order = ("on", "unreadable", "expired")
    return min(found, key=lambda m: order.index(m["state"]), default=None)


def ignored(path):
    if git("check-ignore", "-q", "--", path, ok=(0, 1, 128))[0] != 0:
        raise Refused(f"{show(path)} is not ignored by git, so nothing is written")


def safe(value):
    """A line of a file, safe to print on one row."""
    return "".join(c if c.isprintable() else "?" for c in value)


# ---- on and off ----

def switch_on(log, options, branch):
    found = [read_marker(p) for p in markers(log)]
    there = strongest(found)
    if there is not None and there["state"] == "on":
        raise Refused(f"dark mode is on already, until {stamp(there['until'])} "
                      f"({safe(there['path'])})")
    if there is not None and there["state"] == "unreadable":
        raise Refused(f"there is a dark-mode marker that cannot be read ({safe(there['path'])}); "
                      "switch dark mode off first")
    started = now()
    sent = full_time(options["sent"]) if "sent" in options else None
    until = ends(options.get("until"), options.get("zone"), sent, started)
    steps = str(int(options["max-steps"])) if "max-steps" in options else "none"
    commit = line("rev-parse", f"refs/remotes/origin/{branch}")

    marker = os.path.join(log, "DARK")
    neighbour = marker + ".tmp"
    ignored(marker)
    ignored(neighbour)
    os.makedirs(os.path.dirname(marker) or ".", exist_ok=True)
    heading = (f"# Dark run, {stamp(started)} to {stamp(until)}\n\n"
               f"- Limits: until {stamp(until)}, max_steps {steps}\n"
               f"- Branch: {branch}, at {commit}\n"
               f"- Switched on by message {options['message']}\n")
    number = 1
    while True:
        name = f"dark-{started:%Y%m%d-%H%MZ}{'' if number == 1 else f'-{number}'}.md"
        record = os.path.join(log, name)
        ignored(record)
        try:
            with open(record, "xb") as file:  # never over a log
                file.write(heading.encode("utf-8", errors="replace"))
            break
        except FileExistsError:
            number += 1
    rows = [f"started: {stamp(started)}", f"until: {stamp(until)}", f"max_steps: {steps}",
            f"log: {record}"]
    try:
        if os.path.lexists(neighbour):
            os.unlink(neighbour)
        with open(neighbour, "xb") as file:
            content = "\n".join(rows + [f"message: {options['message']}"]) + "\n"
            file.write(content.encode("utf-8", errors="replace"))
        os.replace(neighbour, marker)
    except BaseException as error:
        os.unlink(record)
        if os.path.isfile(neighbour):
            os.unlink(neighbour)
        if isinstance(error, OSError):
            raise Refused(f"cannot write the marker: {show(str(error))}") from None
        raise
    for one in found:  # an expired one at the other place
        if one["path"] != marker:
            try:
                os.unlink(one["path"])
            except OSError:  # the new marker stands; say nothing that is not so
                print(f"step-loop dark: the expired {safe(one['path'])} is still there",
                      file=sys.stderr)
    return f"on until {stamp(until)}", ["on", f"marker: {marker}"] + rows


def switch_off(log):
    places = markers(log)
    for path in places:
        if stat.S_ISDIR(os.lstat(path).st_mode):
            raise Refused(f"the marker {safe(path)} is a directory, which is not removed")
    found = [read_marker(p) for p in places]
    there = strongest(found)
    was = "off" if there is None else there["state"]
    named = None if there is None else there["log"]
    for path in places:
        os.unlink(path)
    return f"off, was {was}", ["off", f"was: {was}", f"log: {safe(named or 'none')}"]


def answer(rows, status):
    """Write the whole reply in one go."""
    sys.stdout.write("\n".join(rows) + "\n")
    return status


def reason(error):
    return str(error) if isinstance(error, Refused) else show(f"cannot tell: {error}")


def request(kind, options, words):
    try:
        os.chdir(line("rev-parse", "--show-toplevel"))
        log = log_directory()
        path, data = requests_of(log)
        ids = {options["message"], options.get("turn")} - {None}
        for one in data["requests"]:
            if ids & {one["message"], one["turn"]}:
                return answer(["handled",
                               f"was: {one['kind']}, {one['time']}, "
                               f"{safe(one['result'] or 'not finished')}",
                               f"replied: {'yes' if one['replied'] else 'no'}"], 1)
        entry = {"kind": kind, "message": options["message"], "turn": options.get("turn"),
                 "words": words, "time": stamp(now()), "result": None, "replied": False}
        data["requests"].append(entry)
        # Used up before it is acted on, so that it never works twice.
        save(path, data, validate)
    except Exception as error:  # noqa: BLE001
        return answer(["refused", "why: " + reason(error)], 1)
    try:
        where, published = leave(KEY)
        given = setting(published, "stops_to")
        if given is None or not given[0]:
            raise Refused(f"stops_to is missing in {where}")
        if given[0] != options["from"]:
            raise Refused(f"{show(options['from'])} is not the stops_to address in {where}")
        if kind == "on":
            result, rows = switch_on(log, options, setting(published, "integration_branch")[0])
        else:
            result, rows = switch_off(log)
        status = 0
    except Exception as error:  # noqa: BLE001
        why = reason(error)
        result, rows, status = "refused: " + why, ["refused", "why: " + why], 1
    entry["result"] = result
    try:
        save(path, data, validate)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop dark: the result is not recorded: {reason(error)}", file=sys.stderr)
    return answer(rows, status)


# ---- replied and status ----

def replied(wanted):
    os.chdir(line("rev-parse", "--show-toplevel"))
    path, data = requests_of(log_directory())
    found = [one for one in data["requests"] if one["message"] == wanted]
    if not found:
        raise Refused(f"no request by message {show(wanted)}")
    for one in found:
        one["replied"] = True
    save(path, data, validate)
    return 0


def status():
    os.chdir(line("rev-parse", "--show-toplevel"))
    log = log_directory()
    there = strongest([read_marker(p) for p in markers(log)])
    rows = ["dark: off"] if there is None else \
        [f"dark: {there['state']}"] + [safe(r) for r in there["rows"]]
    try:
        rows += [f"no reply yet: {one['message']} ({one['kind']}, {one['time']}, "
                 f"{safe(one['result'] or 'not finished')})"
                 for one in requests_of(log)[1]["requests"] if not one["replied"]]
    except Refused as error:
        rows.append(f"requests: {error}")
    return answer(rows, 0)


# ---- arguments ----

def parse(kind, argv):
    """The options of on and off, all of them checked. Raises Usage with what is wrong."""
    allowed = ["from", "message", "turn"]
    if kind == "on":
        allowed += ["sent", "until", "zone", "max-steps"]
    options = {}
    for n in range(0, len(argv), 2):
        name = argv[n][2:]
        if not argv[n].startswith("--") or name not in allowed:
            raise Usage(f"unknown option {show(argv[n])}")
        if name in options:
            raise Usage(f"--{name} is there twice")
        if n + 1 == len(argv) or not argv[n + 1] or argv[n + 1].startswith("--"):
            raise Usage(f"--{name} has no value")
        options[name] = argv[n + 1]
    for name in ("from", "message"):
        if name not in options:
            raise Usage(f"--{name} is missing")
    for name in ("message", "turn"):
        if name in options and not is_id(options[name]):
            raise Usage(f"--{name}: an id has no white space and no control character")
    until = options.get("until")
    clock = until is not None and re.fullmatch(CLOCK, until) is not None
    for name in ("sent", "until"):
        if name in options and not (name == "until" and clock):
            try:
                full_time(options[name])
            except ValueError:
                raise Usage(f"--{name}: not a time with Z or an offset: {show(options[name])}") \
                    from None
    if clock and "zone" not in options:
        raise Usage(f"--until {until} needs --zone")
    if "zone" in options and not clock:
        raise Usage("--zone goes with --until HH:MM only")
    steps = options.get("max-steps")
    if steps is not None and not (re.fullmatch(r"[0-9]{1,9}", steps) and int(steps) >= 1):
        raise Usage(f"--max-steps: not a whole number from 1: {show(steps)}")
    return options


def main(argv):
    os.environ["GIT_OPTIONAL_LOCKS"] = "0"  # reading must not write the index
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")
    # Ended from outside, still leave no process behind: unwind through start.run().
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(2))
    try:
        if argv == ["status"]:
            return status()
        if len(argv) == 2 and argv[0] == "replied":
            return replied(argv[1])
        if not argv or argv[0] not in ("on", "off"):
            raise Usage
        options = parse(argv[0], argv[1:])
        try:
            words = stdin_text("words of the operator")
        except Refused as error:
            raise Usage(str(error)) from None
        return request(argv[0], options, words)
    except Usage as error:
        print(f"step-loop dark: {error}" if str(error) else __doc__, file=sys.stderr)
        return 2
    except Refused as error:
        print(f"step-loop dark: {error}", file=sys.stderr)
    except Exception as error:  # noqa: BLE001
        print(f"step-loop dark: {show(str(error))}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
