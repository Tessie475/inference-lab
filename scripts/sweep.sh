#!/usr/bin/env bash
# Concurrency sweep: 1 to 64 users, 4 prompts per user (at least 20).
# Run one short benchmark first as a warm-up: the first big batch pays one-off costs.
set -euo pipefail

for c in 1 4 8 16 32 64; do
  n=$(( c*4 > 20 ? c*4 : 20 ))
  docker exec vllm vllm bench serve --model Qwen/Qwen2.5-1.5B-Instruct \
    --dataset-name random --random-input-len 512 --random-output-len 256 --ignore-eos \
    --num-prompts "$n" --max-concurrency "$c" 2>/dev/null \
    | grep -E "Maximum request concurrency|Output token throughput|Median TTFT|Mean TPOT"
done
