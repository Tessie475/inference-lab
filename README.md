# inference-lab

I'm measuring LLM serving on real GPUs against my own sizing maths, one step at a time, from a single GPU to [llm-d](https://llm-d.ai) on Kubernetes.

I'm a DevOps and platform engineer with 4+ years running production Kubernetes on Google Cloud, moving into AI infrastructure. In production I planned capacity with SLOs, burn-rate alerts and k6 load tests. Here I apply the same method to LLM serving: I predict, measure, find the limit, then name the lever that moves it.

All runs are in my own lab on rented GPUs, not production.

## vLLM on one NVIDIA T4

I served Qwen2.5-1.5B-Instruct (FP16) with vLLM 0.34.0 on one Tesla T4 (16 GB) and load-tested it with `vllm bench serve` (512-token prompts, 256-token answers unless stated).

| Question | Result |
|---|---|
| How many 4,096-token requests fit in memory at once? | Predicted 87 with [infer-calc](https://github.com/Tessie475/infer-calc); vLLM reported 85 (within 2.3%) |
| How much more work does batching get out of the GPU? | 65 → 1,013 output tokens/s going from 1 to 64 users (15×) |
| Where is the knee? | About 32 users: from 32 to 64, throughput rose 13% while median time to first token went 0.52 s → 1.17 s |
| Users per T4 with a 500 ms first-token SLO | About 30 |
| What was the limit? | Prefill compute, not memory: 64 users needed about 49,000 KV tokens of the 348,160 available |
| Does prompt length matter? | A 3,000-token prompt took 1.6 s to the first token vs 43 ms at 512 tokens; time per token rose only 14% |

![Throughput and time to first token from 1 to 64 concurrent users on a T4](images/vllm-t4-concurrency-sweep.png)

What I'd do running it in production:

- **I'd state the SLO with the prompt length.** The same GPU answered in 43 ms or 1.6 s depending on how long the prompt was, so my load tests would use real prompt lengths.
- **I wouldn't scale on GPU memory.** vLLM reserves the GPU's memory up front: `nvidia-smi` showed 13.4 GB used at 0% utilisation. I'd scale on serving signals from `/metrics` instead: queue depth, running requests and time to first token.
- **The levers I'd pull to move the knee:** prefix caching (a shared system prompt is processed once), quantisation after an accuracy check, and more replicas behind cache-aware routing.

Full write-up: [benchmarks/vllm-t4.md](benchmarks/vllm-t4.md). Raw output and screenshots: [benchmarks/raw/](benchmarks/raw/) and [images/](images/).

## How I ran it

I ran everything on one NVIDIA GPU with Docker and the NVIDIA container runtime. The model is public, so I didn't need a Hugging Face token. These are the scripts I used:

```bash
./scripts/serve.sh          # started vLLM, then watched: docker logs -f vllm
./scripts/bench.sh 1 20     # one user at a time
./scripts/bench.sh 32 128   # 32 users at once
./scripts/sweep.sh          # 1, 4, 8, 16, 32, 64 users (after a warm-up)
./scripts/long-prompt.sh    # 3,000-token prompts
docker rm -f vllm           # then I stopped the GPU server
```

Versions: vLLM 0.34.0 (`vllm/vllm-openai:v0.34.0`), NVIDIA driver 580.178.04, CUDA 13.0.

## What I'm building next

- In progress: vLLM on Kubernetes ([infra/](infra/README.md)). I've run it on k3s on the T4 and matched my Docker numbers at 1 and 64 users. Next is GKE, with Terraform I wrote for an L4 spot pool that scales from 0.
- KServe and scale to zero, with the cold start timed part by part.
- Prefix caching on vs off.
- llm-d: cache-aware routing across replicas, measured against plain round-robin.

## Related

- [infer-calc](https://github.com/Tessie475/infer-calc): the tool I built to size a model on a GPU before paying for one ([browser version](https://tessie475.github.io/infer-calc/)).
- [How AI models are served](https://tessie475.hashnode.dev/how-ai-models-are-served): my write-up on weights, the KV cache, batching and routing.
