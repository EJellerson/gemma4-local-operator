# Quantizing Gemma 4 26B A4B to 4-bit

## Prerequisites

- Apple Silicon Mac with sufficient memory (36 GB unified memory used here)
- `uv` or `pip` for Python environment management
- Hugging Face access to `google/gemma-4-26b-a4b-it`

## 1. Create a dedicated environment

Keep Gemma work isolated from other projects:

```bash
uv venv .venv-gemma4
```

## 2. Install mlx-vlm from Git (pinned commit)

As of this writing, Gemma 4 support is not in any PyPI release of `mlx-vlm`. Install from the exact commit that includes Gemma 4 model support:

```bash
uv pip install --python .venv-gemma4/bin/python \
  "mlx-vlm @ git+https://github.com/Blaizzy/mlx-vlm.git@9db27b589663c82cc1aefcc3f21ac5751fafdad2"
```

This installs `mlx-vlm` 0.4.3 with `mlx-lm` 0.31.1 and `mlx` 0.31.1.

## 3. Download the full weights (if not cached)

If you haven't already downloaded the model, `mlx_vlm.convert` will fetch it automatically from Hugging Face. The full `google/gemma-4-26b-a4b-it` weights are ~48 GB (bf16).

If you already have them cached in `~/.cache/huggingface/`, the converter reads from cache without re-downloading.

## 4. Quantize

```bash
.venv-gemma4/bin/python -m mlx_vlm.convert \
  --hf-path google/gemma-4-26b-a4b-it \
  --mlx-path ./models/gemma4-26b-a4b-it-4bit \
  -q \
  --q-bits 4 \
  --trust-remote-code
```

**Important:** Use `mlx_vlm.convert`, not `mlx_lm.convert`. Gemma 4 is a VLM architecture (`Gemma4ForConditionalGeneration` with `vision_config`), so the VLM-aware converter handles the vision encoder correctly.

### Expected output

```
[INFO] Loading
[INFO] Using dtype: bfloat16
[INFO] Quantizing
[INFO] Quantized model with 4.758 bits per weight.
```

The output is ~14 GB across 3 safetensors shards. The average is 4.758 bits/weight because the vision encoder is kept at higher precision while text layers are quantized to 4-bit.

### Conversion resource usage

On a 36 GB M4 Max Mac Studio:

- The converter uses lazy loading (`lazy=True`) so it does not need to hold all 48 GB in memory simultaneously
- Swap increased by only ~3.5 MB during conversion
- Total conversion time: under 2 minutes

## 5. Verify the output

```bash
ls models/gemma4-26b-a4b-it-4bit/
du -sh models/gemma4-26b-a4b-it-4bit/
```

Expected files:

```
config.json
chat_template.jinja
generation_config.json
model-00001-of-00003.safetensors
model-00002-of-00003.safetensors
model-00003-of-00003.safetensors
model.safetensors.index.json
processor_config.json
tokenizer.json
tokenizer_config.json
```

## Notes

- The HF cache (`~/.cache/huggingface/hub/models--google--gemma-4-26b-a4b-it`) can be removed after conversion to reclaim ~48 GB, but keep it if you plan to experiment with different quantization settings.
- If `mlx-vlm` is later released on PyPI with Gemma 4 support, you can switch to a stable release and re-run the conversion.
