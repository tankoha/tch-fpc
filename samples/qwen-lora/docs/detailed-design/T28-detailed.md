# T28 Detailed Design: The Tokenizer Check (`qlora_tokenize --check`)

External design: `docs/external-design/T28-external.md`. System flow:
`docs/system-flow/T28-system.md`. Program flow:
`docs/program-flow/T28-TokenizeCheck-flow.md`. Everything is in
`src/TokenizeCli.pas`; `src/qlora_tokenize.pas` only forwards (no change).

## 1) Module structure

- **Unit `TokenizeCli`** gets the `--check` mode: the public
  `RunTokenizeCLI` dispatches to the private `RunCheck`; the helpers below
  are private to the unit's implementation section.
- `QwenTokenizer`, `GgufFile`: unchanged (`TQwenTokenizer.Encode`, `ETokenizerError`).
- The T05 modes keep their code; only the usage errors add the second usage line.

## 2) Function specifications

### `RunTokenizeCLI(AArgs, AOut, AErr): Integer` (changed)
- **Algorithm**:
  1. `AArgs[0] = '--check'`: if `Length(AArgs) < 4`, or an argument `I >= 1`
     is not empty and starts with `-`: add `K_USAGE` and `K_USAGE2` to `AErr`,
     return 2. Else return `RunCheck(AArgs, AOut, AErr)`.
  2. Otherwise the T05 code, unchanged, except that each usage error adds
     `K_USAGE` then `K_USAGE2` (the first line stays
     `Usage: qlora_tokenize [--jsonl] MODEL FILE`). `--jsonl --check ...` and a
     `--check` that is not first fail the T05 checks (wrong count, or a `-`
     argument) and give the usage.

### `K_USAGE2`
`'       qlora_tokenize --check REF MODEL DATA...'` (seven leading spaces).

### `NextLine(var AData; var ALineNo; out ALine): Boolean`
- Cuts the next line off `AData` at LF; removes one trailing CR; counts
  `ALineNo` from 1 (blank lines included); sets the code page of `ALine` to
  UTF-8 (no conversion). False when `AData` is empty. A last line without LF
  is a line; the data `LF` alone is one blank line.

### `ParseObject(ALine; out AObj): string`
- Returns `''` and the `TJSONObject` (caller frees), or the reason:
  `not JSON (<parser message>)` (any exception of `GetJSON`) or
  `not an object` (the parsed value is freed).

### `StringOf(AObj, AKey; out AValue: UTF8String): Boolean`
- True when `AKey` exists and is a `TJSONString` (numbers, null, arrays are not).

### `IntsOf(AObj, AKey; out AValue: TInt64Array): Boolean`
- True when `AKey` is an array whose elements are all JSON numbers of type
  `ntInteger` or `ntInt64` (`1.5`, `"1"`, `null` make it false). The empty
  array is valid.

### `SameIds(A: TTokenArray; B: TInt64Array): Boolean`
- Equal length and equal elements.

### `LoadRef(APath, ARefs, var AP, AA)`
- `ReadBytes(APath)` (missing file: `EFOpenError`, the message names the path).
- For each non-blank line: `ParseObject`, then `id` (`StringOf`), `prompt`,
  `answer` (`IntsOf`), in that order; the first failing check gives the
  reason `no string "id"`, `no integer array "prompt"`, `no integer array "answer"`;
  a reason raises `ETokenizerError('REF line L: <reason>')`.
- `ARefs` is a sorted, case-sensitive `TStringList` of ids; `Objects[i]` is the
  index into `AP` / `AA` (the id's prompt and answer ids). An id already present
  is skipped: the first line counts.

### `RunCheck(AArgs, AOut, AErr): Integer`
- **Algorithm**:
  1. `LoadRef(AArgs[1])`; `TGgufFile.Open(AArgs[2])`; `TQwenTokenizer.Create`.
  2. For `I = 3 .. High(AArgs)`: `ReadBytes(AArgs[I])`; for each non-blank line:
     `ParseObject`, `id`, `prompt`, `answer` with `StringOf`; failure raises
     `ETokenizerError('<AArgs[I]> line L: <reason>')` with the reasons
     `not JSON (...)`, `not an object`, `no string "id"`, `no string "prompt"`,
     `no string "answer"`.
  3. Count the record (`N`). Id not in `ARefs`: reason `no reference`. Else
     `Encode(RawByteString(prompt))` and of `answer` against the reference
     with `SameIds`: reason `prompt`, `answer` or `prompt+answer`. Nothing
     for a match.
  4. A reason: count it (`Y` for no reference, else `X`) and add
     `FILE<TAB>ID<TAB>REASON` to `AOut` at once (`FILE` = `AArgs[I]` as given).
  5. After all files: add the summary
     `checked N records in F files: M match, X mismatch, Y no reference`
     (`F = Length(AArgs) - 3`, `M = N - X - Y`). Result 0 when `X + Y = 0`, else 1.
- **Errors**: any exception (missing file, `ETokenizerError`, tokenizer errors of
  T05 such as `invalid UTF-8 at byte K`) is caught: add `qlora_tokenize: <message>`
  to `AErr`, result 1, no summary line; lines already added to `AOut` stay.
- Cleanup (`finally`): free tokenizer, GGUF, id list.

## 3) Data structures

```pascal
type
  TInt64Array  = array of Int64;
  TInt64Matrix = array of TInt64Array;   { reference ids, by index }
```
Reference: `Refs: TStringList` (sorted, `CaseSensitive`), `RefP, RefA: TInt64Matrix`.

## 4) Processing details

| External rule | Implemented by | Notes |
|---|---|---|
| `--check` first, at least REF MODEL DATA | `RunTokenizeCLI` | fewer than 4 arguments: usage |
| another `-` argument is a usage error | `RunTokenizeCLI` loop from 1 | also `--jsonl` |
| usage text of two lines | `K_USAGE`, `K_USAGE2` | every usage error of either mode |
| blank lines skipped, lines counted from 1 | `NextLine` | CR before LF removed |
| first line of an id counts | `LoadRef` (`ARefs.Find`) | ids compared literally |
| special tokens parsed, no BOS/EOS | `TQwenTokenizer.Encode` | as in T05's JSONL mode |
| reasons | `RunCheck` step 3 | tokens compared in length and value |
| files and records in order | `RunCheck` loops | output as soon as found |
| summary, exit code | `RunCheck` step 5 | counts as the external design |
| errors with prefix, no summary | `RunCheck` `except` | lines before the error stay |

## 5) Change history

- T28: new mode `--check`; the usage text got its second line (T05's
  usage tests 006–009 and 020 now expect two lines, the first unchanged).
