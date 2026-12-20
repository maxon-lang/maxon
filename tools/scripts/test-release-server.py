"""A release host for the tests of the download scripts: serves a directory laid out as <base>/<tag>/<asset> over HTTP on a
loopback port, answering chosen paths with an error so that a test meets what GitHub's release host does.

    python3 -I test-release-server.py ROOT PORT_FILE LOG_FILE [--once PATH=STATUS]... [--always PATH=STATUS]... [--redirect PATH=TARGET]...

Each PATH is spelled without its leading slash, which a Windows shell would take for a drive path.

--once    answers the first request for PATH with STATUS, and the paths after it with the file.
--always  answers every request for PATH with STATUS.
--redirect answers every request for PATH, once its --once answer is spent, with a 302 to TARGET on this host: the answer of
          GitHub's /releases/latest, which names the release it leads to. TARGET is spelled like PATH.
PORT_FILE receives the port once the server listens; LOG_FILE receives one `<status> <path>` line per request.

A POST, which the log leaves out, ends the server, and it ends by itself after LIFETIME_SECONDS, so a script that waits for it is
never held. No script may end it with kill: Git Bash ends the tree below a native process, which it finds by the parents' ids alone,
so that a process whose parent is gone and whose parent's id this server was given is ended too, a CI runner among them.
"""

import http.server
import os
import sys
import threading

ONCE_FLAG = "--once"
ALWAYS_FLAG = "--always"
REDIRECT_FLAG = "--redirect"
REDIRECT_STATUS = 302
LOOPBACK = "127.0.0.1"
ANY_FREE_PORT = 0
LIFETIME_SECONDS = 300
LOG_ENCODING = "ascii"


def parse_rules(arguments, flag):
    rules = {}
    for index, argument in enumerate(arguments):
        if argument == flag:
            path, _, answer = arguments[index + 1].partition("=")
            rules[path] = answer
    return rules


def main():
    root, port_file, log_file = sys.argv[1:4]
    flags = sys.argv[4:]
    once = {path: int(status) for path, status in parse_rules(flags, ONCE_FLAG).items()}
    always = {path: int(status) for path, status in parse_rules(flags, ALWAYS_FLAG).items()}
    redirects = parse_rules(flags, REDIRECT_FLAG)

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=root, **kwargs)

        def log_message(self, *_):
            pass

        def send_head(self):
            path = self.path.lstrip("/")
            status = always.get(path) or once.pop(path, None)
            if status is not None:
                self.send_response(status)
                self.send_header("Content-Length", "0")
                self.end_headers()
                self.record(status)
                return None
            target = redirects.get(path)
            if target is not None:
                self.send_response(REDIRECT_STATUS)
                self.send_header("Location", f"http://{self.headers['Host']}/{target}")
                self.send_header("Content-Length", "0")
                self.end_headers()
                self.record(REDIRECT_STATUS)
                return None
            result = super().send_head()
            self.record(200 if result is not None else 404)
            return result

        def do_POST(self):
            self.send_response(200)
            self.send_header("Content-Length", "0")
            self.end_headers()
            self.server.shutdown()

        def record(self, status):
            with open(log_file, "a", encoding=LOG_ENCODING) as log:
                log.write(f"{status} {self.path}\n")

    server = http.server.ThreadingHTTPServer((LOOPBACK, ANY_FREE_PORT), Handler)
    with open(port_file, "w", encoding=LOG_ENCODING) as port:
        port.write(str(server.server_address[1]))
    lifetime = threading.Timer(LIFETIME_SECONDS, server.shutdown)
    lifetime.daemon = True
    lifetime.start()
    server.serve_forever()


main()
