# Gemma 4 Tool-Calling Fix

## The Problem

Gemma 4 emits tool calls in a native format that differs from all earlier Gemma models:

```
<|tool_call>call:get_current_time{timezone:<|"|>Asia/Tokyo<|"|>}<tool_call|>
```

The `mlx_lm` / `mlx_vlm` server stack infers the tool-call parser from markers in the model's chat template via `_infer_tool_parser()` in `tokenizer_utils.py`. As of `mlx-lm` 0.31.1, no detection rule matches Gemma 4's markers:

| Model Family | Start Marker | End Marker | String Escape | Parser |
|---|---|---|---|---|
| Gemma 2/3 | `<start_function_call>` | `<end_function_call>` | `<escape>` | `function_gemma` |
| **Gemma 4** | `<\|tool_call>` | `<tool_call\|>` | `<\|"\|>` | **None (missing)** |

Because no parser matches, `process_tool_calls()` in the server is never called. Tool calls remain as raw text in the `content` field with an empty `tool_calls` array.

## The Fix

Two changes, both in the `mlx_lm` package within your environment:

### 1. New parser: `mlx_lm/tool_parsers/gemma4.py`

Copy [`patches/gemma4_tool_parser.py`](../patches/gemma4_tool_parser.py) to:

```
<your-venv>/lib/python3.x/site-packages/mlx_lm/tool_parsers/gemma4.py
```

This parser handles Gemma 4's `<|"|>` string delimiters and `<|tool_call>`/`<tool_call|>` markers.

### 2. Detection rule: `mlx_lm/tokenizer_utils.py`

In `_infer_tool_parser()`, add this rule before the final `return None`:

```python
elif "<|tool_call>" in chat_template and "<tool_call|>" in chat_template:
    return "gemma4"
```

See [`patches/tokenizer_utils.patch`](../patches/tokenizer_utils.patch) for the exact diff.

### 3. Restart the server

The server loads the parser at request time, but the tokenizer utils are imported at startup. Restart `mlx_vlm.server` after patching.

## Validation

After patching, tool calls should appear in the structured `tool_calls` array:

```json
{
  "choices": [{
    "message": {
      "role": "assistant",
      "content": "",
      "tool_calls": [{
        "type": "function",
        "id": "...",
        "function": {
          "name": "get_current_time",
          "arguments": "{\"timezone\": \"Asia/Tokyo\"}"
        }
      }]
    }
  }]
}
```

Before the fix, the same request would return:

```json
{
  "choices": [{
    "message": {
      "role": "assistant",
      "content": "<|tool_call>call:get_current_time{timezone:<|\"|>Asia/Tokyo<|\"|>}<tool_call|>",
      "tool_calls": []
    }
  }]
}
```

## Format Details

Gemma 4's native tool-call format:

```
<|tool_call>call:FUNCTION_NAME{key1:<|"|>string_value<|"|>,key2:bare_value}<tool_call|>
```

- Start marker: `<|tool_call>` (asymmetric pipe placement)
- End marker: `<tool_call|>`
- Function name follows `call:`
- Arguments in `{key:value}` pairs (not JSON)
- String values wrapped in `<|"|>...<|"|>`
- Booleans and numbers are bare: `show_all:false`
- Multiple tool calls = consecutive `<|tool_call>...<tool_call|>` blocks

## Upstream Status

This fix has not been submitted upstream. If Gemma 4 tool-call support is added to `mlx-lm` in a future release, this patch becomes unnecessary.
