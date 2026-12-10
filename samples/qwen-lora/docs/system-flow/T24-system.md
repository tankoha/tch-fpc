# T24 System Flow: the Leak Check in the Verification Pipeline

## Flow

```
gen.bb run ──> qlora_verify --dialect D --leak-check main.pas
                  │
                  ├─ DetectDialect / ChooseCompiler          (unchanged)
                  ├─ CompileStep: ... -gh  (FPC dialects only, with the option)
                  ├─ run in <out>, HEAPTRC=log=<out>/heaptrc.log
                  ├─ compare the output with the expected file (unchanged)
                  └─ only if that would be `accepted`:
                       read <out>/heaptrc.log → N unfreed blocks
                       N = 0 → accepted;  N > 0 → leak N;  no report → leak "no heap report"
               <── result line: path TAB dialect TAB class TAB outcome TAB detail
gen.bb: outcome `leak` → repair request ("N memory blocks are not freed ...")
```

## Callers

| Caller | Passes `--leak-check` | Effect of T24 |
|---|---|---|
| `qlora_verify` CLI used by `gen/gen.bb` | yes (from T24 on) | leaking records are repaired or rejected |
| `qlora_dataset` (T19) | no | none: identical results |
| `qlora_eval` (T20) | no | none: identical results, the M5 numbers stay comparable |
| harness owner's ad-hoc runs | as wanted | — |

The units' callers that do not pass the option must see byte-identical
results; the T19 and T20 ITa run again with T24's `src/` to show it.

## Files

- The report `heaptrc.log` lies in the run's out directory
  (`<work root>/<n>/`), next to the program, and stays there like the
  program (the out directories are kept as before; Oxygene's are deleted,
  but Oxygene is not checked).

## Unit Tests

The UT builds and runs small programs with the system FPC, as the other
rows of `DialectVerify` do: a program that frees everything (accepted), one
that leaks (`leak` N), one whose leak comes with a wrong output
(`wrong-output`), one with a non-zero exit (`run-error`), a pitfall
sample, the option's absence (identical command line, no `-gh`, no
`HEAPTRC`), the report missing (`no heap report`), and the usage line.
Tests that need the Unleashed compiler or the Elements flatpak follow the
existing rows' rule for those tools.

## ITa

`tests/ita/T24-run.sh` (written by the harness owner; agents run it and do
not change it):

1. builds the filter from `src/` and the filter as it was before T24
   (from git, commit `1a3fff7`) and runs both, without the option, on
   `tests/ita/T24/files`;
2. runs the new filter with `--leak-check` on the same files, and on the
   two non-leaking files alone (exit code 0);
3. runs the T19 ITa (needs `QLORA_MODEL`, the rehearsal GGUF) and the T20
   ITa with the same `src/`;
4. `tests/ita/T24/check.bb` gives the cases of
   `tests/ita/cases/T24-ita.cases.md` into `work/ita/T24/summary.tsv`.
