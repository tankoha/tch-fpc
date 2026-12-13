# T25 External Design: Oxygene Runs on the Flatpak's .NET Whatever the Host's Patch

## Purpose

The filter (`qlora_verify`, unit `DialectVerify`) builds an Oxygene program
with EBuild in the Elements flatpak (`com.remobjects.earth`) and runs
`Bin/Ex.dll` with the flatpak's own `dotnet` (T22). Since 2026-12-12 every
Oxygene program that builds ends in `run-error` 150, correct ones included.

Cause (measured by the harness owner, 2026-12-13): the flatpak has no .NET
reference packs of its own. EBuild builds against the host's
(`/run/host/usr/lib/dotnet/packs`; the flatpak has `host` file access) and
writes the host's patch version into `Bin/Ex.runtimeconfig.json`. The
host's dotnet went 10.0.15 → 10.0.16 on 2026-12-12 06:29 (Ubuntu update);
the flatpak's runtime is still 10.0.15 (`dotnet --list-runtimes` in the
flatpak). The .NET host never rolls back to a lower patch, so the program
does not start ("You must install or update .NET", exit 150). M5's numbers
(2026-12-09) were judged before the update and stand.

Every caller is affected: `qlora_eval` (evaluation), `qlora_dataset` and
`gen/gen.bb` (data set building), so the fix belongs in the unit.

User decision (2026-12-13): a lasting fix in the filter ("Oxygene の判定の
恒久対策をお願い"); the one-off rejudge of the v1.2 evaluation
(`work/v12/m5/oxy/rejudge.bb`, run with the host's `dotnet`) was a
stop-gap.

## Behaviour

After a successful Oxygene build (EBuild exit 0, `Bin/Ex.dll` present) and
before the run, the filter rewrites the framework version that the build
wrote into `<out>/Bin/Ex.runtimeconfig.json`:

- Every `version` of `runtimeOptions.framework` (an object) and of each
  element of `runtimeOptions.frameworks` (an array of objects) that is a
  string of three decimal numbers `A.B.C` becomes `A.B.0`.
- Nothing else in the file changes in meaning (names, `tfm`, other keys
  and values); the file may be written back in another layout (white
  space, key order), which .NET does not care about.
- A version of another form (`10.0`, `10.0.0-rc.1`, a number), a missing
  key, a file that is missing or not valid JSON: the file is left as it
  is and the run goes on as before T25. No new outcome, no new detail.

**Why `A.B.0`:** .NET's default roll-forward picks the highest installed
patch of the requested major and minor version that is not lower than the
request. `A.B.0` is not lower than any `A.B.x`, so the flatpak's runtime
starts the program whatever patch the host's packs had. A patch release
does not change the API, so the program behaves the same. A different
major or minor (host 11.0, flatpak 10.0) still fails as `run-error`: out of
scope.

**Why not the host's `dotnet`:** the generated program keeps running inside
the flatpak as before T25, with the runtime that judged M3–M5.

Measured by the harness owner (2026-12-13): an M5 answer that ended in
`run-error` 150 prints its expected output with the flatpak's `dotnet`
once the file says `10.0.0`; `dotnet exec --fx-version 10.0.15` works too
but needs the flatpak's version; `DOTNET_ROLL_FORWARD` does not help (it
never rolls back).

## Unchanged

- The command line, options, result line format, outcomes, details and
  exit codes; the EBuild project (`K_OXY_PROJECT`); the run command
  (`flatpak run --command=/app/dotnet/dotnet com.remobjects.earth
  Bin/Ex.dll`), its directory and time limit; the deletion of the Oxygene
  work directory.
- The FPC dialects (objfpc, fpc-delphi, unleashed, delphi), with and
  without `--leak-check`: byte-identical result lines.
- Pitfall samples (`expect-error:`) are not run, as before.

## Out of Scope

- A host whose .NET major or minor differs from the flatpak's.
- Re-judging older evaluations: M5's stand; the v1.2 evaluation was
  rejudged once (local session 19).

## Acceptance

The ITa of T25 (`tests/ita/cases/T25-ita.cases.md`,
`tests/ita/T25-run.sh`), run on this host while the host's .NET patch is
higher than the flatpak's: the Oxygene ITa files of T22 and T24 give their
planted outcomes; 125 Oxygene answers of M5 (2396, every one that M5 ran)
get M5's outcomes; the FPC files give result lines identical to the filter
before T25 with and without `--leak-check`; the T19, T20 and T24 ITa pass
with T25's `src/`; the UT gate passes.
