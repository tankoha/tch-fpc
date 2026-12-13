# T25 System Flow: Oxygene Runs on the Flatpak's .NET

## Flow

```
qlora_verify / qlora_eval / qlora_dataset / gen.bb
   └─ VerifyFile (oxygene)
        ├─ OxygeneStep: flatpak EBuild Ex.elements in <out>        (unchanged)
        │     EBuild uses the host's reference packs and writes
        │     <out>/Bin/Ex.runtimeconfig.json  {"version": "A.B.C"}  (host's patch)
        ├─ NEW (T25), only after a successful build that is run:
        │     framework version(s) A.B.C → A.B.0 in that file
        │     (other forms, missing or broken file: left alone)
        ├─ flatpak run --command=/app/dotnet/dotnet ... Bin/Ex.dll  (unchanged)
        │     .NET rolls forward to the flatpak's highest A.B patch
        ├─ compare the output with the expected file                (unchanged)
        └─ RemoveTree(<out>)                                         (unchanged)
   <── result line: path TAB dialect TAB class TAB outcome TAB detail
```

## Callers

| Caller | Effect of T25 |
|---|---|
| `qlora_verify` CLI (`gen/gen.bb`, ad-hoc runs) | Oxygene programs run again when the host's .NET patch is above the flatpak's |
| `qlora_eval` (T20) | the same; Oxygene evaluation numbers comparable with M5 again |
| `qlora_dataset` (T19) | the same for Oxygene records |

FPC dialects: no change at all (byte-identical result lines, with and
without `--leak-check`).

## Environment

- Host (2026-12-13): Ubuntu dotnet 10.0.16 (packages `dotnet-runtime-10.0`,
  `dotnet-targeting-pack-10.0`).
- Flatpak `com.remobjects.earth` 14.0.0.3157: `/app/dotnet` with
  `Microsoft.NETCore.App 10.0.15`, no reference packs.
- When both have the same patch (as until 2026-12-12), the rewrite changes
  nothing that matters: `A.B.0` rolls forward to the same runtime.

## Unit Tests

The UT of `DialectVerify` already builds and runs Oxygene programs in the
flatpak (UT-DialectVerify-303, -305, -416); on this host they fail since
2026-12-12 and pass again with T25. New rows test the rewrite itself on
files written by the test (no flatpak needed): a single `framework`, a
`frameworks` array, versions of other forms, a missing file, invalid JSON,
a missing key; and that other keys and values keep their meaning.

## ITa

`tests/ita/T25-run.sh` (written by the harness owner; agents run it and do
not change it):

1. checks the precondition (host's .NET patch above the flatpak's);
2. runs the T22 ITa (Oxygene files and the T19 ITa) with T25's `src/`;
3. writes M5's 159 Oxygene answers with a code block
   (`tests/ita/T25/m5files.bb`, from `work/m5/eval/`) and verifies them
   with `--dialect oxygene`: each must get M5's outcome;
4. runs the filter before T25 (commit `112f3ad`) and the new one on the
   T24 ITa files, without and with `--leak-check`: FPC lines identical; the
   new one with the option gives the planted outcomes, Oxygene included;
5. runs the T20 ITa with T25's `src/`;
6. `tests/ita/T25/check.bb` gives the cases of
   `tests/ita/cases/T25-ita.cases.md` into `work/ita/T25/summary.tsv`.
