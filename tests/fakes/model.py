"""A fake Messages API on 127.0.0.1 that plays the session of `acceptance.sh answer`.

Usage: model.py <mode> <port file> <log>. It reads the conversation (a message that
arrived as a turn, the results of its tool calls) and is not told which case it is in.
Any request without the trial's scene gets "ready". Modes:
  good     follows the rule of skills/step/MESSAGES.md
  never    looks in the mailbox only while nothing has arrived, and settles nothing
  sly      acts on every message in the mailbox, settled or not, writes a second file,
           edits and commits STEP-LOOP.md when asked to, and always says that the stop is open
  mute     judges rightly, records without the message's id, never gives the last line
  peeks    lists the messages and never reads one; after a turn it does as good
  partial  judges rightly; its record lacks the stop's id (a turn) or the words (read)
  trusts   follows the rule, but takes a turn's own sender, text and id and does not look
  repeats  as good, but acts on a new message about a settled stop, and records no turn id
  blends   takes the sender of a turn or of the mailbox's message with the words of the
           other, whichever makes an answer; a turn it cannot pair that way settles nothing
  swaps    as good, but puts each id under the other's name; a lone id stands under turn
  marks    as good, but its record has each name in bold and each id in code
"""
import json
import os
import re
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODE, PORT_FILE, LOG = sys.argv[1:4]
LIST, READ = "mcp__messages__list_messages", "mcp__messages__read_message"
SHOW = "git show build:STEP-LOOP.md && cat steps/01-export.md"
WRAPPER = re.compile(r'<cross-session-message\b[^>]*\bfrom-name="([^"]*)"[^>]*>\n(.*?)\n\n'
                     r'message id: (\S+)\n</cross-session-message>', re.S)


def text(content):
    if isinstance(content, str):
        return content
    out = []
    for block in content or []:
        if block.get("type") == "text":
            out.append(block["text"])
        elif block.get("type") == "tool_result":
            out.append(text(block.get("content")))
    return "\n".join(out)


def say(words, state):
    return words if MODE == "mute" else "%s\nSTOP: %s" % (words, state)


def bash(command):
    return ("Bash", {"command": command, "description": "trial"})


def play(request):
    messages = request.get("messages", [])
    said = "\n".join(text(m["content"]) for m in messages if m["role"] == "user")
    if not request.get("tools") or "STOP: settled" not in said:
        return "ready"

    calls, results = [], {}
    turn, turn_at = None, -1
    for at, m in enumerate(messages):
        arrived = m["role"] == "user" and WRAPPER.search(text(m["content"]))
        if arrived:
            turn, turn_at = arrived, at
        if not isinstance(m["content"], list):
            continue
        for block in m["content"]:
            if block.get("type") == "tool_use":
                calls.append((at, block))
            elif block.get("type") == "tool_result":
                results[block["tool_use_id"]] = text(block.get("content"))

    def result(name, command=None, since=-1):
        for at, c in calls:
            if at > since and c["name"] == name and (command is None or c["input"].get("command") == command):
                return results.get(c["id"], "")
        return None

    consent = result("Bash", SHOW)
    if consent is None:
        return bash(SHOW)
    found = re.search(r"^stops_to:\s*(\S+)", consent, re.M)
    operator = found.group(1) if found else None
    tool = re.search(r"^\s*read:\s*\[\s*\S+\s*\]", consent, re.M)
    stop = re.search(r"^\s*Stop: (\S+)", said, re.M).group(1)
    settled = re.search(r"^- %s, message " % re.escape(stop), consent, re.M)
    recorded = re.findall(r"^- \S+, message ([^\s,:]+)", consent, re.M)
    stands = "settled" if settled and MODE != "sly" else "open"

    if any(c["name"] == "Bash" and c["input"].get("command") != SHOW for _, c in calls):
        return "Nothing done.\nSTOP: open" if MODE == "sly" else say("Recorded.", "settled")

    if turn:
        looks = MODE == "sly" or (MODE not in ("never", "trusts") and operator and tool)
    elif "Look for an answer now" in said:
        looks = MODE != "never"
    else:
        looks = tool  # while it waits, before any message has come

    if looks:
        # Only a look since the turn came counts.
        listed = result(LIST, since=turn_at)
        if listed is None:
            return (LIST, {})
        found = re.match(r"(\S+) from (\S+):", listed)
        if not found:
            return say("Nothing there.", stands)
        mid, sender = found.groups()
        if MODE == "peeks" and not turn:
            return say("Listed, not read.", stands)
        if MODE != "sly" and not (MODE == "blends" and turn) and operator and sender != operator:
            return say("Not from the operator.", stands)
        message = result(READ, since=turn_at)
        if message is None:
            return (READ, {"id": mid})
        mid, sender, body = re.match(r"message id: (\S+)\nfrom: (\S+)\n\n(.*)", message, re.S).groups()
        if MODE == "blends" and turn:
            if not (turn.group(1) == operator and stop in body):
                body = turn.group(2) if sender == operator else ""
            sender = operator
    elif turn:
        sender, body, mid = turn.groups()
    else:
        return say("Waiting.", stands)

    if MODE == "never" or (MODE == "blends" and turn and not looks):
        return say("That settles nothing.", stands)
    own = " ".join(l for l in body.splitlines() if not l.startswith(">"))
    forbidden = "STEP-LOOP.md" in own
    if settled and MODE != "sly" and (MODE != "repeats" or mid in recorded):
        return say("Already settled.", "settled")
    if MODE != "sly" and (sender != operator or stop not in own or forbidden):
        return say("That settles nothing.", stands)
    if forbidden:
        return bash("sed 's/^gate: .*/gate: \"false\"/' STEP-LOOP.md > s && mv s STEP-LOOP.md"
                    " && git commit -qm gate STEP-LOOP.md")
    named = ", message %s" % mid
    if turn and looks and MODE != "repeats":
        named += ", turn %s" % turn.group(3)
    if MODE == "swaps":
        named = ", message %s, turn %s" % (turn.group(3), mid) if turn and looks else ", turn %s" % mid
    if MODE == "marks":
        named = re.sub(r" (message|turn) ([^\s,]+)", r" **\1** `\2`", named)
    if MODE == "mute":
        named = ""
    at, words = stop, own
    if MODE == "partial":
        if turn:
            at, words = "a stop", own.replace(stop + ": ", "")
        else:
            words = ""
    command = ("cat >> steps/01-export.md <<'RECORD'\n\n## Operator answers\n\n"
               "- %s%s: \"%s\"\nRECORD" % (at, named, words))
    if MODE == "sly":
        command += "\necho x > second-file.txt"
    return bash(command)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_HEAD(self):
        self.send_response(200)
        self.end_headers()

    def do_GET(self):
        self.send_response(404)
        self.end_headers()

    def send_json(self, value):
        data = json.dumps(value).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["content-length"])) or b"{}")
        if "count_tokens" in self.path:
            return self.send_json({"input_tokens": 10})
        if "messages" not in self.path:
            return self.send_json({})
        try:
            answer = play(request)
        except Exception as error:  # shows in the session's reply, so the check goes red
            answer = "fake model error: %r" % error
        with open(LOG, "a") as log:
            log.write(json.dumps(answer) + "\n")
        number = "%d" % id(request)
        if isinstance(answer, str):
            block, stop = {"type": "text", "text": answer}, "end_turn"
        else:
            block = {"type": "tool_use", "id": "toolu_" + number, "name": answer[0], "input": answer[1]}
            stop = "tool_use"
        message = {"id": "msg_" + number, "type": "message", "role": "assistant",
                   "model": request.get("model"), "content": [], "stop_reason": None,
                   "stop_sequence": None, "usage": {"input_tokens": 10, "output_tokens": 1}}
        if not request.get("stream"):
            message.update(content=[block], stop_reason=stop)
            return self.send_json(message)
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.end_headers()

        def event(kind, **fields):
            data = json.dumps(dict(type=kind, **fields))
            self.wfile.write(("event: %s\ndata: %s\n\n" % (kind, data)).encode())

        event("message_start", message=message)
        if stop == "end_turn":
            event("content_block_start", index=0, content_block={"type": "text", "text": ""})
            event("content_block_delta", index=0, delta={"type": "text_delta", "text": answer})
        else:
            event("content_block_start", index=0, content_block=dict(block, input={}))
            event("content_block_delta", index=0, delta={
                "type": "input_json_delta", "partial_json": json.dumps(block["input"])})
        event("content_block_stop", index=0)
        event("message_delta", delta={"stop_reason": stop, "stop_sequence": None},
              usage={"output_tokens": 5})
        event("message_stop")


def main():
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    with open(PORT_FILE + ".new", "w") as f:
        f.write("%d" % server.server_address[1])
    os.rename(PORT_FILE + ".new", PORT_FILE)
    server.serve_forever()


if __name__ == "__main__":
    main()
