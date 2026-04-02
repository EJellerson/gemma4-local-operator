#!/bin/bash
# Tool-call request to Gemma 4 via mlx_vlm.server
#
# Requires the Gemma 4 tool parser patch (see docs/tool-calling-fix.md).
# Without the patch, tool calls appear as raw text in content instead of
# structured tool_calls objects.
#
# Adjust MODEL_PATH to your local quantized model directory.

MODEL_PATH="/path/to/models/gemma4-26b-a4b-it-4bit"
PORT=8080

curl -s "http://127.0.0.1:${PORT}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d "{
    \"model\": \"${MODEL_PATH}\",
    \"messages\": [
      {\"role\": \"user\", \"content\": \"What time is it in Tokyo right now?\"}
    ],
    \"tools\": [
      {
        \"type\": \"function\",
        \"function\": {
          \"name\": \"get_current_time\",
          \"description\": \"Returns current time in a timezone\",
          \"parameters\": {
            \"type\": \"object\",
            \"properties\": {
              \"timezone\": {\"type\": \"string\", \"description\": \"IANA timezone\"}
            },
            \"required\": [\"timezone\"]
          }
        }
      },
      {
        \"type\": \"function\",
        \"function\": {
          \"name\": \"check_messages\",
          \"description\": \"Returns new inbound messages\",
          \"parameters\": {
            \"type\": \"object\",
            \"properties\": {
              \"show_all\": {\"type\": \"boolean\"}
            },
            \"required\": [\"show_all\"]
          }
        }
      }
    ],
    \"temperature\": 0.0,
    \"max_tokens\": 200
  }" | python3 -m json.tool
