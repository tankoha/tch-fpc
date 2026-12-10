# T24 External Design: Leak Check in the Filter

## Purpose

The filter (`qlora_verify`, unit `DialectVerify`) accepts a generated
program when it compiles, ends with code 0 and prints the expected output.
A program that never frees its objects passes: a short program's memory
goes back to the system at exit. A model trained on such samples copies
the habit. In the devstral objfpc pilot (local session 17, 2026-12-10) an
accepted record left its `TFPGList` unfreed (2 blocks).

T24 adds an optional leak check: with `--leak-check`, a program of the
FPC-compiled dialects is built with FPC's `heaptrc` unit and rejected
with the new outcome `leak` when blocks are left unfreed at exit.

Decisions of the user (2026-12-10): a leak rejects the record (a new
outcome, not a mark on an accepted one); the check is an option, off by
default, so that `qlora_eval`, `qlora_dataset` and the evaluation numbers
of M5 do not change.

## Command Line

```
qlora_verify [--dialect D] [--timeout SECONDS] [--leak-check] PATH...
```

- `--leak-check` takes no value. Like the other options it may stand
  anywhere before `--`; given twice, it is the same as once.
- Without it, everything is as before T24: the same compiler command
  lines, the same runs, the same result lines and exit codes.
- The usage line (`--help`, usage errors) shows the new option as above.

## Dialects

| Dialect | Class | Leak check with `--leak-check` |
|---|---|---|
| `objfpc` | `compiled-run` | yes |
| `fpc-delphi` | `compiled-run` | yes |
| `unleashed` | `compiled-run` | yes |
| `delphi` | `fpc-approx` | yes (built by the Unleashed compiler as before) |
| `oxygene` | `compiled-run` | no: .NET frees memory itself; the option is ignored, the outcome is as without it |

Measured by the harness owner (2026-12-10): `-gh` works with FPC 3.2.2 in
objfpc and delphiunicode modes and with the Unleashed compiler; a
`TStringList` left unfreed gives `2 unfreed memory blocks` in each.

## Build and Run with the Check

1. The compiler command line gets one more argument, `-gh` (link the
   `heaptrc` unit). All other arguments stay as they are.
2. The program runs as before (in its out directory, same time limit),
   with one variable added to the environment it inherits:
   `HEAPTRC=log=<out directory>/heaptrc.log`. The rest of the environment
   is passed on unchanged.
3. The report goes to that file, never to the program's output.
   **Why:** without `log=`, `heaptrc` writes its report to standard
   error, which the filter merges into the output it compares with the
   expected file; the report would turn every program into
   `wrong-output`.
4. The report's line `N unfreed memory blocks : M` gives N.

## Outcomes

The leak check comes last. It changes only an outcome that would
otherwise be `accepted` after a run:

| Run result | Outcome without the option | Outcome with `--leak-check` | Detail |
|---|---|---|---|
| output matches, N = 0 | `accepted` | `accepted` | (none) |
| output matches, N > 0 | `accepted` | `leak` | N (decimal) |
| output matches, no report or no `unfreed` line in it | `accepted` | `leak` | `no heap report` |
| output differs | `wrong-output` | `wrong-output` | as before |
| exit code ≠ 0, time limit, no expected file | as before | as before | as before |
| compile fails, pitfall (`expect-error:`) samples | as before (not run) | as before | as before |

- `leak` is not a good outcome: like `wrong-output` it makes the exit
  code 1.
- A missing report counts as a leak (fail closed): the check cannot show
  that the program freed its memory.
- The detail never contains a path.

## Users

- `gen/gen.bb` (the generator driver) passes `--leak-check` and turns the
  outcome `leak` into a repair request naming N (done by the harness
  owner after T24, not part of the unit).
- `qlora_eval` (T20) and `qlora_dataset` (T19) do not pass the option
  and keep their results. Their ITa runs again with T24's `src/` as a
  regression check.

## Out of Scope

- Leak checks for Oxygene.
- Locating the leak (`heaptrc`'s call stacks): only the count is used.
- Re-checking data set v1 (the harness owner may run the new filter over
  it afterwards and report the counts).

## Acceptance

The ITa of T24 (`tests/ita/cases/T24-ita.cases.md`,
`tests/ita/T24-run.sh`): without the option the result lines on the ITa
files are identical to those of the filter before T24; with it the
outcomes are as planted, leak details are positive counts, exit codes are
as specified, no report text reaches a result line; the T19 and T20 ITa
pass with T24's `src/`.
