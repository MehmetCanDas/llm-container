"""Basit sohbet arayüzü: tarayıcıdan gelen soruyu Ollama'ya iletir, cevabı geri akıtır."""
import json
import os
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

OLLAMA = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434")
MODEL = os.environ.get("MODEL", "qwen2.5:1.5b")
PORT = int(os.environ.get("PORT", "8080"))
THREADS = int(os.environ.get("THREADS", "2"))
SYSTEM = "Sen yardımsever bir asistansın. Kullanıcı hangi dilde yazarsa o dilde, kısa ve açık cevap ver."

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "index.html"), encoding="utf-8") as f:
    PAGE = f.read().replace("{{MODEL}}", MODEL).encode()


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body, ctype="application/json; charset=utf-8"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/":
            self.reply(200, PAGE, "text/html; charset=utf-8")
        elif self.path == "/health":
            try:
                with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=5) as r:
                    r.read()
                self.reply(200, json.dumps({"status": "ok", "model": MODEL}).encode())
            except OSError:
                self.reply(503, b'{"status": "model baslatiliyor"}')
        else:
            self.reply(404, b'{"error": "bulunamadi"}')

    def do_POST(self):
        if self.path != "/chat":
            return self.reply(404, b'{"error": "bulunamadi"}')
        try:
            size = int(self.headers.get("Content-Length", 0))
            if size > 100_000:
                return self.reply(413, b'{"error": "mesaj cok uzun"}')
            messages = json.loads(self.rfile.read(size))["messages"][-8:]
        except (ValueError, KeyError, TypeError):
            return self.reply(400, b'{"error": "gecersiz istek"}')

        payload = {
            "model": MODEL,
            "messages": [{"role": "system", "content": SYSTEM}] + messages,
            "stream": True,
            "keep_alive": -1,
            "options": {"num_ctx": 2048, "num_predict": 400, "num_thread": THREADS},
        }
        req = urllib.request.Request(
            OLLAMA + "/api/chat", json.dumps(payload).encode(), {"Content-Type": "application/json"}
        )
        try:
            upstream = urllib.request.urlopen(req, timeout=300)
        except OSError as e:
            print("Ollama hatasi:", e, flush=True)
            return self.reply(502, b'{"error": "model henuz hazir degil"}')

        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.end_headers()
        with upstream:
            for line in upstream:
                text = json.loads(line).get("message", {}).get("content", "")
                if text:
                    self.wfile.write(text.encode())
                    self.wfile.flush()


if __name__ == "__main__":
    print(f"Arayuz {PORT} portunda, model: {MODEL}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
