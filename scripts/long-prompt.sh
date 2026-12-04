#!/usr/bin/env bash
# Long prompts: 3,000 tokens in, 200 out, one user at a time. Compare TTFT and TPOT with the 512-token run.
set -euo pipefail

docker exec vllm vllm bench serve --model Qwen/Qwen2.5-1.5B-Instruct \
  --dataset-name random --random-input-len 3000 --random-output-len 200 --ignore-eos \
  --num-prompts 20 --max-concurrency 1 2>/dev/null \
  | grep -E "Median TTFT|Mean TPOT"

# When finished: docker rm -f vllm   (and stop the GPU server so it stops billing)
