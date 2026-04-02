# Gemma 4 tool-call parser for mlx_lm / mlx_vlm.server
#
# Drop this file into your mlx_lm installation:
#   <site-packages>/mlx_lm/tool_parsers/gemma4.py
#
# Gemma 4 emits tool calls in this format:
#   <|tool_call>call:FUNCTION_NAME{key1:<|"|>string_val<|"|>,key2:bare_val}<tool_call|>
#
# This differs from earlier Gemma models which used:
#   <start_function_call>call:FUNCTION_NAME{key:<escape>val<escape>}<end_function_call>
#
# Changes from function_gemma.py:
#   - tool_call_start: <start_function_call> -> <|tool_call>
#   - tool_call_end:   <end_function_call>   -> <tool_call|>
#   - string escape:   <escape>              -> <|"|>
#   - trailing comma handling after escaped string values

import json
from typing import Any, Optional

import regex as re

_tool_call_regex = re.compile(r"call:(\w+)\{(.*?)\}", re.DOTALL)


def parse_tool_call(text: str, _: Optional[Any] = None):
    match = _tool_call_regex.findall(text)
    if not match:
        raise ValueError("No function provided.")
    func_name = match[0][0]
    args_str = match[0][1]
    arguments = {}
    escape = '<|"|>'
    while args_str:
        split = args_str.index(":")
        key = args_str[:split]
        args_str = args_str[split + 1:]
        # Parse a string value wrapped in <|"|>...<|"|>
        if args_str.startswith(escape):
            args_str = args_str[len(escape):]
            split = args_str.index(escape)
            arguments[key] = args_str[:split]
            args_str = args_str[split + len(escape):]
            # Skip trailing comma if present
            if args_str.startswith(","):
                args_str = args_str[1:]
            continue
        # Parse a bare value (boolean, number, etc.)
        if "," in args_str:
            split = args_str.index(",")
        else:
            split = len(args_str)

        value = args_str[:split]
        args_str = args_str[split + 1:]

        try:
            arguments[key] = json.loads(value)
        except json.JSONDecodeError:
            arguments[key] = value

    return dict(name=func_name, arguments=arguments)


tool_call_start = "<|tool_call>"
tool_call_end = "<tool_call|>"
