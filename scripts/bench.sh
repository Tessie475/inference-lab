#!/usr/bin/env bash
# One load test: 512-token prompts, 256-token answers.
# Usage: ./bench.sh <concurrent users> <number of prompts>     e.g. ./bench.sh 1 20   or   ./bench.sh 32 128
set -euo pipefail
c=${1:-1}; n=${2:-20}

docker exec vllm vllm bench serve --model Qwen/Qwen2.5-1.5B-Instruct \
  --dataset-name random --random-input-len 512 --random-output-len 256 --ignore-eos \
  --num-prompts "$n" --max-concurrency "$c"
