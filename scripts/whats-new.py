#!/usr/bin/env python3
"""The upgrade notes that /step-loop:whats-new shows.

  whats-new.py [--since X.Y.Z]

Compares set_up_for in this repository's STEP-LOOP.md (or --since) with the installed plugin's
version and prints the sections "Upgrading to X.Y.Z" of its README after the first version and
up to the installed one, newest first. The first line is new, unknown, same or older (exit 0);
exit 1 gives the reason on stderr, exit 2 the usage. It writes nothing.
"""
import json
import os
import re
import sys

sys.dont_write_bytecode = True  # importing the other scripts must not write into the plugin
from progress import Refused, line, show  # noqa: E402
from start import SETTINGS, setting  # noqa: E402

KEY = "set_up_for"
NUMBER = r"(?:0|[1-9][0-9]*)"
VERSION = rf"{NUMBER}\.{NUMBER}\.{NUMBER}"


def version(value):
    """X.Y.Z as numbers, or None."""
    if not isinstance(value, str) or not re.fullmatch(VERSION, value):
        return None
    return tuple(int(part) for part in value.split("."))


def read(path):
    with open(path, encoding="utf-8", errors="replace") as file:
        return file.read()


def recorded(content):
    """(the version of the line, None), or (None, why there is none)."""
    try:
        found = setting(content, KEY)
    except Refused as error:
        return None, str(error)
    if found is None:
        return None, f"{KEY} is missing in {SETTINGS}"
    value = found[0]
    if version(value) is None:
        return None, f"{KEY} in {SETTINGS} is no version: {show(value) or 'it is empty'}"
    return value, None


def sections(readme):
    """(version, lines) of each upgrade note, in the README's order."""
    found, rows, code = [], None, False
    for row in readme.split("\n"):
        row = row.rstrip()
        if row.lstrip().startswith("```"):
            code = not code
        elif not code and re.match(r"#{1,3}(?:[ \t]|$)", row):
            heading = re.fullmatch(rf"### Upgrading to ({VERSION})", row)
            rows = None
            if heading:
                rows = []
                found.append((version(heading.group(1)), rows))
        if rows is not None:
            rows.append(row)
    for _, rows in found:
        while rows and not rows[-1]:
            rows.pop()
    return found


def report(since):
    """The whole output, as lines."""
    plugin = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
    path = os.path.join(line("rev-parse", "--show-toplevel"), SETTINGS)
    if not os.path.isfile(path):
        raise Refused(f"there is no {SETTINGS} here")
    value = json.loads(read(os.path.join(plugin, ".claude-plugin", "plugin.json"))).get("version")
    installed = version(value)
    if installed is None:
        raise Refused(f"the plugin's version is no X.Y.Z: {show(value)}")
    why = None
    if since is None:
        since, why = recorded(read(path))
    first = version(since)
    if first == installed:
        return ["same", f"installed: {value}"]
    if first is not None and first > installed:
        return ["older", f"from: {since}", f"installed: {value}"]
    readme = os.path.join(plugin, "README.md")
    notes = sorted((one for one in sections(read(readme))
                    if one[0] <= installed and (first is None or one[0] > first)),
                   key=lambda one: one[0], reverse=True)
    names = [".".join(map(str, number)) for number, _ in notes]
    out = ["unknown", f"why: {why}"] if first is None else ["new", f"from: {since}"]
    out += [f"installed: {value}", "notes: " + (", ".join(names) or "none")]
    if value not in names:
        out.append(f"no notes for: {value}")
    out.append(f"in: {readme}")
    for _, rows in notes:
        out += [""] + rows
    return out


def main(argv):
    # A character that the locale cannot print must not stop the output.
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")
    since = None
    if argv:
        if len(argv) != 2 or argv[0] != "--since" or version(argv[1]) is None:
            print(__doc__, file=sys.stderr)
            return 2
        since = argv[1]
    try:
        out = report(since)
    except Exception as error:  # noqa: BLE001
        reason = str(error) if isinstance(error, Refused) else show(f"cannot tell: {error}")
        print(f"step-loop whats-new: {reason}", file=sys.stderr)
        return 1
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
