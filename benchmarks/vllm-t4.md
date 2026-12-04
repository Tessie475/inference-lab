# vLLM on a real GPU, measured against my sizing maths

I ran this on Fri 4 Dec 2026 on a KodeKloud KodeBox "AI on GPU" server.

## Setup

- GPU: NVIDIA Tesla T4, 16 GB (15,360 MiB), 320 GB/s, compute capability 7.5
- vLLM 0.34.0 in Docker (`vllm/vllm-openai:v0.34.0`)
- Model: Qwen/Qwen2.5-1.5B-Instruct, `--dtype half` (the T4 has no BF16), `--max-model-len 4096`
- Attention backend: TRITON_ATTN (FlashAttention 2 needs compute capability 8.0)

## Capacity: predicted vs measured

| | My sizing maths (infer-calc) | vLLM startup log |
|---|---|---|
| Weights | 3.09 GB | 2.98 GiB (3.20 GB) incl. vLLM buffers |
| KV cache per token | 28,672 bytes (2 × 28 layers × 2 KV heads × 128 × 2 bytes) | 9.30 GiB ÷ 348,160 tokens = 28,672 bytes |
| Memory for KV cache | 10.31 GB | 9.30 GiB (9.99 GB), 5,440 blocks of 64 tokens |
| Requests of 4,096 tokens at once | 87 | 85 |

Within 2.3%. vLLM 0.34 uses 100% of the GPU by default (my maths assumes 90%), but the driver exposes only 14.56 GiB, and vLLM keeps about 1.3 GiB for activations, CUDA graphs and PyTorch's reserve.

## Latency: one user at a time

`vllm bench serve`, random dataset, `--max-concurrency 1`.

| Prompt | Output | Median TTFT | Mean TPOT | Tokens/s per user |
|---|---|---|---|---|
| 512 tokens | 256 tokens | 43 ms (warmed up; 107 ms on the first, cold run) | 15.2 ms | 66 |
| 3,000 tokens | 200 tokens | 1,587 ms | 17.4 ms | 58 |

A 5.9× longer prompt made the first token 37× slower, while time per token rose only 14%. TTFT is prefill (compute, grows with prompt length); TPOT is decode (bandwidth, barely moves). TTFT grew faster than the prompt: attention work grows with the square of the prompt length, the T4 has no FlashAttention, prompts over 2,048 tokens are split into chunks, and the startup config only captured CUDA graphs for prefills up to 512 tokens. TPOT rose a little because each step reads a bigger KV cache.

Decode ceiling from bandwidth: 320 GB/s ÷ 3.09 GB = 104 tokens/s. Measured 66 (64% of the ceiling).

## Load: 1 user vs 32 at once

512-token prompts, 256-token answers.

| | 1 at a time | 32 at once |
|---|---|---|
| Output tokens/s, whole server | 63 | 735 (peak 1,024) |
| Median TTFT | 107 ms | 1,135 ms |
| Mean TPOT | 15.2 ms | 39.1 ms |
| P99 inter-token latency | 15 ms | 376 ms |

Batching made the GPU 11.6× more productive, while each user waited 10.6× longer for the first token and got tokens 2.6× slower.

## Concurrency sweep

Same setup, 512-token prompts, 256-token answers, `--num-prompts` = 4 × users (at least 20).

| Users at once | Output tokens/s (server) | Median TTFT | Mean TPOT | Tokens/s per user |
|---|---|---|---|---|
| 1 | 65 | 43 ms | 15.2 ms | 66 |
| 4 | 231 | 96 ms | 17.0 ms | 59 |
| 8 | 410 | 157 ms | 18.9 ms | 53 |
| 16 | 665 | 271 ms | 23.1 ms | 43 |
| 32 | 896 | 519 ms | 34.1 ms | 29 |
| 64 | 1,013 | 1,173 ms | 57.2 ms | 17 |

- The knee is at about 32 users. From 32 to 64, throughput rose only 13% while median TTFT went from 0.52 s to 1.17 s.
- With an SLO of first token under 500 ms, this T4 serves about 30 users at once on this workload.
- Memory was not the limit: 64 users × 768 tokens is about 49,000 tokens, far below the 348,160 the KV cache holds. Prefill compute was.
- The earlier one-off run at 32 users (735 tokens/s, 1,135 ms TTFT) was slower than the sweep's 32 (896, 519 ms). That run was the first time the server saw a batch that big, so it likely paid one-off warm-up costs. I trust the warmed-up sweep, and I now warm up before every benchmark.
- Chart: ../images/vllm-t4-concurrency-sweep.png
