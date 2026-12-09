# T23 External Design: qlora_export

## Purpose

`qlora_export` writes a checkpoint's LoRA adapters as a llama.cpp LoRA
adapter GGUF. The bundled `llama-server` then applies them at run time to
the unchanged base model with `--lora FILE`.

Why (M5, 2026-12-09): the D3 merge keeps the adapted tensors in Q8_0. That
rounding moves the output (fidelity ratio 7.0 on text-ja), and the merged
file fits the cards only up to an 80k context. An adapter file keeps A and
B in fp32 and leaves the base as it is. Ollama 0.40.13 no longer creates
models with LoRA adapters, so this file is for `llama-server` only.

## Command Line

```
qlora_export [--base-sha256 H] BASE CKPT OUT
```

- `BASE`: path to the base GGUF model file (the one the checkpoint was
  trained on)
- `CKPT`: path to the checkpoint directory (contains `lora.ot` and
  `state.json`)
- `OUT`: path for the adapter GGUF file
- `--base-sha256 H`: optional sha256 hash of the base model (64 hex
  characters)

The arguments, the base sha256 check and the part file behave exactly as
in `qlora_merge` (T18). The base is read only for its metadata and its
tensor directory; no tensor data of the base is read or copied.

## Adapter File Contents

GGUF version 3, alignment 32 (no `general.alignment` key is written).

### Metadata (in this order)

| Key | GGUF type | Value |
|---|---|---|
| `general.architecture` | string | copied from the base's `general.architecture` (`qwen35`) |
| `general.type` | string | `adapter` |
| `adapter.type` | string | `lora` |
| `adapter.lora.alpha` | float32 | the checkpoint's `scale × rank` (32 for rank 16, scale 2) |
| `qlora.base_sha256` | string | the sha256 the check used; empty string when none is known |
| `qlora.checkpoint` | string | the last path component of `CKPT` (e.g. `ckpt-00002396`) |

`llama-server` applies `scale = alpha / rank` with rank = the
`lora_b` tensor's first dimension, which gives back the checkpoint's
scale. The `qlora.*` keys are ignored by llama.cpp; they record where the
file came from.

### Tensors

- Targets: the same as `qlora_merge` (`GgufMerge.MergeTargets`): per trunk
  block (blocks minus `qwen35.nextn_predict_layers`) the linear targets
  (`attn_qkv`, `attn_gate`, `ssm_out`) or the full targets (`attn_q`,
  `attn_k`, `attn_v`, `attn_output`). The 27B has 208.
- Per target, in the order of `MergeTargets`, two tensors:

| Name | Type | Dims (GGUF order, `ne`) | Data |
|---|---|---|---|
| `<target>.weight.lora_a` | F32 (0) | `[InDim, Rank]` | the pair's A (torch shape `[Rank, InDim]`), row-major |
| `<target>.weight.lora_b` | F32 (0) | `[Rank, OutDim]` | the pair's B (torch shape `[OutDim, Rank]`), row-major |

- A and B are written as stored, without the scale. llama.cpp computes
  `W·x + scale · B·(A·x)`, the same as `TLoraPair.Delta`.
- Each tensor's data starts at a multiple of 32 from the data section,
  padded with zero bytes. The file ends after the last tensor's padding.

These follow llama.cpp's loader (`llama-adapter.cpp`): `general.type`
must be `adapter`, the architecture must equal the model's, `adapter.type`
must be `lora`; tensor names end in `.lora_a` / `.lora_b` after the base
tensor's name; `lora_a.ne[0]` = the base tensor's `ne[0]`,
`lora_b.ne[1]` = its `ne[1]`, and `lora_a.ne[1]` = `lora_b.ne[0]`.

## Base SHA256 Check

As in T18:
1. If `--base-sha256 H` is given, use H
2. Otherwise, extract from the base filename: `sha256-<64 hex>`
3. If both the checkpoint's `base_sha256` (from `state.json`) and the
   given or extracted sha256 are known, they must be equal (literal
   comparison)
4. Mismatch: error, exit 1

## Part File

- Output is written to `<OUT>.part` first
- On success, renamed to `<OUT>` (replaces an existing file)
- On failure, the part file is removed

## Output

On success one line on stdout:
`exported <n> adapters (<2n> tensors, <bytes> bytes) to <OUT>`.

## Exit Codes

| Code | Meaning |
|---|---|
| 0 | Success: adapter file written |
| 1 | Error: file not found, sha256 mismatch, GGUF error, write error, etc. |
| 2 | Usage error: wrong number of arguments, unknown option, missing value |

## Error Conditions

### Usage Errors (exit 2)
- `--base-sha256: value missing`
- `unknown option <arg>`
- `expected BASE CKPT OUT, got <n> arguments`

### Runtime Errors (exit 1)
- `no model file <base>`
- `the output must not be the base model`
- `not a checkpoint: <ckpt>`
- `the base model differs from the checkpoint's: <ckpt>`
- `the base has no general.architecture`
- Missing tensor in base, wrong tensor dimensions, missing adapter file,
  missing adapter, dimension mismatch: the messages of T18
  (`MergeTargets`, `LoadAdapters`)
- Write error: `cannot create file <out>.part`
- Rename error: `cannot rename <out>.part to <out>`

## Units Used

- `GgufFile` (T01): reading the base's metadata and tensor directory
- `GgufMerge` (T18): `MergeTargets`, `LoadAdapters`
- `Lora` (T12): `TLoraSet`, `TLoraPair` (A, B, Rank, Scale)
- `Checkpoint` (T16): `ReadRunState`
- `TrainCli` (T17): `ShaFromName`

`GgufWriter` (T04) is not used: it copies a source file's metadata and
cannot write new keys or a new tensor directory.

## Out of Scope

- F16 or quantised A and B (fp32 is 4 × rank × (in + out) bytes per
  target; for the 27B about 0.3 GB).
- Bases with `prism.hadamard` metadata (folded weights): llama.cpp applies
  the delta in the primal basis. The 27B and the rehearsal model have
  none.
- Importing the file into Ollama.

## Acceptance

- llama.cpp loads the file: `llama-server -m BASE --lora OUT` starts and
  logs `loaded <2n> tensors from lora file`.
- On the rehearsal model: the top-10 log-probabilities of `llama-server`
  on the all-F32 base copy with `--lora OUT` agree with the Pascal forward
  with the adapter attached within 0.02 (the H47 limit).
