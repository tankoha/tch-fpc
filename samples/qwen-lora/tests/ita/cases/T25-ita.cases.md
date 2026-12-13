# T25 ITa Test Cases

| Case ID | Title | Expected (short) |
|---------|-------|------------------|
| ITa-T25-001 | Precondition: the host's .NET runtime patch is higher than the flatpak's (same major and minor), so the run exercises the fix | 0 (1 when not) |
| ITa-T25-002 | The T22 ITa with this src/ (11 Oxygene files as planted, no work directories left, T19 ITa with its Oxygene record): NG cases | 0 (6 OK expected) |
| ITa-T25-003 | The 159 Oxygene answers of M5 (2396) that have a code block, forced to `oxygene`: outcome different from M5's (78 accepted, 36 wrong-output, 1 timeout, 44 compile-error) | 0 mismatches |
| ITa-T25-004 | Without `--leak-check`: result lines of the FPC files of the T24 ITa identical to the filter before T25 (commit 112f3ad) | 0 differing lines |
| ITa-T25-005 | With `--leak-check`: the same comparison | 0 differing lines |
| ITa-T25-006 | With `--leak-check`: all 10 files of the T24 ITa, the Oxygene one included, outcome as planted (T24 expected.tsv, third column) | 0 mismatches |
| ITa-T25-007 | The T20 ITa with this src/: NG cases | 0 (5 OK expected) |

## Command

```sh
QLORA_MODEL=<rehearsal GGUF> <project root>/tests/ita/T25-run.sh
```

Needs M5's answers and report in `work/m5/eval/` (`after.jsonl`,
`report/results.tsv`; git-ignored, on the harness owner's host).

## Result File

`<project root>/work/ita/T25/summary.tsv`

The summary contains: case, OK/NG, value, limit, note; followed by the exit
codes and the count of stderr lines other than GPU warnings. OK when value ≤
limit. Takes about 20 minutes (most of it the M5 answers).

`qlora_verify` exits 1 on the T24 files and on the M5 answers (faults);
that is expected.
