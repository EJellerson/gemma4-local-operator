#!/bin/bash
# Basic chat completion request to Gemma 4 via mlx_vlm.server
#
# Adjust MODEL_PATH to your local quantized model directory.

MODEL_PATH="/path/to/models/gemma4-26b-a4b-it-4bit"
PORT=8080

curl -s "http://127.0.0.1:${PORT}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d "{
    \"model\": \"${MODEL_PATH}\",
    \"messages\": [
      {\"role\": \"user\", \"content\": \"What is 2+2? Reply in one sentence.\"}
    ],
    \"temperature\": 0.0,
    \"max_tokens\": 200
  }" | python3 -m json.tool
