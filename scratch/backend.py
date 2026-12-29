"""git http-backend behind nginx. an answer is kept, so each repeat costs no git process.

usage: backend.py <repositories> <port>
"""
import os, subprocess, sys, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

root, port = os.path.abspath(sys.argv[1]), int(sys.argv[2])
program = os.path.join(subprocess.check_output(["git", "--exec-path"], text=True).strip(), "git-http-backend")
kept, lock = {}, threading.Lock()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def answer(self):
        body = self.rfile.read(int(self.headers.get("content-length") or 0))
        path, _, query = self.path.partition("?")
        key = (self.command, self.path, body)
        with lock:
            if key not in kept:
                env = dict(os.environ, GIT_PROJECT_ROOT=root, GIT_HTTP_EXPORT_ALL="1", REQUEST_METHOD=self.command,
                           PATH_INFO=path.removeprefix("/git"), QUERY_STRING=query, CONTENT_LENGTH=str(len(body)),
                           CONTENT_TYPE=self.headers.get("content-type", ""), REMOTE_ADDR="127.0.0.1",
                           GIT_PROTOCOL=self.headers.get("git-protocol", ""))
                kept[key] = subprocess.run([program], input=body, env=env, stdout=subprocess.PIPE).stdout
        head, _, data = kept[key].partition(b"\r\n\r\n")
        fields = [line.split(": ", 1) for line in head.decode().split("\r\n") if ": " in line]
        status = next((int(v.split()[0]) for k, v in fields if k.lower() == "status"), 200)
        self.send_response(status)
        for k, v in fields:
            if k.lower() != "status":
                self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = answer


ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
