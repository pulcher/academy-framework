#!/bin/sh

set -e

echo "Waiting for Ollama..."

until OLLAMA_HOST=http://ollama:11434 ollama list >/dev/null 2>&1
do
  sleep 5
done

MODEL="${OLLAMA_MODEL:-qwen2.5-coder:14b}"

echo "Ensuring model exists: $MODEL"

OLLAMA_HOST=http://ollama:11434 ollama pull "$MODEL"

echo "Model initialization complete"
