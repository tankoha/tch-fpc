# samples/qwen-lora

Japanese version: [README_jp.md](README_jp.md). English is canonical.

A tch-fpc sample that fine-tunes a `qwen35` GGUF model (the local Qwen3.8
27B, rehearsed on Qwen3.5 0.8B) with LoRA on the GGUF's packed weights, on
two Radeon cards, to write better Pascal in five dialects. Design: tch-fpc
`docs/DESIGN.md` section 8 (Theme B).

## The data work is in another repository

Since 2026-12-14 (DESIGN 8.21, step S5) the data work lives in
**[pascal-dialects-sft](https://github.com/tankoha/pascal-dialects-sft)**:
the generator driver (`gen/gen.bb`), the data specification, the verifier
(`DialectVerify`, `qlora_verify`), the data set builder (`DatasetFilter`,
`DatasetCli`, `qlora_dataset`), the evaluation tasks and evaluator
(`eval/`, `EvalCli`, `EvalReport`, `qlora_eval`) and the data sets
(`data/qwen/dataset-v1`, `-v1.1`, `-v1.2`). Their history up to tch-fpc
commit `9486080` stays in this repository.

Scripts of this sample find them with [`pdsft.sh`](pdsft.sh) (source it):
it sets `PDSFT` (default: `pascal-dialects-sft` next to the tch-fpc
checkout), `QLORA_VERIFY`, `QLORA_EVAL`, `QLORA_DATASET` (built there by
`./build.sh` into `work/bin/`), `EVAL_DIR` and `EVAL_TASKS`.

## What is here

| Path | What |
|---|---|
| `src/` | `GgufFile`, `GgufQuant*`, `GgufWriter`, `GgufMerge`, `QwenTokenizer`, `QwenChat`, `QwenBlocks`, `QwenModel`, `DeltaRule`, `PackedLinear`, `Lora*`, `Recompute`, `TrainData`, `TrainStep`, `Checkpoint`, the CLI units, and the programs `qlora_train`, `qlora_merge`, `qlora_export`, `qlora_logprobs`, `qlora_inspect`, `qlora_tokenize` |
| `tests/` | UT (`tests/ut`, fpcunit) and ITa (`tests/ita`) of those |
| `docs/` | external and detailed design, system and program flows (T01–T05, T07–T18, T21, T23, T28) |
| `tasks/` | the Hermes task files of the work so far (history; T06, T19, T20, T22, T24, T25 concern units now in pascal-dialects-sft) |
| `test-results/`, `docs/defects.md` | UT and ITa results, defects |
| `work/` | runs, models, checkpoints (git-ignored) |

## Before training: the tokenizer check (T28)

A data set from pascal-dialects-sft is not checked against any model's
tokenizer. Before training, compare it with the bundled `llama-server`'s
`/tokenize` on the model to be trained:

```sh
# llama-server running on PORT with the GGUF to be trained (CPU is enough)
bb tests/ita/T28/make-ref.bb PORT "$PDSFT/data/qwen/dataset-v1.2/train.jsonl" ref-train.jsonl
bb tests/ita/T28/make-ref.bb PORT "$PDSFT/data/qwen/dataset-v1.2/valid.jsonl" ref-valid.jsonl
cat ref-train.jsonl ref-valid.jsonl > ref.jsonl
work/bin/qlora_tokenize --check ref.jsonl MODEL.gguf train.jsonl valid.jsonl
```

Exit 0: every record's prompt and answer encode as `/tokenize` does.
Exit 1: the lines name the file, the record and the part that differs.
Design: `docs/external-design/T28-external.md`.

## Build and test

Programs: `fpc -Mobjfpc -Sh -O2 -Fusrc -Fu../../src -FU<units> src/<program>.pas`
(libtorch through `build/libtch` or `build/libtch-rocm`, see the work
scripts). UT with coverage: `bash .sdlc/ut-coverage.sh`; ITa:
`QLORA_MODEL=<rehearsal GGUF> tests/ita/TNN-run.sh`. Rules for agents:
[AGENTS.md](AGENTS.md).
