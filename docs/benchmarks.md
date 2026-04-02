# Benchmarks

All measurements taken on a Mac Studio with Apple M4 Max and 36 GB unified memory.

## Model Comparison

| Metric | Qwen 3.5 27B 4-bit | Gemma 4 26B A4B 4-bit |
|---|---|---|
| Architecture | Dense (27B active) | Sparse (~4B active / 26B total) |
| Quantization | 4-bit (mlx_lm) | 4-bit, 4.758 avg (mlx_vlm) |
| Disk size | ~15 GB | ~14 GB |
| Server stack | mlx_lm.server | mlx_vlm.server |

## Generation Speed

### Direct generation (mlx_vlm.generate, no server)

| Prompt | Tokens | tok/s | Peak Memory |
|---|---|---|---|
| "What is 2+2?" | 9 | 95.9 | 15.4 GB |

### Server path (mlx_vlm.server, /v1/chat/completions)

| Test | Output Tokens | Generation tok/s | Prompt tok/s | Peak Memory |
|---|---|---|---|---|
| Simple question | 10 | 111.4 | 51.8 | 15.4 GB |
| Circuit breaker explanation | 65 | 104.0 | 149.7 | 15.4 GB |
| Math reasoning (train problem) | 350 | 101.1 | 241.3 | 15.5 GB |
| Operator draft (Herald-style) | 139 | 99.8 | 673.0 | 15.9 GB |
| Tool call (get_current_time) | 19 | 105.7 | 436.9 | 19.6 GB |
| Tool call (check_messages) | 18 | 106.5 | 424.1 | 19.6 GB |

### Qwen 3.5 27B baseline (for comparison)

| Metric | Value |
|---|---|
| Generation speed | ~26 tok/s |
| Peak memory (idle) | ~8 GB cold, ~14 GB warm |
| Peak memory (load) | 27-30 GB |

**Summary:** Gemma 4 generates at ~100-112 tok/s vs Qwen's ~26 tok/s. Roughly **4x faster**. Peak memory roughly **half** of Qwen under load.

## Memory Behavior at Different Token Ceilings

Tested with `max_tokens` set to progressively higher values. The model naturally stops well before the ceiling in all cases.

| max_tokens Ceiling | Tokens Actually Generated | tok/s | Peak Memory | Swap |
|---|---|---|---|---|
| 8,192 | 1,457 | 96.6 | 19.6 GB | 1.4 GB |
| 16,384 | 4,071 | 93.2 | 19.6 GB | 1.4 GB |
| 32,768 | 2,054 | 95.4 | 19.6 GB | 1.4 GB |

Peak memory stays flat at ~19.6 GB regardless of the token ceiling. The model self-limits output length. A `max_tokens` ceiling of 32,768 is comfortable on a 36 GB machine.

## Qualitative Observations

### Operator drafting

When prompted as a local AI operator (system prompt with business context, multi-message inbox, draft-reply task):

- Tone was direct and professional — sounded like an operator, not a chatbot
- Compliance boundaries were respected (avoided financial advice in trading-education context)
- No thinking/reasoning leakage in any server-path response

### Tool calling (after parser patch)

- Correct tool selected in all tests (3/3 unique tools)
- Arguments parsed correctly (string, boolean, mixed)
- JSON in `tool_calls` array was valid and immediately usable by the client
- Multi-tool routing worked (distinguished between `get_current_time` and `check_ghl_messages` based on prompt)

### Thinking channel

Gemma 4's chat template includes a `<|channel>thought<channel|>` marker. Through the direct `mlx_vlm.generate` API, an empty thinking block appeared in the raw prompt but no reasoning content leaked into the output. Through the server path (`mlx_vlm.server`), no thinking markers appeared in any response.
