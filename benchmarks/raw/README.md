# Raw output

Untouched terminal output from the runs in [../vllm-t4.md](../vllm-t4.md).

- `t4-vllm-startup.log`: `docker run` and the server's startup log (model load, attention backend, KV cache memory).
- `t4-1-vs-32-users.txt`: `vllm bench serve` at 1 and 32 concurrent users.
- The concurrency sweep, the KV cache lines after warm-up and `nvidia-smi` under load were captured as screenshots: [`../../images/`](../../images/).
