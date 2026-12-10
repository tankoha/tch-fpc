# Program flow — leak check in the filter (T24)

Control flow of the T24 changes in the unit `DialectVerify`: `UnfreedBlocks`, `LeakVerdict`,
`RunLimitedEnv` (and `RunLimited`), the argument list of `CompileStep`, the leak parts of
`VerifyFile`, and the option of `VerifyMain`. The details are in
`docs/detailed-design/T24-detailed.md` (§2); the external design is
`docs/external-design/T24-external.md`. Unchanged T06/T22 flows: see
`T06-DialectVerify-flow.md` and `T22-oxygene-flow.md`.

## `UnfreedBlocks` flow

```mermaid
flowchart TD
    A([UnfreedBlocks ALog]) --> R[Result := -1]
    R --> L{another line in ALog? — split at LF}
    L -->|no| Out([Return Result — -1 when no line matched])
    L -->|yes| P{line contains the marker space, unfreed memory blocks, space, colon, space at position 2 or later?}
    P -->|no| L
    P -->|yes| N{text before the marker is digits only, parsed to a non-negative integer?}
    N -->|no — a word, a sign, empty| L
    N -->|yes| V[Result := that number] --> Out
```

`UT-DialectVerify-401`: `2 unfreed memory blocks : 208` in a full report → 2; `0 unfreed
memory blocks : 0` → 0; `1 unfreed ...` → 1; CRLF lines; empty text, a report without the line,
`x unfreed ...`, `-3 unfreed ...` → -1; a bad line before a good one → the good one's number.

## `LeakVerdict` flow

```mermaid
flowchart TD
    A([LeakVerdict ALogPath]) --> I[ADetail := empty; Result := accepted; Count := -1]
    I --> F{ReadTextFile ALogPath succeeds?}
    F -->|yes| U[Count := UnfreedBlocks of the text]
    F -->|no — file missing or unreadable| C
    U --> C{Count}
    C -->|less than 0| NR[Result := leak; ADetail := no heap report]
    C -->|greater than 0| LK[Result := leak; ADetail := Count as decimal]
    C -->|0| Out([Return accepted, detail empty])
    NR --> Out2([Return leak])
    LK --> Out2
```

## `RunLimitedEnv` flow (the T24 part; the rest is `RunLimited`, T06 2.9)

```mermaid
flowchart TD
    A([RunLimitedEnv AExe, AArgs, ADir, AExtraEnv, ...]) --> B[resolve bare name, relative exe and dir as T06 — unchanged]
    B --> C[create TProcess; Executable, Parameters, CurrentDirectory, Options — unchanged]
    C --> E{AExtraEnv is not empty?}
    E -->|no| G[Environment stays empty: the child inherits the parent's environment]
    E -->|yes| CP[add every variable of this process to P.Environment — 1 to GetEnvironmentVariableCount]
    CP --> AD[add AExtraEnv — NAME=value]
    AD --> G
    G --> X[Execute, poll, time limit, kill group, drain, exit code — unchanged]
```

`RunLimited(AExe, AArgs, ADir, ATimeoutMs, ...)` calls `RunLimitedEnv(..., '', ...)`.
`UT-DialectVerify-406`: the child prints `NAME` and `HOME` with and without the extra variable.

## `CompileStep` flow (argument list)

```mermaid
flowchart TD
    A([CompileStep ..., ADelphi, ALeakCheck, ...]) --> P[checks and delphi copies — T06 and 2026-12-03, unchanged]
    P --> N[N := 5; delphi adds 4; leak check adds 1]
    N --> D{ADelphi?}
    D -->|yes| DF[-Mdelphiunicode, -Manonymousfunctions, -Mfunctionreferences, -Minlinevars]
    D -->|no| G
    DF --> G{ALeakCheck?}
    G -->|yes| GH[-gh]
    G -->|no| V
    GH --> V[-vew, -l-, -FE out, -FU out, source — unchanged]
    V --> R[run the compiler — unchanged; result states unchanged]
```

The six-argument `CompileStep` calls this with `ALeakCheck = False`.
`UT-DialectVerify-403` to `405`: the arguments with and without the check, for plain and delphi.

## `VerifyFile` flow (leak check)

```mermaid
flowchart TD
    A([VerifyFile ..., ALeakCheck, AOK]) --> D[read source, dialect, compiler, out dir W — unchanged]
    D --> LK[Leak := ALeakCheck and Dialect is not oxygene]
    LK --> OX{Dialect is oxygene?}
    OX -->|yes| OS[OxygeneStep — unchanged]
    OX -->|no| CS[CompileStep with Leak]
    OS --> ST
    CS --> ST{State}
    ST -->|no compiler / timeout| SK[skipped — unchanged]
    ST -->|fail| PF[pitfall rows: accepted / wrong-error / compile-error — unchanged, no run, no report]
    ST -->|ok, source has expect-error| PO[compiled-but-should-fail — unchanged]
    ST -->|ok| RUN{Dialect is oxygene?}
    RUN -->|yes| RO[RunLimited the dotnet run — unchanged]
    RUN -->|no| HE[HeapEnv := HEAPTRC=log= plus absolute W plus /heaptrc.log when Leak, else empty]
    HE --> RE[RunLimitedEnv ExePath, W, HeapEnv]
    RO --> RES
    RE --> RES{run result}
    RES -->|time limit| TO[timeout — unchanged]
    RES -->|exit code not 0| RE2[run-error with the code — unchanged]
    RES -->|could not start| SK2[skipped could not start — unchanged]
    RES -->|ran, code 0| EX{expected file}
    EX -->|equals the output| AC[Outcome := accepted]
    EX -->|differs| WO[wrong-output — unchanged]
    EX -->|missing| NE[no-expected — unchanged]
    AC --> LQ{Leak?}
    LQ -->|no| FIN
    LQ -->|yes| LV[Outcome := LeakVerdict of absolute W plus /heaptrc.log; Detail from it]
    LV --> FIN[Oxygene work dir deleted, AOK := IsGoodOutcome — leak is false; result line]
```

The six-argument `VerifyFile` calls this with `ALeakCheck = False`.
`UT-DialectVerify-407` to `421`.

## `VerifyMain` flow (the option)

```mermaid
flowchart TD
    A([next argument A]) --> H{A is --help?}
    H -->|yes| U[usage line K_USAGE, exit 0 — unchanged text now with the option]
    H -->|no| DD{A is --?}
    DD -->|yes| PA[the rest are paths — --leak-check there is a path]
    DD -->|no| DI{A is --dialect or --timeout?}
    DI -->|yes| DT[value handling — unchanged]
    DI -->|no| LC{A is --leak-check?}
    LC -->|yes| SL[Leak := True; next argument — twice is the same as once]
    LC -->|no| UN{another -- word?}
    UN -->|yes| UE[usage, exit 2 — unchanged]
    UN -->|no| PT[a path — unchanged]
    SL --> A
```

The files then go to `VerifyFile(..., Leak, OK)`; any outcome that is not good (also `leak`)
gives exit code 1. `UT-DialectVerify-422` to `426`, `UT-qlora_verify-004` to `006`.
