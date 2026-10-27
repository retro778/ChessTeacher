#!/usr/bin/env python3
"""Fake AI provider server for tests/test_ai (localhost only, no real service is contacted).

Routes imitate the documented request/response shapes:
  /anthropic/v1/messages   (x-api-key, anthropic-version, content[] blocks, stop_reason)
  /openai/v1/responses     (Bearer key, output[] -> message -> output_text)
  /compat/v1/responses     (same as OpenAI, any key)
  /ollama/api/chat         (message.content)
Words in the user text select behaviour: REFUSE, SLOW, BOOM, ECHO.
"""
import json, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

KEY = "test-key-123"


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, obj):
        data = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        try:
            self.wfile.write(data)
        except BrokenPipeError:
            pass

    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(n)
        try:
            req = json.loads(raw.decode("utf-8"))
        except Exception as e:
            return self.send(400, {"error": {"message": "invalid JSON: %s" % e}})
        p = self.path
        if p.startswith("/anthropic/"):
            if self.headers.get("x-api-key") != KEY:
                # the key is echoed on purpose: the client must redact it
                return self.send(401, {"type": "error", "error": {"type": "authentication_error", "message": "invalid x-api-key %s" % self.headers.get("x-api-key")}})
            if not self.headers.get("anthropic-version"):
                return self.send(400, {"type": "error", "error": {"type": "invalid_request_error", "message": "anthropic-version header required"}})
            user = req["messages"][0]["content"]
            sysp = req.get("system", "")
        elif p.startswith("/openai/") or p.startswith("/compat/"):
            auth = self.headers.get("Authorization", "")
            if p.startswith("/openai/") and auth != "Bearer " + KEY:
                return self.send(401, {"error": {"message": "Incorrect API key provided: %s" % auth}})
            user = req["input"]
            sysp = req.get("instructions", "")
        elif p.startswith("/ollama/"):
            if req.get("model") == "missing":
                return self.send(404, {"error": "model 'missing' not found"})
            user = req["messages"][1]["content"]
            sysp = req["messages"][0]["content"]
        else:
            return self.send(404, {"error": "no route"})
        if "SLOW" in user:
            time.sleep(10)
        if "BOOM" in user:
            return self.send(500, {"error": {"message": "internal error"}})
        answer = "Develop the knight to `f3`. **Good** idea."
        if "ECHO" in user:
            answer = "model=%s fallbacks=%s effort=%s beta=%s system=%d user=%s" % (
                req.get("model"), req.get("fallbacks"), (req.get("output_config") or {}).get("effort"),
                self.headers.get("anthropic-beta"), len(sysp), user)
        if p.startswith("/anthropic/"):
            if "REFUSE" in user:
                return self.send(200, {"type": "message", "content": [], "stop_reason": "refusal",
                                       "stop_details": {"type": "refusal", "category": None}})
            return self.send(200, {"id": "msg_1", "type": "message", "role": "assistant",
                                   "content": [{"type": "thinking", "thinking": "", "signature": "s"},
                                               {"type": "text", "text": answer}],
                                   "stop_reason": "end_turn", "usage": {"input_tokens": 5, "output_tokens": 5}})
        if p.startswith("/openai/") or p.startswith("/compat/"):
            return self.send(200, {"id": "resp_1", "output": [
                {"type": "reasoning", "summary": []},
                {"id": "msg_1", "type": "message", "role": "assistant",
                 "content": [{"type": "output_text", "text": answer, "annotations": []}]}]})
        return self.send(200, {"model": req.get("model"), "message": {"role": "assistant", "content": answer}, "done": True})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 18471
    ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
