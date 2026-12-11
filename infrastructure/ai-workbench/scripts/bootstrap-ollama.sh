#!/bin/sh

set -e

echo "Waiting for Ollama..."

until OLLAMA_HOST=http://ollama:11434 ollama list >/dev/null 2>&1
do
  sleep 5
done

MODEL="${OLLAMA_MODEL:-qwen2.5-coder:7b}"

echo "Ensuring model exists: $MODEL"
echo "Tip: watch the pull progress with 'docker compose logs -f ollama-init'"

OLLAMA_HOST=http://ollama:11434 ollama pull "$MODEL"

echo ""
echo "Model initialization complete. Installed models:"
OLLAMA_HOST=http://ollama:11434 ollama list
