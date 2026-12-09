# Detailed design — unit `LoraExport` and program `qlora_export` (T23)

Source of truth: `../external-design/T23-external.md` and
`../system-flow/T23-system.md`. This document restates and organises them;
it adds no new requirements. The CLI and the checks mirror T18
(`GgufMerge.RunMergeCLI`); the file writer is new.

## 1. Module composition

- Source files (all `{$mode objfpc}{$H+}`):
  - `src/LoraExport.pas`, unit `LoraExport` — the adapter GGUF writer
    (`WriteAdapterGguf`, with the local helpers `PutU32`, `PutU64`, `PutStr`,
    `PutKeyStr`, `PadTo`, `PutTensorInfo`, `PutFloats`, `PaddedBytes`,
    `WriteBody`) and the command line (`RunExportCLI`).
  - `src/qlora_export.pas`, the program — a copy of the form of
    `qlora_merge.pas`: forwards the command line to `RunExportCLI`, prints the
    output lines to stdout and the error lines to stderr, exits with the
    returned code.
- Units used:
  - `GgufFile` (T01): `TGgufFile` — `Open`, `FindKey`, `KV[i].StrVal`.
  - `GgufMerge` (T18): `TMergeTarget(s)`, `MergeTargets`, `LoadAdapters`
    (the target list and the CPU pairs; their error messages pass through).
  - `Lora` (T12): `TLoraSet` (`Find`, `Rank`, `Scale`), `TLoraPair`
    (`A`, `B`, `InDim`, `OutDim`, `Rank`, `Name`).
  - `Checkpoint` (T16): `TRunState`, `ReadRunState`.
  - `TrainCli` (T17): `ShaFromName` (the implementation's `uses`).
  - `Tch`: `TSingleArray`, `TTensor.ToSingleArray`.
  - `GgufWriter` (T04) is not used (it copies a source file's metadata).
- Declared in `LoraExport`: `ELoraExport = class(Exception)`.

## 2. Interface

| Routine | Parameters | Result | Errors | Precondition |
|---|---|---|---|---|
| `WriteAdapterGguf` | `AGguf: TGgufFile; const ATargets: TMergeTargets; ASet: TLoraSet; const ASha, ACkptName, AOutPath: string` | the size of the written file in bytes | `ELoraExport` (4.3 #1-#5); stream write errors (`EWriteError`) pass through after the part file is removed | `AGguf` open; `ASet` holds one pair per target |
| `RunExportCLI` | `const AArgs: array of string; AOut, AErr: TStrings` (caller-owned) | the exit code (0 done, 1 error, 2 usage) | none (all errors caught) | none |

`TTensor` is a managed record: never freed here. `TLoraSet` and `TGgufFile`
are created and freed in `try ... finally` in `RunExportCLI`; `TLoraSet`
first.

## 3. Data structures and file layout

`WriteBody` writes, in this order, to the part file (all integers little
endian, as the host; `Alignment = 32`):

| Part | Content |
|---|---|
| header | magic `$46554747` u32, version 3 u32, tensor count u64 (`2 × targets`), kv count u64 (6) |
| kv 1-3 | key (u64 length + bytes), type u32 = 8, value (u64 length + bytes): `general.architecture` (the base's), `general.type` = `adapter`, `adapter.type` = `lora` |
| kv 4 | `adapter.lora.alpha`, type u32 = 6, `Single(ASet.Scale × ASet.Rank)` |
| kv 5-6 | `qlora.base_sha256` = `ASha`, `qlora.checkpoint` = `ACkptName` (type 8) |
| directory | per target, `lora_a` then `lora_b`: name (u64 length + bytes, `<target>.weight.lora_a` / `.lora_b`), n_dims u32 = 2, dims u64 ×2, type u32 = 0 (F32), offset u64 |
| pad | zero bytes to the next multiple of 32 (data start) |
| data | per target: A floats, pad to 32, B floats, pad to 32 |

- `lora_a`: dims `[InDim, Rank]`; data = the pair's A (torch `[Rank, InDim]`),
  row-major as `ToSingleArray` gives it.
- `lora_b`: dims `[Rank, OutDim]`; data = the pair's B (torch `[OutDim, Rank]`),
  row-major.
- Offsets are relative to the data start; offset of a tensor = the sum of the
  padded sizes (`PaddedBytes(n) = (4 n + 31) div 32 × 32`) of the tensors
  before it. The pad bytes are zero. The file ends after the last pad.
- The directory is computed from the pairs' dimensions (`P.InDim`, `P.Rank`,
  `P.OutDim`), the same values the validation (4.2) compared with the targets.

## 4. Processing detail

### 4.1 Helpers (local)

- `PutU32(S, V)`, `PutU64(S, V)`: `S.WriteBuffer` of the value.
- `PutStr(S, V)`: `PutU64(Length(V))`, then the bytes when not empty.
- `PutKeyStr(S, K, V)`: `PutStr(K)`, `PutU32(8)`, `PutStr(V)`.
- `PadTo(S)`: writes `(32 - Position mod 32) mod 32` zero bytes.
- `PutTensorInfo(S, Name, D0, D1, Off)`: name, 2, D0, D1, type 0, Off.
- `PutFloats(S, A)`: `WriteBuffer(A[0], 4 Length(A))`.
- `PaddedBytes(n)`: the size of n floats rounded up to 32.

### 4.2 `WriteBody(AGguf, ATargets, ASet, ASha, ACkptName, S)` (local)

1. `Arch := AGguf.KV[AGguf.FindKey('general.architecture')].StrVal` (the
   caller has checked the key exists); `Alpha := Single(ASet.Scale × ASet.Rank)`.
2. Header, the six keys (4.1 order, 3).
3. Directory: for each target in order, `P := ASet.Find(name)`; `lora_a`
   entry with dims `[P.InDim, P.Rank]` at the running offset, add
   `PaddedBytes(P.Rank × P.InDim)`; `lora_b` entry with dims
   `[P.Rank, P.OutDim]`, add `PaddedBytes(P.Rank × P.OutDim)`.
4. `PadTo`; then for each target in order: `PutFloats(P.A.ToSingleArray)`,
   `PadTo`, `PutFloats(P.B.ToSingleArray)`, `PadTo`.

### 4.3 `WriteAdapterGguf`

1. No key `general.architecture` in `AGguf`: raise `ELoraExport` #1.
2. For each target in order: `P := ASet.Find(Name)`; `nil`: raise #2;
   `P.InDim <> InDim` or `P.OutDim <> OutDim`: raise #3. All checks come
   before any file is created.
3. `Part := AOutPath + '.part'`; `TFileStream.Create(Part, fmCreate)`; when it
   raises, raise `ELoraExport` #4.
4. `WriteBody(..., F)`; `Result := F.Size`; mark done. `finally`: free the
   stream; when not done (an exception passes), delete the part file.
5. `RenameFile(Part, AOutPath)` (rename(2), replaces an existing file); when
   it fails: delete the part file, raise #5.

Messages (exact):

| # | Condition | Text | Class |
|---|---|---|---|
| 1 | base without the key | `the base has no general.architecture` | `ELoraExport` |
| 2 | target without a pair | `no adapter <name>` | `ELoraExport` |
| 3 | pair dims differ | `<name>: adapter <in> -> <out>, tensor <in> -> <out>` | `ELoraExport` |
| 4 | part file not created | `cannot create file <out>.part` | `ELoraExport` |
| 5 | rename fails | `cannot rename <out>.part to <out>` | `ELoraExport` |

### 4.4 `RunExportCLI`

Identical to `RunMergeCLI` (T18 4.5) up to the sha check: the options
(`--base-sha256 H`, literal; any other argument longer than one character
starting with `-` is `unknown option <arg>`, exit 2), exactly 3 positionals
(`expected BASE CKPT OUT, got <n> arguments`, exit 2), base exists
(`no model file <base>`), output differs from the base after
`ExpandFileName` (`the output must not be the base model`), `Sha` from the
option or `ShaFromName(BASE)`. Then, inside `try`:

1. `St := ReadRunState(CKPT)` (its error: `not a checkpoint: <ckpt>`).
2. Both `St.BaseSha256` and `Sha` known and different: error
   `the base model differs from the checkpoint's: <ckpt>`, exit 1.
3. `G := TGgufFile.Open(BASE)`; `T := MergeTargets(G)`;
   `S := LoadAdapters(T, CKPT, St)`.
4. `Bytes := WriteAdapterGguf(G, T, S, Sha, ExtractFileName(ExcludeTrailingPathDelimiter(CKPT)), OUT)`.
5. `AOut` gets `exported <n> adapters (<2n> tensors, <Bytes> bytes) to <OUT>`
   with `n = Length(T)`; exit 0.

Every exception: `AErr.Add(E.Message)`, exit 1. `finally`: `S.Free`, `G.Free`.
`Sha` recorded in the file is the one the check used ('' when none known).

## 5. Decisions

- Validation before creating the part file keeps a missing adapter or a
  mismatch from leaving any file.
- The checkpoint name drops a trailing path delimiter (`ckpt-x/` -> `ckpt-x`).
- `alpha` is computed in Double and stored as float32; for rank 16 and scale
  2 it is exactly 32.
- The argument parsing is mirrored, not shared: `GgufMerge` does not export it
  and is not changed.
