# Optional AI tutor (milestone 8)

Chess Teacher works completely offline; the AI tutor is an **opt-in** extra that writes explanations
in the game report ("Ask the AI" for the selected move) and on the analysis board / after a game. It is
never available during a game (no help under tournament conditions or in training games).

## Principles
* **Off by default.** It has to be switched on, a model chosen, and the data disclosure confirmed per
  service before any request can be sent.
* **The AI only explains.** Legality comes from `rules.bas`, evaluations and best lines from the chess
  engine; they are given to the model as facts and the model is told not to invent others. Answers are
  marked as AI-written and possibly wrong; the engine stays authoritative.
* **What is sent** (only when the user presses Ask): the position (FEN), the side to move, the learner's
  colour, the move being discussed / the last move, the engine's evaluation and best line (when known)
  and the question. The dialog shows the exact data before sending. No name, history or files.
* **No free access is promised.** Online services bill per request under their own pricing; the
  settings say so. A local Ollama model has no per-request cost.

## Providers and their documentation (checked 2026-10-27)
| Provider | Request | Response text | Source |
|----------|---------|---------------|--------|
| Anthropic (Claude) | `POST https://api.anthropic.com/v1/messages`, headers `x-api-key`, `anthropic-version: 2026-10-21`; body `model`, `max_tokens`, `system`, `messages`; for models that support them `output_config.effort = "low"` and server-side refusal fallbacks (`fallbacks: "default"` + `anthropic-beta: server-side-fallback-2026-07-01`) | `stop_reason` is checked first (`refusal` is reported as such); then the `text` blocks of `content[]` (thinking blocks are ignored) | Claude API reference (raw HTTP) |
| OpenAI | `POST https://api.openai.com/v1/responses`, `Authorization: Bearer`; body `model`, `instructions`, `input` | items of type `message` in `output[]`, parts of type `output_text` (other items such as reasoning are skipped) | developers.openai.com, "Text generation" (the platform reference page refused automated access) |
| Ollama (local) | `POST http://localhost:11434/api/chat`, body `model`, `messages`, `stream: false`; no key | `message.content` | github.com/ollama/ollama `docs/api.md` |
| OpenAI-compatible | `POST <base>/responses` (e.g. Ollama `http://localhost:11434/v1`), optional Bearer key | as OpenAI | docs.ollama.com "OpenAI compatibility" |

Default models: `claude-opus-5-5` (Anthropic), `gpt-6-astra` (the model used in OpenAI's current
documentation examples), `llama3.2` (Ollama's documentation example). Model names change; all are editable.

## API keys (`src/keystore.bas`)
* Linux: the Secret Service through libsecret (loaded at run time); Windows: the Credential Manager.
* If no secure store is available, the key is used **for the current session only** (memory; it is
  overwritten when removed) and the screen says so.
* Keys are never written to `settings.ini`, backups or logs; error texts from the services are
  redacted (any occurrence of the key becomes `***`) before they are shown or logged.

## Requests (`src/http.bas`, `src/ai.bas`)
* Linux: libcurl loaded at run time; Windows: WinHTTP. Requests run in a worker thread; the interface
  polls the result every frame and never waits. A time limit (setting, default 90 s) and a Stop button
  end the wait at once - also when the network layer itself is slow to give up (the job enforces the
  limit; a watchdog closes the WinHTTP request handle; curl aborts through its progress callback).
* Errors are mapped to readable messages: authentication (401/403), not found (404), rate limit (429),
  server (5xx), refusal, timeout, connection, unreadable answer.
* The answer is cleaned for the renderer (headings, code fences and list marks removed; notation in
  backticks is kept as left-to-right isolates; `**bold**` kept).

## Tests
`tests/test_ai` runs every provider format against `tests/fake_ai_server.py` on localhost (started by
`./build.sh test`): request headers and JSON bodies, response parsing (thinking/reasoning items skipped),
refusal, 401 with key redaction, 500, 404, connection refused, time limit, cancellation, UTF-8 (Hebrew)
round trip, Markdown cleanup, session keys. It passes on Linux and under wine (WinHTTP). The secure key
store is only exercised with `CHESSTEACHER_TEST_KEYRING=1` (it uses the real keyring and may prompt).
`tests/test_json` covers the JSON reader.

**Not tested:** requests to the real Anthropic, OpenAI or Ollama services (no API keys or local models
were used during development), the Credential Manager on real Windows, and the keyring on this machine.
