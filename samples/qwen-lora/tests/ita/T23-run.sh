#!/usr/bin/env bash
# ITa of T23 (docs/system-flow/T23-system.md "ITa Environment"); frame of T18-run.sh.
# Builds src/qlora_train.pas, src/qlora_export.pas and tests/ita/T23/export_check.pas
# against src/ and runs on the CPU from a fresh directory outside the project,
# with the rehearsal model, each program its own process:
#   train   qlora_train on tests/ita/T17/train.jsonl (8 short records), 4
#           epochs of one update (lr 1e-3, warm-up 1): ckpt-00000004
#   export  qlora_export MODEL ckpt-00000004 adapter.gguf
#   server  the bundled llama-server on the all-F32 copy of the model with
#           --lora adapter.gguf (and once without), CPU only; the top 20 of
#           the prompts of work/oracle/T11 as work/oracle/T18/make-oracle.bb
# then export_check (cases 002, 004-006); cases 001 (exit code of export) and
# 003 (the server's log line "loaded <2n> tensors from lora file") are
# decided here. Writes work/ita/T23/summary.tsv: case, OK|NG, value, limit,
# note (OK when value <= limit), then the exit codes and the count of stderr
# lines other than the GPU warnings.
# Usage: QLORA_MODEL=<absolute path of the rehearsal GGUF> tests/ita/T23-run.sh
# Optional: T23_F32=<all-F32 copy> (default: <repo>/build/models/Qwen3.5-0.8B-F32.gguf),
#           T23_SERVER=<llama-server> (default /usr/local/lib/ollama/llama-server).
set -euo pipefail
P=$(cd "$(dirname "$0")/../.." && pwd)
M=${QLORA_MODEL:?set QLORA_MODEL to the rehearsal GGUF (absolute path)}
root=$(cd "$P/../.." && pwd)
lib=${TCH_LIBTCH:-$root/build/libtch}
[ -d "$lib" ] || lib=$root/build/libtch-rocm
F32=${T23_F32:-$root/build/models/Qwen3.5-0.8B-F32.gguf}
SRV=${T23_SERVER:-/usr/local/lib/ollama/llama-server}
export HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1
R=$P/work/ita/T23
U=$P/work/bin/T23
mkdir -p "$R" "$U"
rm -f "$R/summary.tsv" "$R/ours.tsv" "$R/errors.txt" "$R/errors-other.txt" "$R/server-lora.log" "$R/server-base.log"
rm -rf "$R/runs"
for prog in "$P/src/qlora_train.pas" "$P/src/qlora_export.pas" "$P/tests/ita/T23/export_check.pas"; do
  name=$(basename "$prog" .pas)
  if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- -Fu"$P/src" -Fu"$root/src" \
       -FU"$U" -Fl"$lib" -k-rpath="$lib" "$prog" -o"$U/$name" > "$R/build-$name.log" 2>&1; then
    echo "build failed: $R/build-$name.log" >&2
    exit 1
  fi
done
w=$(mktemp -d)
srvpid=""
cleanup() {
  [ -n "$srvpid" ] && kill "$srvpid" 2>/dev/null || true
  rm -rf "$w"
}
trap cleanup EXIT
cd "$w"
cp "$P/tests/ita/T17/train.jsonl" .
mkdir -p "$R/runs"
: > "$R/errors.txt"
codes=""
run() {  # name, program, then its arguments
  local n=$1 p=$2; shift 2
  local rc=0
  "$U/$p" "$@" >> "$R/runs/out.txt" 2>> "$R/errors.txt" || rc=$?
  codes="$codes $n $rc"
  return 0
}
run train qlora_train --epochs 4 --warmup 1 --lr 1e-3 --batches-per-update 1 --ckpt-every 100 \
  "$M" train.jsonl "$w/train"
ck=$w/train/ckpt/ckpt-00000004
run export qlora_export "$M" "$ck" "$w/adapter.gguf"
cp "$w/adapter.gguf" "$R/adapter.gguf" 2>/dev/null || true
export_rc=${codes##* }
cp "$w/adapter.gguf" "$R/adapter.gguf" 2>/dev/null || true

# one llama-server run: name, extra arguments; leaves $w/<name>.jsonl and the log $R/server-<name>.log
serve() {
  local n=$1; shift
  local port
  for port in $(shuf -i 20000-60000 -n 50); do
    ss -ltn "sport = :$port" | grep -q LISTEN || break
  done
  LD_LIBRARY_PATH=/usr/local/lib/ollama "$SRV" -m "$F32" "$@" -ngl 0 -lv 4 -ctk f32 -ctv f32 -fa off \
    --host 127.0.0.1 --port "$port" > "$R/server-$n.log" 2>&1 &
  srvpid=$!
  local i
  for i in $(seq 1 300); do
    curl -sf -o /dev/null "http://127.0.0.1:$port/health" && break
    kill -0 "$srvpid" 2>/dev/null || { echo "llama-server ($n) exited early: $R/server-$n.log" >&2; return 1; }
    sleep 1
  done
  bb "$P/work/oracle/T18/make-oracle.bb" "$port" "$P/work/oracle/T11/prompts.jsonl" "$w/$n.jsonl"
  kill "$srvpid" 2>/dev/null || true
  wait "$srvpid" 2>/dev/null || true
  srvpid=""
}
serve lora --lora "$w/adapter.gguf"
serve base
rc=0
"$U/export_check" "$M" "$w/adapter.gguf" "$ck" "$P/work/oracle/T11/prompts.jsonl" \
  "$w/lora.jsonl" "$w/base.jsonl" > "$R/ours.tsv" 2>> "$R/errors.txt" || rc=$?
codes="$codes check $rc"
grep -v -e 'agent.cpp' -e '^(null): No such file or directory$' \
  "$R/errors.txt" > "$R/errors-other.txt" || true
# 001: exit code of qlora_export
if [ "$export_rc" = 0 ]; then r=OK; else r=NG; fi
printf 'ITa-T23-001\t%s\t%s\t0\texit code of qlora_export\n' "$r" "$export_rc" >> "$R/summary.tsv"
for id in 002; do
  awk -F'\t' -v id="ITa-T23-$id" '$1 == id' "$R/ours.tsv" | awk -F'\t' -v OFS='\t' '{ r = ($2 + 0 <= $3 + 0) ? "OK" : "NG"; print $1, r, $2, $3, $4 }' >> "$R/summary.tsv"
done
# 003: the log line "loaded <2n> tensors from lora file", n = the targets' count
# (qlora_export's own line: "exported <n> adapters (<2n> tensors, ...")
n=$(sed -n 's/^exported \([0-9]*\) adapters.*/\1/p' "$R/runs/out.txt" | tail -1)
logged=$(grep -m1 -o 'loaded [0-9]* tensors from lora file' "$R/server-lora.log" | awk '{print $2}' || true)
if [ -n "$n" ] && [ -n "$logged" ]; then
  v=$(( logged > 2 * n ? logged - 2 * n : 2 * n - logged )); r=OK; [ "$v" = 0 ] || r=NG
else
  v=-; r=NG
fi
printf 'ITa-T23-003\t%s\t%s\t0\tllama-server log "loaded %s tensors from lora file" against 2n = %s\n' \
  "$r" "$v" "${logged:-none}" "$((2 * ${n:-0}))" >> "$R/summary.tsv"
for id in 004 005 006; do
  line=$(awk -F'\t' -v id="ITa-T23-$id" '$1 == id' "$R/ours.tsv")
  if [ -z "$line" ]; then
    printf 'ITa-T23-%s\tNG\t-\t-\tno output from the driver\n' "$id" >> "$R/summary.tsv"
    continue
  fi
  printf '%s\n' "$line" | awk -F'\t' -v OFS='\t' '{ r = ($2 + 0 <= $3 + 0) ? "OK" : "NG"; print $1, r, $2, $3, $4 }' >> "$R/summary.tsv"
done
sort -o "$R/summary.tsv" "$R/summary.tsv"
printf 'driver\texit codes:%s; %s other stderr lines (%s)\n' \
  "$codes" "$(wc -l < "$R/errors-other.txt")" "$R/errors-other.txt" >> "$R/summary.tsv"
cat "$R/summary.tsv"
