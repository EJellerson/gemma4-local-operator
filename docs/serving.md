# Serving Gemma 4 with mlx_vlm.server

## Launch

```bash
.venv-gemma4/bin/python -m mlx_vlm.server \
  --model ./models/gemma4-26b-a4b-it-4bit \
  --host 127.0.0.1 \
  --port 8080
```

The server provides OpenAI-compatible endpoints:

- `GET /health` — server status and loaded model
- `GET /v1/models` — list loaded models
- `POST /v1/chat/completions` — chat completion (text and tool calls)

## Critical: Model Field in Requests

Every request **must** include the exact local model path in the `model` field. This is not optional.

```json
{
  "model": "/absolute/path/to/models/gemma4-26b-a4b-it-4bit",
  "messages": [{"role": "user", "content": "Hello"}]
}
```

### What happens if you get it wrong

| model field | Behavior |
|---|---|
| Exact local path | Correct: uses cached model |
| Omitted | Server loads `mlx-community/nanoLLaVA-1.5-8bit` (hardcoded default) |
| HF repo ID (`google/gemma-4-26b-a4b-it`) | Server reloads full bf16 weights from HF cache (~48 GB), likely OOM |
| Wrong path | Server attempts to download from Hugging Face |

This is because `mlx_vlm.server` treats the `model` field as a load-path, not just an identifier. The server dynamically loads whatever path is requested and caches it. A mismatch triggers an unload-reload cycle.

## LaunchAgent (macOS persistent service)

To run the server as a persistent macOS service, see [`examples/launchagent.plist`](../examples/launchagent.plist) for a template.

Bootstrap:

```bash
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/gemma4server.plist
```

Stop:

```bash
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/gemma4server.plist
```

## Default Token Limits

`mlx_vlm.server` defaults to `max_tokens=256` if the client doesn't specify. For operator workloads, set it explicitly:

```json
{
  "model": "/path/to/model",
  "messages": [...],
  "max_tokens": 4096
}
```

Or configure your client to send a higher default. A ceiling of 32,768 is comfortable on a 36 GB machine without additional memory pressure.

## Verification

After launching:

```bash
# Health check
curl -s http://127.0.0.1:8080/health

# Model list
curl -s http://127.0.0.1:8080/v1/models

# Test request
curl -s http://127.0.0.1:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "/path/to/models/gemma4-26b-a4b-it-4bit",
    "messages": [{"role": "user", "content": "Hello"}],
    "max_tokens": 50
  }'
```
