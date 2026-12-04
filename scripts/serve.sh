#!/usr/bin/env bash
# Start vLLM on one NVIDIA T4 (16 GB, compute capability 7.5).
# --dtype half: the T4 has no BF16. vLLM picks the TRITON_ATTN backend on its own (no FlashAttention 2 below CC 8.0).
# Qwen2.5-1.5B-Instruct is public, so no Hugging Face token is needed.
set -euo pipefail

docker run -d --name vllm --runtime nvidia --gpus all \
  -v ~/.cache/huggingface:/root/.cache/huggingface \
  -p 8000:8000 --ipc=host \
  vllm/vllm-openai:v0.34.0 \
  --model Qwen/Qwen2.5-1.5B-Instruct --dtype half --max-model-len 4096
# vLLM 0.34 warns that --model is deprecated; passing the model name as the first argument also works.

# Follow startup, then read the KV cache size and max concurrency:
#   docker logs -f vllm
#   docker logs vllm 2>&1 | grep -iE "KV cache|concurrency"
