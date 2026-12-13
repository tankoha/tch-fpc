# Detailed design — Oxygene runs on the flatpak's .NET (T25)

Based on `docs/external-design/T25-external.md` and `docs/system-flow/T25-system.md`. The
unit is `DialectVerify` (T06, T22, T24: `T06-detailed.md`, `T22-detailed.md`,
`T24-detailed.md`). The program flow is `docs/program-flow/T25-pin-flow.md`.

After a successful Oxygene build and before the run of `Bin/Ex.dll`, the framework version
that EBuild wrote into `<out>/Bin/Ex.runtimeconfig.json` is changed from `A.B.C` to `A.B.0`,
so the flatpak's .NET (an older patch than the host's reference packs) starts the program.
Nothing else changes: FPC dialects, result lines, outcomes, exit codes, the run command.

## 1. Module structure

| Source file | T25 change |
|---|---|
| `src/DialectVerify.pas` | New exported functions `PinPatchVersion` and `PinRuntimeConfig`; new private function `PinFrameworkNode`, `AllDigits`; `fpjson` and `jsonparser` added to the implementation `uses`; one call in the Oxygene run branch of `VerifyFile` |
| all other `src/` files | unchanged |

## 2. Function specifications

### 2.1 `function PinPatchVersion(const AVersion: string): string`

Text only. When `AVersion` is exactly three non-empty strings of the characters `0`..`9`
joined by two dots (`A.B.C`), the result is `A.B.0` (A and B copied as written, no number
parsing, so there is no overflow and leading zeros stay). Every other text (`10.0`,
`10.0.0-rc.1`, ` 10.0.16`, `10.0.16 `, `1.2.3.4`, `+1.0.0`, `$A.0.0`, `1..3`, `''`) is
returned unchanged. No exceptions.

### 2.2 `function PinRuntimeConfig(const APath: string): Boolean`

Rewrites the file `APath`. Returns `True` only when the file was changed and written back.

1. `ReadTextFile` fails (file missing or unreadable) → `False`.
2. `GetJSON` of the text raises (not valid JSON, empty) → `False`, file untouched.
3. The root must be an object with an object `runtimeOptions`; otherwise `False`.
4. `runtimeOptions.framework` (an object) is handled by `PinFrameworkNode`;
   `runtimeOptions.frameworks` (an array) hands each element to `PinFrameworkNode`
   (non-objects are skipped). A missing key, or a key of another JSON type, is skipped.
5. If no node changed → `False`, file untouched (no rewrite, so the bytes stay identical).
6. Otherwise the document is written back with `FormatJSON` (another layout, same meaning;
   names, `tfm`, other keys and values are kept). A write error (for example a read-only
   file) is caught → `False`; the run goes on as before T25.
7. The parsed document is freed in every path.

### 2.3 `function PinFrameworkNode(AObj: TJSONData): Boolean` (private)

`True` when it changed the node. `nil` or a non-object → `False`. The key `version` must exist
and be a JSON string; its text goes through `PinPatchVersion`; when the result differs the string
is replaced and `True` is returned.

### 2.4 `function AllDigits(const S: string): Boolean` (private)

`True` for a non-empty string of `0`..`9` only.

### 2.5 `VerifyFile` change

In the Oxygene run branch, immediately before `RunLimited(... 'Bin/Ex.dll' ...)`:
`PinRuntimeConfig(W + '/Bin/Ex.runtimeconfig.json')`, result ignored (**Why:** no new outcome or
detail; the run reports a real failure as `run-error` as before). This line is reached only
after `OxygeneStep` returned `csOk`. The FPC branch is not touched.

## 3. Data structures

No new type or constant. The file looks like
`{"runtimeOptions":{"tfm":"net10.0","framework":{"name":"Microsoft.NETCore.App","version":"10.0.16"}}}`
or has `frameworks: [{name, version}, ...]`.

## 4. Processing: external design rules to code

| External design rule | Where |
|---|---|
| `version` of `framework` (object) and of each `frameworks` element, `A.B.C` → `A.B.0` | 2.2 step 4, 2.3, 2.1 |
| Other forms (`10.0`, `10.0.0-rc.1`, a number): left alone | 2.1 (unchanged text), 2.3 (non-string skipped), 2.2 step 5 |
| Missing key, missing file, invalid JSON: file left alone, no new outcome | 2.2 steps 1–3, 5; 2.5 ignores the result |
| Another layout allowed, meaning kept | 2.2 step 6 |
| Only after a successful build, before the run | 2.5 |
| FPC dialects byte-identical | 2.5: no change in the FPC branch |
| Run command, directory, time limit, work directory deletion unchanged | 2.5: one added statement |

## 5. Change history

| Date | Change | Reason |
|---|---|---|
| 2026-12-13 | First version (T25) | host .NET 10.0.16 vs flatpak 10.0.15: every Oxygene run ended in `run-error` 150 |
