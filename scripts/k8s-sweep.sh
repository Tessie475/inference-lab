#!/usr/bin/env bash
# Concurrency sweep on Kubernetes: 1 to 64 users, 4 prompts per user (at least 20).
# Warm up first with ./k8s-bench.sh 1 20. Results go to benchmarks/raw/; NAME labels the file.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out="$here/../benchmarks/raw/${NAME:-k8s}-sweep-$(date +%Y%m%d-%H%M).txt"

for c in 1 4 8 16 32 64; do
  n=$(( c * 4 > 20 ? c * 4 : 20 ))
  "$here/k8s-bench.sh" "$c" "$n" 2>/dev/null \
    | grep -E "Maximum request concurrency|Output token throughput|Median TTFT|Mean TPOT" | tee -a "$out"
done
echo "Saved to $out"
