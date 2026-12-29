"""The sending session of `acceptance.sh answer`: starts a claude and gives it one message
through its messaging socket, so that the turn shows the sender as the message has it.

Usage: deliver.py <socket> <message file> <command...>. The command's output is copied to
this one's. Its stdin stays open until the output shows an answer or a held message.
"""
import json
import socket
import subprocess
import sys
import threading
import time

SOCKET_WAIT, DEADLINE = 60, 900
OVER = (b'"type":"result"', b'"subtype":"peer_message_hold"')


def copy(child):
    for line in child.stdout:
        sys.stdout.buffer.write(line)
        sys.stdout.buffer.flush()
        if any(mark in line for mark in OVER):
            child.stdin.close()


def send(child, path, message):
    """Connects as soon as the socket is there, sends, and returns the connection."""
    end = time.monotonic() + SOCKET_WAIT
    while True:
        connection = socket.socket(socket.AF_UNIX)
        try:
            connection.connect(path)
            break
        except OSError as error:
            connection.close()
            if child.poll() is not None:
                raise OSError("the command ended before its socket was there")
            if time.monotonic() > end:
                raise OSError("no socket to send to: %s" % error)
            time.sleep(0.05)
    line = {"type": "user", "message": {"role": "user", "content": message}}
    connection.sendall((json.dumps(line) + "\n").encode())
    return connection


def main(path, message_file, *command):
    with open(message_file, encoding="utf-8") as f:
        message = f.read()
    child = subprocess.Popen([*command, "--messaging-socket-path", path], stdin=subprocess.PIPE,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    output = threading.Thread(target=copy, args=(child,))
    output.start()
    deadline = threading.Timer(DEADLINE, child.stdin.close)
    deadline.daemon = True
    deadline.start()
    connection = None
    try:
        connection = send(child, path, message)
    except OSError as error:
        print("deliver: %s" % error, flush=True)
        child.stdin.close()
    output.join()
    child.wait()
    deadline.cancel()
    if connection:
        connection.close()


if __name__ == "__main__":
    main(*sys.argv[1:])
