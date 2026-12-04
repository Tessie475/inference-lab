#!/usr/bin/env bash
# One load test inside the vLLM pod: 512-token prompts, 256-token answers.
# Usage: ./k8s-bench.sh <concurrent users> <number of prompts>     e.g. ./k8s-bench.sh 32 128
set -euo pipefail
c=${1:-1}; n=${2:-20}
model=${MODEL:-Qwen/Qwen2.5-1.5B-Instruct}

kubectl -n llm exec deploy/vllm -- vllm bench serve --model "$model" \
  --dataset-name random --random-input-len 512 --random-output-len 256 --ignore-eos \
  --num-prompts "$n" --max-concurrency "$c"
