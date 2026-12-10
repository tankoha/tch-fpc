# UT cases — program `qlora_verify` (T06c)

Program under test: `src/qlora_verify.pas` — thin CLI wrapper. It reads
`QLORA_FPC` / `QLORA_FPC_UNLEASHED` / `HOME`, builds the `TEnvRec` with
`ReadEnvRec`, passes its raw command line (zero-based `AArgs`) to
`DialectVerify.VerifyMain` with work root `work/verify`, prints the result
lines and exits with `VerifyMain`'s code (0 all good / 1 some not / 2 usage).

The test compiles the program with the system `fpc` into a scratch dir and
runs it with the project root as the working directory.

| Case ID | Target | Description | Input | Expected |
|---|---|---|---|---|
| UT-qlora_verify-001 | [廃止] replaced by UT-qlora_verify-004 (usage line gained `[--leak-check]`, T24) Program | `--help` forwards to `VerifyMain`, prints the usage line once, exit 0 | no env (default compilers); args `--help` | stdout = `usage: qlora_verify [--dialect D] [--timeout SECONDS] PATH...` + LF; exit code 0 |
| UT-qlora_verify-002 | [廃止] replaced by UT-qlora_verify-005 (usage line gained `[--leak-check]`, T24) Program | no arguments → usage error (the `if not VerifyMain` branch of the program body), exit 2 | no env; args (none) | stdout = same usage line + LF; exit code 2 |
| UT-qlora_verify-003 | Program | real run: one `objfpc` example with `.expected` is compiled by the real `fpc` into `work/verify/<n>` and run inside it; result line and exit code per the facts file | sample `s.pas` (`{$mode objfpc}`, prints `Hello`), `s.expected` (`Hello`); `QLORA_FPC` = absolute `fpc` path (via `sh -c` env form; the unit's `IsPathUsable` needs an existing file); args `--dialect objfpc` + sample path | one stdout line `<path>\tobjfpc\tcompiled-run\taccepted\t` (path = the argument given); exit code 0 |
| UT-qlora_verify-004 | Program | T24: `--help` prints the new usage line once, exit 0 (replaces 001) | no env; args `--help` | stdout = `usage: qlora_verify [--dialect D] [--timeout SECONDS] [--leak-check] PATH...` + LF; exit code 0 |
| UT-qlora_verify-005 | Program | T24: no arguments → the new usage line, exit 2 (replaces 002) | no env; args (none) | stdout = same new usage line + LF; exit code 2 |
| UT-qlora_verify-006 | Program | T24: real run with the option: an `objfpc` sample that leaks one object is built with `-gh` and rejected `leak`; the freeing sample is accepted; `--leak-check` given twice is the same as once; without the option the leaking sample is `accepted` | `l.pas` (`TObject.Create`, never freed, prints `ok`), `f.pas` (the same with `Free`), each with `.expected` `ok`; `QLORA_FPC` = absolute `fpc` path; args `--dialect objfpc --leak-check l.pas`; `--leak-check f.pas`; `--leak-check --leak-check f.pas`; `l.pas` | `<path>\tobjfpc\tcompiled-run\tleak\t1`, exit 1; `...accepted\t`, exit 0; the same, exit 0; `...accepted\t`, exit 0 |
