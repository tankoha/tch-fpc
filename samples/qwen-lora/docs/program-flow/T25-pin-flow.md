# Program flow — framework version pin (T25)

Control flow of the T25 additions to the unit `DialectVerify`. Details:
`docs/detailed-design/T25-detailed.md` (§2). Unchanged flows: `T06-DialectVerify-flow.md`,
`T22-oxygene-flow.md`, `T24-leakcheck-flow.md`.

## `PinPatchVersion` flow

```mermaid
flowchart TD
    A([PinPatchVersion AVersion]) --> R[Result := AVersion]
    R --> D1{a dot in the text?}
    D1 -->|no| Out([Return Result])
    D1 -->|yes| S[A := text before the first dot; Rest := after it]
    S --> D2{a dot in Rest?}
    D2 -->|no| Out
    D2 -->|yes| S2[B := before the second dot; C := after it]
    S2 --> G{A, B and C each digits only and not empty?}
    G -->|no — includes a third dot in C| Out
    G -->|yes| P[Result := A dot B dot 0] --> Out
```

`UT-DialectVerify-428`.

## `PinFrameworkNode` flow

```mermaid
flowchart TD
    A([PinFrameworkNode AObj]) --> N{nil or not a JSON object?}
    N -->|yes| F([False])
    N -->|no| V{key version present and a JSON string?}
    V -->|no| F
    V -->|yes| X[New := PinPatchVersion of the string]
    X --> C{New differs?}
    C -->|no| F
    C -->|yes| W[replace the string] --> T([True])
```

## `PinRuntimeConfig` flow

```mermaid
flowchart TD
    A([PinRuntimeConfig APath]) --> RD{ReadTextFile ok?}
    RD -->|no| F([False])
    RD -->|yes| PJ{GetJSON raises?}
    PJ -->|yes| F
    PJ -->|no| RT{root is an object with an object runtimeOptions?}
    RT -->|no| FR[free document] --> F
    RT -->|yes| FW[PinFrameworkNode of framework]
    FW --> AR{frameworks present and an array?}
    AR -->|no| CH
    AR -->|yes| EL[PinFrameworkNode of each element] --> CH
    CH{any node changed?}
    CH -->|no| FR
    CH -->|yes| WR{write FormatJSON back succeeds?}
    WR -->|yes| FT[free document] --> T([True])
    WR -->|no — caught| FR
```

`UT-DialectVerify-429` to `436`.

## `VerifyFile` flow (Oxygene run branch)

```mermaid
flowchart TD
    B[OxygeneStep csOk] --> P[PinRuntimeConfig of out dir Bin/Ex.runtimeconfig.json — result ignored]
    P --> RL[RunLimited flatpak dotnet Bin/Ex.dll — unchanged]
    RL --> C[compare with expected, RemoveTree — unchanged]
```

`UT-DialectVerify-437` (real flatpak, accepted on a host whose .NET patch is higher).
