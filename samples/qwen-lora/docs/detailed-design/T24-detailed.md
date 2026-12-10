# Detailed design — leak check in the filter (T24)

Based on the external design `docs/external-design/T24-external.md` and the system flow
`docs/system-flow/T24-system.md`. The functions T24 changes are those of the unit
`DialectVerify` (T06, extended by T22; `docs/detailed-design/T06-detailed.md`,
`T22-detailed.md`). The program flow is `docs/program-flow/T24-leakcheck-flow.md`.

With `--leak-check`, a program of the FPC-compiled dialects is built with `-gh` (FPC's
`heaptrc` unit), run with `HEAPTRC=log=<out>/heaptrc.log`, and a run that would be
`accepted` becomes `leak` when the report shows unfreed blocks (or no report). Without the
option nothing changes: same compiler arguments, same environment, same results.

## 1. Module structure

| Source file | T24 change |
|---|---|
| `src/DialectVerify.pas` | New constant `OUT_LEAK = 'leak'`; `K_USAGE` shows `[--leak-check]`; new functions `UnfreedBlocks`, `LeakVerdict`, `RunLimitedEnv`; new overloads `CompileStep` (with `ALeakCheck`) and `VerifyFile` (with `ALeakCheck`); `VerifyMain` parses `--leak-check` |
| `src/qlora_verify.pas` | unchanged (forwarding only; the usage text comes from the unit; only its header comment names the option) |
| `src/EvalCli.pas`, `src/DatasetCli.pas` | unchanged: they call the six-argument `VerifyFile`, which stays |

Existing signatures stay valid; the old functions become thin forwarders to the new ones
with `ALeakCheck = False` / no extra environment, so the callers compile and behave
byte-identically.

## 2. Function specifications

### 2.1 `OUT_LEAK` and `K_USAGE`

```pascal
OUT_LEAK = 'leak';
K_USAGE = 'usage: qlora_verify [--dialect D] [--timeout SECONDS] [--leak-check] PATH...';
```

`IsGoodOutcome` (T06 2.18) is not changed: `leak` is neither `accepted`, `static-ok` nor
`skipped`, so it is not good and `VerifyMain` returns exit code 1 for it.

### 2.2 `function UnfreedBlocks(const ALog: string): Integer`

Reads a `heaptrc` report text. Returns N of the first line that starts with a decimal
number followed by `' unfreed memory blocks : '` (for example
`2 unfreed memory blocks : 208`, `0 unfreed memory blocks : 0`); a line whose text before
the marker is not a non-negative decimal integer does not match. Returns `-1` when no line
matches (empty text, truncated report). Lines end with LF or CRLF (only the part before the
marker is read). No exceptions.

### 2.3 `function LeakVerdict(const ALogPath: string; out ADetail: string): string`

Decides the outcome of a run that has matched the expected output.

1. `ADetail := ''`, `Result := OUT_ACCEPTED`.
2. Read the file with `ReadTextFile`; when it cannot be read the count is `-1`, otherwise
   `UnfreedBlocks` of its text.
3. count `< 0` → `Result := OUT_LEAK`, `ADetail := 'no heap report'` (fail closed).
4. count `> 0` → `Result := OUT_LEAK`, `ADetail := IntToStr(count)`.
5. count `= 0` → `OUT_ACCEPTED`, detail empty.

The detail never contains a path.

### 2.4 `function RunLimitedEnv(const AExe: string; const AArgs: array of string; const ADir, AExtraEnv: string; ATimeoutMs: Integer; out AOutput: string; out AExitCode: Integer; out ATimedOut: Boolean): Boolean`

The body of `RunLimited` (T06 2.9, BUG-003/010 fixes included) with one addition: when
`AExtraEnv <> ''` (one `NAME=value` string) the child gets `P.Environment` = every variable of
the current process (`GetEnvironmentVariableCount` / `GetEnvironmentString`, 1-based) plus
`AExtraEnv`. **Why the copy:** `TProcess.Environment` replaces the whole environment when it is
not empty, so setting only `HEAPTRC` would drop `PATH` and `HOME`. When `AExtraEnv = ''` the
Environment stays empty and the child inherits as before.

`RunLimited(AExe, AArgs, ADir, ATimeoutMs, ...)` keeps its signature and calls
`RunLimitedEnv(..., '', ...)`.

### 2.5 `CompileStep` overload

```pascal
function CompileStep(ACompiler, ASrcPath, AOutDir: string; ATimeoutMs: Integer;
  ADelphi, ALeakCheck: Boolean; out ALog: string; out AExePath: string): TCompileState;
```

The T06/T22 body, with one change: after the delphi flags and before `-vew`, `-gh` is added
when `ALeakCheck`. The argument count is `5 + 4 (delphi) + 1 (leak check)`. The six-argument
form keeps its signature and forwards with `ALeakCheck = False`. The arguments for
`ALeakCheck = False` are exactly the previous ones. `BuildCompileCmdLine` (a documentation
helper) is not changed.

### 2.6 `VerifyFile` overload

```pascal
function VerifyFile(ASrcName, AForcedDialect: string; ATimeoutSec: Integer;
  const AEnv: TEnvRec; AWorkRoot: string; ALeakCheck: Boolean; out AOK: Boolean): string;
```

The six-argument form (the one `EvalCli` and `DatasetCli` call) forwards with
`ALeakCheck = False`. In the new body, `Leak := ALeakCheck and (Dialect <> D_OXYGENE)`
(**Why:** .NET frees memory itself; the option is ignored for Oxygene).

- compile: `CompileStep(..., Leak, ...)` (non-Oxygene branch);
- run (non-Oxygene branch): `RunLimitedEnv(ExePath, [], W, HeapEnv, ...)` with
  `HeapEnv := 'HEAPTRC=log=' + ExpandFileName(W) + '/heaptrc.log'` when `Leak`, else `''`
  (the log path is absolute, because the program runs with `W` as working directory and `W`
  can be relative);
- after the expected-output comparison gives `OUT_ACCEPTED` and `Leak`:
  `Outcome := LeakVerdict(ExpandFileName(W) + '/heaptrc.log', Detail)`.

Everything else (skipped, compile-error, pitfall rows, run-error, timeout, wrong-output,
no-expected, the Oxygene work-dir deletion) is unchanged and runs before the leak check, so
the check changes only a would-be `accepted` after a run. The pitfall (`expect-error:`)
paths never run the program and never read a report.

### 2.7 `VerifyMain`

A new option `--leak-check` (no value, `Leak := True`, `Inc(I)`, `Continue`) next to
`--dialect` and `--timeout`: allowed anywhere before `--`, repeated is the same as once;
after `--` it is a path like any other word. `VerifyMain` calls the seven-argument
`VerifyFile` with `Leak`. The usage lines (`--help`, usage errors) are `K_USAGE`.

## 3. Data structures

No new type. New string constant `OUT_LEAK`, changed `K_USAGE`. The report is the file
`<out>/heaptrc.log` (`<out>` = `<work root>/<n>`); it stays next to the program like the
program does. Report lines used:

```
29 memory blocks allocated : 1589/1616
27 memory blocks freed     : 1381/1408
2 unfreed memory blocks : 208
```

## 4. Processing: external design rules to code

| External design rule | Where |
|---|---|
| `--leak-check` option, no value, anywhere before `--`, twice = once | 2.7, `VerifyMain` branch `A = '--leak-check'` |
| Usage line shows the option | 2.1, `K_USAGE` |
| Without the option the same command lines, runs, result lines, exit codes | 2.4–2.6: defaults `False` / `''`; old signatures forward |
| `-gh` added to the compiler arguments only with the option | 2.5 |
| Child gets the inherited environment plus `HEAPTRC=log=<out>/heaptrc.log`, only with the option | 2.4, 2.6 `HeapEnv` |
| Report to the file, never to the program's output | `log=` in `HeapEnv` (the unit never adds the report to `RunOut`) |
| N from `N unfreed memory blocks : M` | 2.2 |
| Leak check last, changes only a would-be `accepted` | 2.6 (call after the comparison) |
| N = 0 accepted; N > 0 `leak` N; no report / no `unfreed` line `leak` `no heap report` | 2.3 |
| Wrong output, non-zero exit, timeout, no expected file, compile failure, pitfall: as before | 2.6 order of the branches |
| `leak` not good, exit code 1 | 2.1 (`IsGoodOutcome` unchanged), `VerifyMain` |
| Oxygene: option ignored | 2.6 `Leak := ALeakCheck and (Dialect <> D_OXYGENE)` |
| Detail never contains a path | 2.3 |
| `qlora_eval`, `qlora_dataset` unchanged | 1: six-argument `VerifyFile` forwards |

## 5. Change history

| Date | Change | Reason |
|---|---|---|
| 2026-12-10 | First version (T24) | optional leak check; a model copies unfreed objects from accepted samples |
