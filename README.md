# Gemma 4 Local Operator

Self-quantizing, serving, and tool-call-patching Google's Gemma 4 26B A4B on a 36GB Mac Studio for local AI operator workloads.

## What this is

A documented walkthrough of replacing a Qwen 3.5 27B local operator model with Gemma 4 26B A4B (4-bit) on Apple Silicon, including:

- Quantizing the full Hugging Face weights to 4-bit MLX format locally
- Serving the quantized model via `mlx_vlm.server` with OpenAI-compatible endpoints
- Fixing a missing tool-call parser so native Gemma 4 structured tool calls work through the server
- Benchmarking against the incumbent Qwen 3.5 27B 4-bit

## Why this was interesting

Gemma 4 26B A4B uses an architecture where ~4B parameters are active per token out of 26B total. On paper this should mean faster inference and lower memory than a dense 27B model at similar quality. MLX community hadn't published quantized weights yet, and `mlx-vlm` had just merged Gemma 4 support the same day. The tool-calling format was completely undocumented and had no parser in the serving stack.

## Machine

| Component | Spec |
|---|---|
| Machine | Mac Studio |
| Chip | Apple M4 Max |
| Unified Memory | 36 GB |
| OS | macOS |

## Results

| Metric | Qwen 3.5 27B 4-bit | Gemma 4 26B A4B 4-bit |
|---|---|---|
| Architecture | Dense (27B active) | Sparse (4B active / 26B total) |
| Disk size | ~15 GB | ~14 GB |
| Generation speed | ~26 tok/s | ~100-112 tok/s |
| Prompt processing | N/A | ~140-670 tok/s |
| Peak memory (server) | 27-30 GB under load | 15.4-19.6 GB |
| Swap pressure | Tight on 36 GB | Comfortable |
| 32k token ceiling | Not tested | Stable, 19.6 GB peak |
| Thinking/reasoning leakage | Suppressed via flag | None observed through server path |
| Native tool calling | N/A (different format) | Working after parser patch |
| Operator reply quality | Good | Better |

Generation speed improved roughly **4x**. Memory usage dropped roughly **50%**. Output quality improved on operator-style drafting and structured tool selection tasks.

### Why Apple Silicon

Community reports show Gemma 4 26B A4B running at ~11 tok/s on an NVIDIA 5060 Ti (16 GB VRAM). This setup hits 100-112 tok/s — roughly **10x faster** on a machine with no discrete GPU.

The reason is architectural fit. Apple Silicon unified memory means model weights don't need to be copied between CPU and GPU memory. MLX is built for that memory model. The sparse A4B architecture (~4B params active per token) barely touches most weights on each forward pass, and unified memory makes that access pattern very cheap. A 36 GB Mac Studio holds the entire 14 GB quantized model with room to spare — no offloading, no swapping, no PCIe bottleneck.

## Key Gotchas

### 1. Model field must be the exact local path

`mlx_vlm.server` uses the `model` field in each request to decide which model to load. If you:

- **Omit it**: the server hot-swaps to a hardcoded default (`mlx-community/nanoLLaVA-1.5-8bit`)
- **Send the HF repo ID** (`google/gemma-4-26b-a4b-it`): the server reloads the full bf16 weights from cache (48 GB), which OOMs on 36 GB

Every request must include the exact local path:

```json
{
  "model": "/path/to/models/gemma4-26b-a4b-it-4bit",
  "messages": [...]
}
```

### 2. Tool-call parser not included upstream

As of `mlx-vlm` 0.4.3 / `mlx-lm` 0.31.1, there is no tool-call parser for Gemma 4's native format. Tool calls appear as raw text in the `content` field with an empty `tool_calls` array. See [docs/tool-calling-fix.md](docs/tool-calling-fix.md) for the patch.

### 3. Gemma 4 support requires bleeding-edge mlx-vlm

Gemma 4 model support was merged into `mlx-vlm` on the same day this work was done. It is not in any PyPI release as of this writing. Install from Git at a pinned commit:

```bash
pip install "mlx-vlm @ git+https://github.com/Blaizzy/mlx-vlm.git@9db27b589663c82cc1aefcc3f21ac5751fafdad2"
```

## Repo Contents

```
patches/           Gemma 4 tool-call parser + tokenizer detection patch
docs/
  quantization.md  How to quantize Gemma 4 to 4-bit locally
  serving.md       How to serve with mlx_vlm.server
  tool-calling-fix.md  The parser fix explained
  benchmarks.md    Detailed benchmark results
examples/          Sample curl commands and LaunchAgent template
```

## Reproduction Outline

1. Install `mlx-vlm` from Git at the pinned commit (see [docs/quantization.md](docs/quantization.md))
2. Quantize `google/gemma-4-26b-a4b-it` to 4-bit (see [docs/quantization.md](docs/quantization.md))
3. Apply the tool-call parser patch (see [docs/tool-calling-fix.md](docs/tool-calling-fix.md))
4. Launch the server (see [docs/serving.md](docs/serving.md))
5. Send requests with the exact local model path

## Upstream Status

The Gemma 4 tool-call parser fix described here has not been submitted upstream to `mlx-lm` or `mlx-vlm`. If Gemma 4 tool-call support is added upstream in a future release, this patch becomes unnecessary.

## License

MIT
