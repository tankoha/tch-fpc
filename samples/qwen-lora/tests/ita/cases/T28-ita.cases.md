# T28 ITa Test Cases

| Case ID | Title | Expected (short) |
|---------|-------|------------------|
| ITa-T28-001 | `--check` on the 32 parseable records of the T19 ITa against T19's reference (rehearsal model): the planted `x-tokenizer` (answer one token short) and the second record of the duplicate id `o1` (the first REF line counts) | exit 1; stdout exactly `data.jsonl x-tokenizer answer`, `data.jsonl o1 prompt+answer`, `checked 32 records in 1 files: 30 match, 2 mismatch, 0 no reference` |
| ITa-T28-002 | The same with a reference without `o2` | exit 1; `o2 no reference` first, then 001's two lines; summary `29 match, 2 mismatch, 1 no reference` |
| ITa-T28-003 | The records without `x-tokenizer` and the second `o1` | exit 0; only the summary `checked 30 records in 1 files: 30 match, 0 mismatch, 0 no reference` |
| ITa-T28-004 | Two DATA files `sub/a.jsonl`, `sub/b.jsonl` (the records split 16/16), REF given as `./ref-tokens.jsonl` | exit 1; FILE printed as given (`sub/b.jsonl`); summary `checked 32 records in 2 files: 30 match, 2 mismatch, 0 no reference` |
| ITa-T28-005 | Usage errors: `--check` alone; no DATA; `--jsonl --check ...`; a trailing `--x`; `--x` in place of REF | each: exit 2, stderr exactly the two usage lines, stdout empty |
| ITa-T28-006 | Errors: missing DATA file; missing REF file; a REF line that is not JSON (line 33); a DATA record without `answer` (line 3) | each: exit 1, stderr `qlora_tokenize: ` naming the path or `REF line 33: ` / `data-bad.jsonl line 3: `; no summary line |
| ITa-T28-007 | T05's ITa (`tests/ita/T05-run.sh`) with this `src/` | exit 0; 8 OK, 0 NG |
| ITa-T28-008 | Data set v1.2 from `pascal-dialects-sft` (`data/qwen/dataset-v1.2/train.jsonl`, `valid.jsonl`) against `work/dataset-v1.2/ref-tokens.jsonl` with the 27B GGUF (the Ollama blob) | exit 0; summary `checked 5055 records in 2 files: 5055 match, 0 mismatch, 0 no reference` |

## Command

```sh
QLORA_MODEL=<rehearsal GGUF> <project root>/tests/ita/T28-run.sh
```

Needs `pascal-dialects-sft` next to tch-fpc (or `PDSFT`), the 27B GGUF
(`QLORA_BIG_MODEL`, default the Ollama blob of qwen3.8-27b) and
`work/dataset-v1.2/ref-tokens.jsonl` (git-ignored, on the harness owner's
host); T05's corpus in `work/oracle/T05` for 007.

## Result File

`<project root>/work/ita/T28/summary.tsv`: case, OK/NG, value, expected,
note. The outputs and expected outputs are next to it (`ITa-T28-NNN.*`).

## Oracle

001–004: the planted mismatch of T19's `make-ref.bb --plant` and T19's
duplicate id `o1`, whose two reference lines differ in both prompt and
answer (checked by the harness owner, 2026-12-14). 008: data set v1.2 was
built by `qlora_dataset` with the tokenizer check on the same reference and
model (`work/dataset-v1.2/run.sh`), which rejected no record for the
tokenizer.
