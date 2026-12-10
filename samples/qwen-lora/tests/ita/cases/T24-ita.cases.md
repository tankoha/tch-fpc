# T24 ITa Test Cases

| Case ID | Title | Expected (short) |
|---------|-------|------------------|
| ITa-T24-001 | Without `--leak-check`: result lines identical to the filter before T24 (commit 1a3fff7) | 0 differing lines |
| ITa-T24-002 | With `--leak-check`: 10 files, outcome as planted (expected.tsv, third column) | 0 mismatches |
| ITa-T24-003 | `leak` lines: detail a positive decimal count | 0 bad lines |
| ITa-T24-004 | Exit codes: 1 on the whole directory with the option, 0 on ok-objfpc and exc-objfpc with the option, 1 without it on the directory | 0 wrong |
| ITa-T24-005 | No report text (`heaptrc`, `unfreed`, `Heap dump`) and no path in any detail | 0 lines |
| ITa-T24-006 | `--help` names `[--leak-check]`; `--leak-check` given twice is accepted | 0 wrong |
| ITa-T24-007 | The T19 ITa with this src/: NG cases | 0 (6 OK expected) |
| ITa-T24-008 | The T20 ITa with this src/: NG cases | 0 (5 OK expected) |

## Command

```sh
QLORA_MODEL=<rehearsal GGUF> <project root>/tests/ita/T24-run.sh
```

## Result File

`<project root>/work/ita/T24/summary.tsv`

The summary contains: case, OK/NG, value, limit, note; followed by the exit
codes and the count of stderr lines other than GPU warnings. OK when value ≤
limit.

`qlora_verify` exits 1 on the whole directory (planted faults); that is
expected and checked by ITa-T24-004.
