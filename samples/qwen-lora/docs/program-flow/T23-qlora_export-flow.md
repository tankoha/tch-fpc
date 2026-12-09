# Program flow — `qlora_export` (T23)

Flowcharts per function, from
[`../detailed-design/T23-detailed.md`](../detailed-design/T23-detailed.md).
Every branch is drawn out: they are the ground for the UT cases and the
coverage gate. Message texts are the exact ones of the detailed design (4.3).

## Unit `LoraExport`

### `PutU32`, `PutU64`, `PutStr`, `PutKeyStr`, `PutFloats`, `PutTensorInfo` (local)

```mermaid
flowchart TD
  A([PutU32 / PutU64]) --> B["S.WriteBuffer(V, 4 or 8)"] --> Z([return])
  C([PutStr]) --> D["PutU64(S, Length(V))"]
  D --> E{"Length(V) > 0"}
  E -- yes --> F["S.WriteBuffer(V[1], Length(V))"] --> Z2([return])
  E -- no --> Z2
  G([PutKeyStr]) --> H["PutStr(key); PutU32(8); PutStr(value)"] --> Z3([return])
  I([PutTensorInfo]) --> J["PutStr(name); PutU32(2); PutU64(D0); PutU64(D1);<br/>PutU32(0 = F32); PutU64(offset)"] --> Z4([return])
  K([PutFloats]) --> L["S.WriteBuffer(A[0], 4 * Length(A))"] --> Z5([return])
```

### `PadTo(S)` and `PaddedBytes(n)` (local)

```mermaid
flowchart TD
  A([PadTo]) --> B["Z := 32 zero bytes<br/>N := (32 - S.Position mod 32) mod 32"]
  B --> C{"N > 0"}
  C -- yes --> D["S.WriteBuffer(Z, N)"] --> Z1([return])
  C -- no --> Z1
  E([PaddedBytes n]) --> F["return (4 n + 31) div 32 * 32"]
```

### `WriteBody(AGguf, ATargets, ASet, ASha, ACkptName, S)` (local)

```mermaid
flowchart TD
  A([enter]) --> B["Arch := AGguf.KV[FindKey('general.architecture')].StrVal<br/>Alpha := Single(ASet.Scale * ASet.Rank)"]
  B --> C["header: magic, 3, 2 * Length(ATargets), 6"]
  C --> D["keys: general.architecture, general.type = adapter, adapter.type = lora,<br/>adapter.lora.alpha (type 6, Alpha), qlora.base_sha256, qlora.checkpoint"]
  D --> E["Off := 0; I := 0"]
  E --> F{"I <= High(ATargets)"}
  F -- yes --> G["P := ASet.Find(name)<br/>PutTensorInfo(name.weight.lora_a, P.InDim, P.Rank, Off); Off += PaddedBytes(Rank*InDim)<br/>PutTensorInfo(name.weight.lora_b, P.Rank, P.OutDim, Off); Off += PaddedBytes(Rank*OutDim)"]
  G --> H["I := I + 1"] --> F
  F -- no --> I2["PadTo(S): the data start"]
  I2 --> J["I := 0"]
  J --> K{"I <= High(ATargets)"}
  K -- yes --> L["P := ASet.Find(name)<br/>PutFloats(P.A.ToSingleArray); PadTo<br/>PutFloats(P.B.ToSingleArray); PadTo"]
  L --> M["I := I + 1"] --> K
  K -- no --> Z([return])
```

### `WriteAdapterGguf(AGguf, ATargets, ASet, ASha, ACkptName, AOutPath)`

```mermaid
flowchart TD
  A([enter]) --> B{"AGguf.FindKey('general.architecture') < 0"}
  B -- yes --> B1[("raise ELoraExport #1:<br/>the base has no general.architecture")]
  B -- no --> C["I := 0"]
  C --> D{"I <= High(ATargets)"}
  D -- no --> H["Part := AOutPath + '.part'"]
  D -- yes --> E["P := ASet.Find(ATargets[I].Name)"]
  E --> F{"P = nil"}
  F -- yes --> F1[("raise ELoraExport #2:<br/>no adapter &lt;name&gt;")]
  F -- no --> G{"P.InDim <> InDim or P.OutDim <> OutDim"}
  G -- yes --> G1[("raise ELoraExport #3:<br/>&lt;name&gt;: adapter &lt;in&gt; -> &lt;out&gt;, tensor &lt;in&gt; -> &lt;out&gt;")]
  G -- no --> G2["I := I + 1"] --> D
  H --> J["F := TFileStream.Create(Part, fmCreate)"]
  J -. "raises" .-> J1[("raise ELoraExport #4:<br/>cannot create file &lt;Part&gt;")]
  J --> K["Done := False; WriteBody(..., F)<br/>Result := F.Size; Done := True"]
  K --> L["finally: F.Free"]
  K -. "exception (e.g. EWriteError)" .-> L
  L --> M{"Done"}
  M -- no --> M1["DeleteFile(Part)<br/>the exception goes on"]
  M -- yes --> N{"RenameFile(Part, AOutPath)"}
  N -- "no" --> N1["DeleteFile(Part)"]
  N1 --> N2[("raise ELoraExport #5:<br/>cannot rename &lt;Part&gt; to &lt;AOutPath&gt;")]
  N -- "yes (replaces an existing file)" --> Z([return Result])
```

### `RunExportCLI(AArgs, AOut, AErr)`

The usage errors have the message alone on `AErr`; runtime errors the
message alone and return 1; the success line goes to `AOut` and returns 0.
The parsing and the first checks are those of `RunMergeCLI`.

```mermaid
flowchart TD
  A([enter]) --> B["Args := nil; Sha := ''; I := 0"]
  B --> C{"I <= High(AArgs)"}
  C -- no --> H0{"Length(Args) <> 3"}
  C -- yes --> D["A := AArgs[I]"]
  D --> E{"A = '--base-sha256'"}
  E -- yes --> E2{"I = High(AArgs)"}
  E2 -- yes --> E3["AErr.Add('--base-sha256: value missing')"] --> E4([exit 2])
  E2 -- no --> E5["Sha := AArgs[I + 1]; I := I + 2"] --> C
  E -- no --> F{"(Length(A) > 1) and (A[1] = '-')"}
  F -- yes --> F1["AErr.Add('unknown option ' + A)"] --> F2([exit 2])
  F -- no --> G2["append A to Args; I := I + 1"] --> C
  H0 -- yes --> H1["AErr.Add('expected BASE CKPT OUT, got n arguments')"] --> H3([exit 2])
  H0 -- no --> I1["Result := 1"]
  I1 --> J{"FileExists(Args[0])"}
  J -- no --> J1["AErr.Add('no model file ' + Args[0])"] --> J2([exit 1])
  J -- yes --> K{"ExpandFileName(Args[2]) = ExpandFileName(Args[0])"}
  K -- yes --> K1["AErr.Add('the output must not be the base model')"] --> K2([exit 1])
  K -- no --> L2{"Sha = ''"}
  L2 -- yes --> L3["Sha := ShaFromName(Args[0])"] --> M0
  L2 -- no --> M0["G := nil; S := nil"]
  M0 --> M1["St := ReadRunState(Args[1])<br/>its error: not a checkpoint: &lt;ckpt&gt;"]
  M1 --> N1{"(St.BaseSha256 <> '') and (Sha <> '') and (St.BaseSha256 <> Sha)"}
  N1 -- yes --> N2["AErr.Add('the base model differs from the checkpoint''s: ' + Args[1])"] --> N3([exit 1])
  N1 -- no --> O1["G := TGgufFile.Open(Args[0])"]
  O1 --> O2["T := MergeTargets(G); S := LoadAdapters(T, Args[1], St)"]
  O2 --> O3["Bytes := WriteAdapterGguf(G, T, S, Sha,<br/>ExtractFileName(ExcludeTrailingPathDelimiter(Args[1])), Args[2])"]
  O3 --> O4["AOut.Add('exported n adapters (2n tensors, Bytes bytes) to Args[2]')"]
  O4 --> O5([Result := 0])
  M1 -. "any raise" .-> P1["except on E: Exception: AErr.Add(E.Message)"]
  O1 -. "any raise" .-> P1
  O2 -. "any raise" .-> P1
  O3 -. "any raise" .-> P1
  O5 --> P2
  P1 --> P2["finally: S.Free; G.Free"]
```

## Program `qlora_export`

```mermaid
flowchart TD
  A([start]) --> B["take the command line"]
  B --> C["Code := RunExportCLI(AArgs, AOut, AErr)"]
  C --> D["print the lines of AOut to stdout"]
  D --> E["print the lines of AErr to stderr"]
  E --> F([exit with Code; 0 done, 1 error, 2 usage])
```
