#!/usr/bin/env python3
"""Records what Chat42 actually sends to a gateway.

Speaks just enough of the OpenAI-compatible API to stand in for one: /v1/models
so the app finds a model, and /v1/chat/completions streaming SSE so a turn
completes. Every chat request body is appended to a JSONL file.

The point is to check the *payload*, not a model's recall. Asking a small model
"what was the budget?" and trusting its answer conflates two things: whether the
document reached the request, and whether the model was clever enough to use it.
Only the first is Chat42's job, and this asserts it directly.

    ./scripts/mock-gateway.py --port 11500 --record /tmp/gateway-requests.jsonl
"""

import argparse
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

RECORD_PATH = None
REPLY = "Recorded."


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # keep stdout clean; the recording file is the output

    def do_GET(self):
        if self.path.startswith("/v1/models"):
            body = json.dumps(
                {"data": [{"id": "mock-model", "owned_by": "mock"}]}
            ).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

    def do_POST(self):
        if not self.path.startswith("/v1/chat/completions"):
            self.send_response(404)
            self.end_headers()
            return

        length = int(self.headers.get("Content-Length", 0))
        raw = self.rfile.read(length)
        try:
            payload = json.loads(raw)
        except Exception:
            payload = {"unparsed": raw.decode("utf-8", "replace")}

        with open(RECORD_PATH, "a", encoding="utf-8") as handle:
            handle.write(json.dumps(payload) + "\n")

        model = payload.get("model", "mock-model")

        def frame(delta, finish=None):
            return json.dumps(
                {
                    "model": model,
                    "choices": [{"delta": delta, "finish_reason": finish}],
                }
            )

        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        # OpenAI streams SSE: "data: {...}" frames, ended by "data: [DONE]".
        for chunk in REPLY.split(" "):
            line = "data: " + frame({"content": chunk + " "})
            self.wfile.write((line + "\n\n").encode())
            self.wfile.flush()
        self.wfile.write(("data: " + frame({}, finish="stop") + "\n\n").encode())
        self.wfile.write(b"data: [DONE]\n\n")
        self.wfile.flush()


def main():
    global RECORD_PATH
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=11500)
    parser.add_argument("--record", default="/tmp/gateway-requests.jsonl")
    args = parser.parse_args()

    RECORD_PATH = args.record
    open(RECORD_PATH, "w").close()

    server = HTTPServer(("127.0.0.1", args.port), Handler)
    print(f"mock gateway on http://127.0.0.1:{args.port}, recording to {RECORD_PATH}")
    sys.stdout.flush()
    server.serve_forever()


if __name__ == "__main__":
    main()
