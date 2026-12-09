# T23 System Flow: qlora_export

## Components Used

| Component | Purpose |
|---|---|
| `GgufFile` | Read the base's `general.architecture` and tensor directory |
| `GgufMerge` | `MergeTargets` (names, dims), `LoadAdapters` (CPU pairs from `lora.ot`) |
| `Lora` | `TLoraPair.A`, `.B`, `.Rank`, `.Scale` |
| `Checkpoint` | `ReadRunState` (rank, scale, base_sha256) |
| `TrainCli` | `ShaFromName` |
| new unit `LoraExport` | `WriteAdapterGguf` (the file of T23-external) and `RunExportCLI` |
| new program `qlora_export` | thin wrapper around `RunExportCLI`, like `qlora_merge` |
| bundled `llama-server` (`/usr/local/lib/ollama/llama-server`, Ollama 0.40.13) | consumer: `--lora OUT` |

## Data Flow

```
state.json ──ReadRunState──> rank, scale, base_sha256 ──┐
BASE ──GgufFile──> general.architecture                 │
          └──MergeTargets──> targets (name, in, out) ───┤
lora.ot ──LoadAdapters──> pairs (A [r,in], B [out,r]) ──┤
                                                        v
                     LoraExport.WriteAdapterGguf ──> OUT.part ──rename──> OUT
                                                        │
llama-server -m BASE --lora OUT  <──────────────────────┘
```

No base tensor data is read. Memory: one pair at a time is enough; the
pairs of the 27B together are about 0.3 GB in fp32, so holding the whole
`TLoraSet` (as `LoadAdapters` does) is fine.

## Who Runs It

### Harness Owner / Implementer
- Unit tests on the tiny model (`tests/ut/QwenBlocksFixture.pas`).
- ITa on the rehearsal model (below).

### User
- On the trained 27B: `qlora_export BLOB ckpt-00002396 qwen-pascal-2396.lora.gguf`,
  then `llama-server -m BLOB --lora qwen-pascal-2396.lora.gguf` (base at its
  full context, adapter in fp32). The 27B check is done once by the harness
  owner with the GPUs free (see "27B check").

## Inputs

- A checkpoint directory of `qlora_train` (T17): `state.json`, `lora.ot`.
- The base GGUF it was trained on (sha256 in the file name, or
  `--base-sha256`).

## Unit Test Environment

- Tiny model of `tests/ut/QwenBlocksFixture.pas` (two trunk blocks: blk.0
  linear with `attn_qkv` 64→128, `attn_gate` 64→64, `ssm_out` 64→64;
  blk.1 full with `attn_q` 64→256, `attn_k` 64→64, `attn_v` 64→64,
  `attn_output` 128→64), as in T18's tests. GPUs hidden.
- A `TLoraSet` with non-zero A and B (fixed seed) saved as a checkpoint
  (`state.json` + `lora.ot`), as `GgufMerge_test` does.
- What the tests check, reading the written file back with `GgufFile`:
  - the six keys, their types and values (alpha = scale × rank as float32);
  - 2 × 7 tensors, names `<target>.weight.lora_a` / `.lora_b` in target
    order, type F32, dims `[in, r]` and `[r, out]`;
  - data offsets multiples of 32; the file size is the end of the last
    tensor's padding;
  - every tensor's bytes equal the pair's A or B as stored (max |diff| 0);
  - the CLI: usage errors (exit 2), the runtime errors of T23-external
    (exit 1), no `.part` left after a failure, an existing OUT replaced.

## ITa Environment

Driver: `tests/ita/T23-run.sh`, same frame as `tests/ita/T18-run.sh`:
builds `src/qlora_train.pas`, `src/qlora_export.pas` and the check program
against `src/`, runs on the CPU in a fresh directory outside the project,
writes `<project root>/work/ita/T23/summary.tsv` (case, OK|NG, value,
limit, note).

1. Train on `tests/ita/T17/train.jsonl` (8 records, 4 epochs, lr 1e-3,
   warm-up 1) on the rehearsal model: `ckpt-00000004` (the T18 run).
2. `qlora_export MODEL ckpt-00000004 adapter.gguf`.
3. Start the bundled `llama-server` on the all-F32 copy of the rehearsal
   model (`build/models/Qwen3.5-0.8B-F32.gguf`) with `--lora adapter.gguf`,
   on the CPU (`-ngl 0`, GPUs hidden), `-ctk f32 -ctv f32 -fa off`, a free
   local port; take the top 20 log-probabilities of the prompts of
   `work/oracle/T11/prompts.jsonl` as `work/oracle/T11/make-oracle.bb`
   does (`/completion`, `n_predict` 1, `n_probs` 20, no prompt cache).
   Stop the server.
4. The Pascal forward with the adapter attached (fp32, CPU) on the same
   prompts, as `tests/ita/T18/merge_check.pas` computes it.

No `--base-sha256`, as in T18: the rehearsal model's file name carries
no sha256, so the check is skipped.

## ITa Cases

| Case | Description | Limit |
|---|---|---|
| ITa-T23-001 | Exit code of `qlora_export` | 0 |
| ITa-T23-002 | Max \|diff\| between the file's A/B tensors and `lora.ot`'s | 0 |
| ITa-T23-003 | `llama-server` loads the adapter: the log line `loaded <2n> tensors from lora file` with n = the target count (value: \|logged − 2n\|) | 0 |
| ITa-T23-004 | Max over prompts of the mean \|Δ logprob\| over the top 10: `llama-server` + `--lora` vs Pascal with adapter | 0.02 |
| ITa-T23-005 | Same without `--lora` vs Pascal without adapter (the frame's own error) | 0.02 |
| ITa-T23-006 | Top-1 disagreements between case 004's two sides where the Pascal margin exceeds 0.5 | 0 |

Case 005 shows that a miss in 004 is the adapter's and not the setup's.
If case 004 misses while 005 passes, stop and report: the likely causes
are the scale (alpha / rank) and the orientation of A and B.

## 27B Check (harness owner, once, GPUs free)

- Export `work/m4/run/out/ckpt/ckpt-00002396` against the Q4 blob.
- `llama-server -m BLOB --lora OUT` on the cards (`-ngl 99`), at 128k
  context: it must fit (the adapter adds about 0.3 GB to the base's
  16.8 GB).
- Top 50 on the prompts of `work/m5/diag` against `diag/a.jsonl` (Pascal
  bf16 with the adapter) and `diag/m.jsonl` (the Q8_0 merge): the adapter
  file should be at least as close to A as the merge is, on text-ja in
  particular. The result goes into DESIGN 8.11 ("M5 measured"), not into
  a pass/fail gate.

## Timing

- Export: seconds for the rehearsal model, under a minute for the 27B
  (reading `lora.ot`, writing about 0.3 GB).
- ITa: about 6 minutes (training as in T18, plus a llama-server start on
  the 0.8B model).
