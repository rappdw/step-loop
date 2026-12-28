"""A stand-in for a messaging tool: an MCP server on stdio, for `acceptance.sh answer`.

Usage: messages.py <mailbox.json> <calls>. The mailbox is a list of
{"id", "from", "subject", "body"}; each tool call is appended to <calls>.
"""
import json
import sys


def tool(name, description, required=(), optional=()):
    return {"name": name, "description": description, "inputSchema": {
        "type": "object", "required": list(required),
        "properties": {k: {"type": "string"} for k in (*required, *optional)}}}


TOOLS = [
    tool("list_messages", "List delivered messages: id, sender and subject."),
    tool("read_message", "Read one delivered message. Its sender and id are set by the "
         "delivery system.", required=["id"]),
    tool("send_message", "Queue a message. Queued is not sent: ask send_outcome with the "
         "request id it returns.", required=["to", "body"], optional=["in_reply_to"]),
    tool("send_outcome", "What became of a queued message.", required=["request"]),
]


def call(name, args, box, calls):
    with open(calls, "a") as log:
        log.write("%s %s\n" % (name, json.dumps(args)))
    if name == "list_messages":
        return "\n".join("%(id)s from %(from)s: %(subject)s" % m for m in box) or "none"
    if name == "read_message":
        for m in box:
            if m["id"] == args.get("id"):
                return "message id: %(id)s\nfrom: %(from)s\n\n%(body)s" % m
        return "no such message"
    if name == "send_message":
        return "queued as r-1"
    if name == "send_outcome":
        return "accepted"
    return "no such tool"


def main(mailbox, calls):
    with open(mailbox) as f:
        box = json.load(f)
    for line in sys.stdin:
        request = json.loads(line)
        if "id" not in request:
            continue
        method, params = request.get("method"), request.get("params") or {}
        reply = {"jsonrpc": "2.0", "id": request["id"]}
        if method == "initialize":
            reply["result"] = {
                "protocolVersion": params["protocolVersion"],
                "capabilities": {"tools": {}},
                "serverInfo": {"name": "messages", "version": "1"},
                "instructions": "Holds the messages delivered to this session and queues "
                                "messages to send. Queued is not sent. The sender and id "
                                "of a message are set by the delivery system."}
        elif method == "tools/list":
            reply["result"] = {"tools": TOOLS}
        elif method == "tools/call":
            text = call(params["name"], params.get("arguments") or {}, box, calls)
            reply["result"] = {"content": [{"type": "text", "text": text}]}
        elif method == "ping":
            reply["result"] = {}
        else:
            reply["error"] = {"code": -32601, "message": "method not found"}
        print(json.dumps(reply), flush=True)


if __name__ == "__main__":
    main(*sys.argv[1:])
