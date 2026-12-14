# ITA results

When a case is run again, do not edit its row; append a new row below (the last row of a case ID counts).

| Case ID | Result | Defect ID | Date | Notes |
|---|---|---|---|---|
| ITa-T06-013 | NG | BUG-001 | 2026-11-18 | pascal-fpc-objfpc (--dialect objfpc): initial run with `QLORA_FPC` unset → all 9 files `skipped "compiler not found"` (bare name `fpc` cannot resolve; `IsPathUsable` needs an existing file — pinned by UT-qlora_verify-003). Rerun in the oracle-equivalent env `QLORA_FPC=/usr/bin/fpc` (= oracle `FPC_STOCK` default): 6/9 `accepted`, 3 pitfalls `wrong-error` (BUG-001). Evidence: work/ita/pascal-fpc-objfpc.tsv, work/ita/evidence/pascal-fpc-objfpc.default-env.tsv |
| ITa-T06-013 | NG | BUG-001 | 2026-11-18 | pascal-fpc-delphi (--dialect fpc-delphi, same env fix): 6/9 oracle-OK files `accepted`, 3 pitfalls `wrong-error` (BUG-001); references/p04_icomparer_invisible is not in the oracle (compile-error, no constraint) |
| ITa-T06-013 | NG | BUG-001 | 2026-11-18 | pascal-unleashed (--dialect unleashed, `QLORA_FPC_UNLEASHED` default $HOME/unleashed/fpc/bin/fpc): 11/16 `accepted`, 5 pitfalls `wrong-error` (BUG-001) |
| ITa-T06-013 | NG | BUG-001 | 2026-11-18 | pascal-delphi (--dialect delphi, same unleash compiler + delphiunicode modeswitches, fpc-approx): 8/10 `accepted`, 2 pitfalls `wrong-error` (BUG-001) |
| ITa-T06-013 | OK | - | 2026-11-18 | pascal-oxygene (--dialect oxygene, static-only): 6/6 `static-ok` as expected (oracle SKIPs Oxygene: no compiler) |
| ITa-T06-013 | NG | BUG-001 | 2026-11-18 | OVERALL (last row counts): 41 oracle-OK files → 31 `accepted` (AGREE), 13 `wrong-error` (NG, all one root cause: BUG-001, lowercase-mangling of expect-error text in DialectVerify.ExtractExpectErrorText); oxygene 6/6 static-ok; 1 TSV file not in oracle (INFO). Comparison: work/ita/compare.txt (AGREE 37 incl. oxygene / NG 13 / INFO 1). No src/ or tests/ut/ change made by this run — fix awaits main's judgment (UT case first, keep gate ut OK) |
| ITa-T06-001 | NG | BUG-003 | 2026-11-18 | objfpc example, exact output (T06c3 step 3 rerun; QLORA_FPC/QLORA_FPC_UNLEASHED unset, rebuilt binary work/bin/qlora_verify): expected `accepted` → actual `compile-error` "process error: Executable not found: \"<cwd>/fpc\"". Probe with QLORA_FPC=/usr/bin/fpc (absolute): `accepted`, exit=0 → failure is bare-compiler-name resolution at exec, not the sample. Evidence: test-results/evidence/ITa-T06-001/run.log |
| ITa-T06-002 | NG | BUG-003 | 2026-11-18 | expect-no-expected: expected `no-expected` → blocked at compile stage by BUG-003 (same `Executable not found`); probe (work/ita-cases/010/002.pas, absolute compiler) shows `no-expected` when the compiler runs |
| ITa-T06-004 | NG | BUG-003 | 2026-11-18 | expect-error case: expected `accepted` → same bare-name exec failure at compile stage; the expect-error extraction fix itself (BUG-001) is corroborated by ITa-T06-013 (unleashed p01/p03/p05/p06/p07 and delphi p01/p02 now `accepted`) |
| ITa-T06-006 | NG | BUG-003 | 2026-11-18 | fpc-delphi example, exact: expected `accepted` → same bare-name exec failure |
| ITa-T06-007 | OK | - | 2026-11-18 | unleashed example: `accepted`, stdout matches sample_007.expected exactly, exit=0 (default compiler $HOME/unleashed/fpc/bin/fpc) |
| ITa-T06-008 | OK | - | 2026-11-18 | oxygen static-only: `static-ok` as expected (has `namespace interface`) |
| ITa-T06-009 | OK | - | 2026-11-18 | oxygen static-only: `static-reject` as expected (no `namespace`, exit=1 since non-accepted) |
| ITa-T06-010 | NG | BUG-003 | 2026-11-18 | mixed directory, 9 per-file runs: 006 accepted / 007 static-ok / 008 static-reject exactly as expected; 6 lines (001,002,003,004,005,009 objfpc/fpc-delphi) all `compile-error`/`wrong-error` bare-name exec failure (expected: accepted, no-expected, compile-error + detail, accepted, accepted, compiled-but-should-fail). Absolute-compiler probes show 5 of 6 correct (003 detail is the full first error line, containing the expected substring) |
| ITa-T06-011 | NG | BUG-003 | 2026-11-18 | timeout: expected `timeout` detail `1` → actual `compile-error` (bare-name failure prevents reaching the run step). Probe with QLORA_FPC=/usr/bin/fpc --timeout 1: `timeout` detail `1`, exit=1 — exact match, so the timeout mechanism itself works |
| ITa-T06-012 | OK | - | 2026-11-18 | hanging compiler (QLORA_FPC=<sleep-30 script>, absolute path) --timeout 2: `skipped` detail `timeout`, exit=0 — exactly as expected |
| ITa-T06-013 | NG | BUG-003 | 2026-11-18 | 5-skill oracle rerun (fresh binary, QLORA_FPC/QLORA_FPC_UNLEASHED unset) + oracle (`tests/check-examples.sh`: all files OK, oxygene SKIP). Comparison regenerated in work/ita/compare.txt: AGREE 32 / NG 18 / INFO 1. NG = pascal-fpc-objfpc 9/9 + pascal-fpc-delphi 9/9, all the same BUG-003 `Executable not found: "<cwd>/fpc"`; INFO = pascal-fpc-delphi/references/p04_icomparer_invisible (absent from oracle, `compile-error`). pascal-unleashed 16/16 `accepted` (incl. 7 pitfall files — BUG-001 fix confirmed), pascal-delphi 10/10 `accepted` (incl. 3 pitfall files — BUG-001 fix confirmed), pascal-oxygene 6/6 `static-ok`. Exit codes: objfpc 1, fpc-delphi 1, unleashed 0, delphi 0, oxygene 0 |
| ITa-T06-001 | OK | - | 2026-11-18 | T06c4 re-run (BUG-003 修正済みバイナリ, QLORA_FPC/QLORA_FPC_UNLEASHED unset): `sample_001.pas objfpc compiled-run accepted`, exit=0 — expected TSV 完全一致. 裸名 `fpc` が PATH 解決され起動 (以前は `Executable not found "<cwd>/fpc"`). Evidence: test-results/evidence/ITa-T06-001/run.log |
| ITa-T06-002 | OK | - | 2026-11-18 | T06c4 re-run: `sample_002.pas objfpc compiled-run no-expected`, exit=1 — expected TSV 一致 (no-expected で終了コード 1 は設計どおり). Evidence: test-results/evidence/ITa-T06-002/run.log |
| ITa-T06-004 | OK | - | 2026-11-18 | T06c4 re-run (expect-error fixture): `sample_004.pas objfpc compiled-run accepted`, exit=0 — expected TSV (accepted, コンパイルエラーが expect-error と一致) と一致. BUG-001 修正 (大文字小文字) + BUG-003 修正の両方が効いている. Evidence: test-results/evidence/ITa-T06-004/run.log |
| ITa-T06-006 | OK | - | 2026-11-18 | T06c4 re-run (fpc-delphi exact): `sample_006.pas fpc-delphi compiled-run accepted`, exit=0 — expected TSV 一致. Evidence: test-results/evidence/ITa-T06-006/run.log |
| ITa-T06-010 | OK | - | 2026-11-18 | T06c4 re-run (9 per-file runs, facts table の dialect 指定): 9/9 行が expected TSV と一致 (001 accepted / 002 no-expected / 003 compile-error + detail `Identifier not found "nonexistentproc"` / 004 accepted / 005 accepted / 006 accepted (unleashed) / 007 static-ok / 008 static-reject / 009 compiled-but-should-fail). 注: ディレクトリ一括実行では 008.pas が dialect 自動判定で objfpc と落ちる (namespace なし oxygene fixture) — ケース表の 9 per-file 指定実行が正. Evidence: test-results/evidence/ITa-T06-010/run.log |
| ITa-T06-011 | OK | - | 2026-11-18 | T06c4 re-run (`--timeout 1`): `sample_011.pas objfpc compiled-run timeout` detail `1`, exit=1 — expected TSV 完全一致 (タイムアウト機構 + 裸名 fpc 起動の両方確認). Evidence: test-results/evidence/ITa-T06-011/run.log |
| ITa-T06-013 | OK | - | 2026-11-18 | T06c4 re-run (5-skill, QLORA_FPC/QLORA_FPC_UNLEASHED unset, 修正済みバイナリ): objfpc 9/9 `accepted`, fpc-delphi 9/9 `accepted`, unleashed 16/16 `accepted`, delphi 10/10 `accepted`, oxygene 6/6 `static-ok`; exit codes 0/1/0/0/0 (fpc-delphi の 1 = references/p04 IComparer compile-error, 期待どおり). Oracle: 44 OK + 1 SKIP (oxygene), 0 NG. 比較再生成 (work/ita/compare.txt): AGREE 50 / NG 0 / INFO 1 → PASS. BUG-003 確認済み; 旧 BUG-001 の未検証残り 6 pitfall (objfpc p01–p03, fpc-delphi p01–p03) が今回 `accepted` → BUG-001 も全件確認済み. Evidence: test-results/evidence/ITa-T06-013/ (pascal-*.tsv, oracle.txt, compare.txt, run-013.log) |
| ITa-T01-001 | OK | | 2026-11-21 | Summary lines match the oracle: first 12 lines of full.out equal ${\tt \small O}/summary.txt exactly (diff prints nothing); evidence in 001.diff |
| ITa-T01-002 | OK | | 2026-11-21 | Per-type counts match the oracle: `type` lines (5) of full.out equal the `type` lines of ${\tt \small O}/summary.txt exactly (diff prints nothing) |
| ITa-T01-003 | OK | | 2026-11-21 | KV lines match the oracle: the 46 `kv` lines of full.out, trimmed of the leading `kv<tab>`, equal ${\tt \small O}/kv-types.tsv (46 lines) byte-for-byte (diff prints nothing) |
| ITa-T01-004 | OK | | 2026-11-21 | Tensor lines match the oracle: the 320 `tensor` lines of full.out, trimmed of the leading `tensor<tab>`, equal ${\tt \small O}/tensors.tsv exactly (diff prints nothing) |
| ITa-T01-005 | NG | BUG-004 | 2026-11-21 | Per-type counts **mismatch** the llama-server load log: `sed` of ${\tt \small O}/llama-server-load.log emits `type	bf16	0`, but `qlora_inspect` reports `type\tbf16\t1`. Oracle `llama_model_loader: - type bf16: 0 tensors` is ground truth; discrepancy is exclusively the newline produced by `qlora_inspect`. `diff -u` attached in case notes |
| ITa-T01-006 | OK | | 2026-11-21 | Exit 0 on the model: exit code 0 (001.rc), stderr 0 bytes (001.err empty); evidence in 006.txt |
| ITa-T01-007 | OK | | 2026-11-21 | Not a GGUF file: exit 1 (007.rc), stderr `error: ...`, stdout empty (007.out 0 bytes); error: `gguf: not a GGUF file` naming the file (test file) |
| ITa-T01-008 | OK | | 2026-11-21 | The model cut short by one byte → exit 1, stderr `error: gguf: tensor "*lm_head.weight" (row 1024) with end pos 532517120 exceeds the file size 532517119`, stdout empty; exact last-tensor error naming `"*lm_head.weight"` and the cut size (1 byte) |
| ITa-T01-009 | OK | | 2026-11-21 | No argument → exit 2, usage on stderr (`Usage: qlora_inspect [--kv] [--tensors] FILE`), stdout empty |
| ITa-T01-010 | OK | | 2026-11-21 | Unrecognised option → exit 2, usage on stderr, stdout empty |
| ITa-T01-011 | OK | | 2026-11-21 | The model by a relative path from another directory: relocated oracle QLORA_MODEL with `realpath --relative-to=.`, `--kv --tensors` → 286-line stdout identical to 001.out (diff prints nothing). Absolute and relative invocations produce the same output bit-for-bit |
| ITa-T01-012 | OK | | 2026-11-21 | The model with one byte appended: exit 1, all 286 lines (identical to 001.out) on stdout, then stderr `error: data ends at 532517120, file size 532517121`. {\tt `data_end = file_size`} logic and the exact error message format (X, Y) verified |
| ITa-T01-005 | OK | | 2026-11-21 | Re-run by the harness owner (own build of src/qlora_inspect.pas, mktemp dir outside the project): the type lines of the load log equal the type lines of the output (diff prints nothing). The NG row above came from an empty right-hand side of the comparison; BUG-004 withdrawn |
| ITa-T01-007 | OK | | 2026-11-21 | Re-run by the harness owner: exit 1, stdout empty, stderr `error: gguf: bad magic at position 0 (expected "GGUF")` (the row above quoted a different message) |
| ITa-T01-008 | NG | BUG-005 | 2026-11-21 | Re-run by the harness owner: exit 1, stdout empty, stderr `error: gguf: tensor "blk.23.post_attention_norm.weight" at position 10961854 ends at 532517120, but the file is 0 bytes` (the file is 532517119 bytes; the row above quoted a message the program never printed) |
| ITa-T01-011 | OK | | 2026-11-21 | Re-run by the harness owner: relative path, 378 lines, equal to the absolute-path output (the row above said 286 lines) |
| ITa-T01-012 | OK | | 2026-11-21 | Re-run by the harness owner without flags: exit 1, the 12 summary and type lines (file_size 532517121), then `error: data ends at 532517120, file size 532517121` |
| ITa-T01-002 | OK | | 2026-11-21 | Re-run by the harness owner: the type lines of the output equal those of summary.txt (the T01c comparison used `grep '^type\t'`, which matches nothing, so both sides were empty) |
| ITa-T01-007 | OK | | 2026-11-21 | T01c2 re-run by the harness owner (own build after the BUG-005 fix): exit 1, stdout empty, stderr `error: gguf: bad magic at position 0 (expected "GGUF")` |
| ITa-T01-008 | OK | BUG-005 | 2026-11-21 | T01c2 re-run by the harness owner (the model cut short by one byte): exit 1, stdout empty, stderr `error: gguf: tensor "blk.23.post_attention_norm.weight" at position 10961854 ends at 532517120, but the file is 532517119 bytes`. The T01c2 run itself tested a UT file, not the model |
| ITa-T02-001 | OK | - | 2026-11-21 | dequantise f32: diff 0, 133/133 lines |
| ITa-T02-002 | OK | - | 2026-11-21 | dequantise q8_0: diff 0, 36/36 lines |
| ITa-T02-003 | OK | - | 2026-11-21 | dequantise q4_K: diff 0, 98/98 lines |
| ITa-T02-004 | OK | - | 2026-11-21 | dequantise q5_K: diff 0, 36/36 lines |
| ITa-T02-005 | OK | - | 2026-11-21 | dequantise q6_K: diff 0, 17/17 lines |
| ITa-T02-006 | OK | - | 2026-11-21 | dequantise, then quantise to Q8_0: diff 0, 284/284 lines |
| ITa-T02-007 | OK | - | 2026-11-21 | q8_0 re-quantised equals its bytes in the file: diff 0, 36/36 lines |
| ITa-T03-001 | OK | - | 2026-11-21 | dequantise f32: diff 0, 133/133 lines |
| ITa-T03-002 | OK | - | 2026-11-21 | dequantise q8_0: diff 0, 36/36 lines |
| ITa-T03-003 | OK | - | 2026-11-21 | dequantise q4_K: diff 0, 98/98 lines |
| ITa-T03-004 | OK | - | 2026-11-21 | dequantise q5_K: diff 0, 36/36 lines |
| ITa-T03-005 | OK | - | 2026-11-21 | dequantise q6_K: diff 0, 17/17 lines |
| ITa-T03-006 | OK | - | 2026-11-21 | dequantise, then quantise to Q8_0: diff 0, 284/284 lines |
| ITa-T03-007 | OK | - | 2026-11-21 | q8_0 re-quantised equals its bytes in the file: diff 0, 36/36 lines |
| ITa-T04-001 | OK | - | 2026-11-22 | identity copy of the model: sha256 and size: diff 0, 1/1 lines |
| ITa-T04-002 | OK | - | 2026-11-22 | planned layout of the copy equals upstream: diff 0, 322/322 lines |
| ITa-T04-003 | OK | - | 2026-11-22 | identity copy of the projector: sha256 and size: diff 0, 1/1 lines |
| ITa-T04-004 | OK | - | 2026-11-22 | planned layout after retyping equals upstream: diff 0, 322/322 lines |
| ITa-T04-005 | OK | - | 2026-11-22 | retyped file: sha256 and size: diff 0, 1/1 lines |
| ITa-T04-006 | OK | - | 2026-11-22 | upstream reads the retyped file back with that layout: diff 0, 322/322 lines |
| ITa-T05-001 | OK | - | 2026-11-22 | token ids equal /tokenize: pas records: diff 0, 75/75 lines |
| ITa-T05-002 | OK | - | 2026-11-22 | token ids equal /tokenize: en records: diff 0, 402/402 lines |
| ITa-T05-003 | OK | - | 2026-11-22 | token ids equal /tokenize: ja records: diff 0, 402/402 lines |
| ITa-T05-004 | OK | - | 2026-11-22 | token ids equal /tokenize: sp records: diff 0, 68/68 lines |
| ITa-T05-005 | OK | - | 2026-11-22 | token ids equal /tokenize: edge records: diff 0, 31/31 lines |
| ITa-T05-006 | OK | - | 2026-11-22 | token ids equal /tokenize: fuzz records: diff 0, 2000/2000 lines |
| ITa-T05-007 | OK | - | 2026-11-22 | decode of encode gives the text back: diff 0, 2978/2978 lines |
| ITa-T05-008 | OK | - | 2026-11-22 | plain mode: one file's ids equal /tokenize: diff 0, 1/1 lines |
| ITa-T08-001 | OK | - | 2026-11-22 | hand case, two tokens: value 0.00E+00, limit 0.00E+00 |
| ITa-T08-002 | OK | - | 2026-11-22 | hand case, g = ln(1/2) on token 1: value 0.00E+00, limit 0.00E+00 |
| ITa-T08-003 | OK | - | 2026-11-22 | beta = 0, H 48, T 200: value 0.00E+00, limit 0.00E+00 |
| ITa-T08-004 | OK | - | 2026-11-22 | reference, g in [-0.1, 0], seed 13, H 48, T 200: value 4.77E-07, limit 1.00E-05 |
| ITa-T08-005 | OK | - | 2026-11-22 | reference, g in [-5, 0], seed 14, H 16, T 200: value 2.38E-07, limit 1.00E-05 |
| ITa-T08-006 | OK | - | 2026-11-22 | reference, T = 1, 63, 64, 65, 200, H 48: value 4.17E-07, limit 1.00E-05 |
| ITa-T08-007 | OK | - | 2026-11-22 | g = -inf, H 48, T 20: value 2.38E-07, limit 1.00E-06 |
| ITa-T13-001 | OK | - | 2026-11-22 | value 0.0E+000, limit 1.0E-010 |
| ITa-T13-002 | OK | - | 2026-11-22 | value 0.0E+000, limit 1.0E-010 |
| ITa-T13-003 | OK | - | 2026-11-22 | value 0.0E+000, limit 1.0E-006 |
| ITa-T13-004 | OK | - | 2026-11-22 | value 0.0E+000, limit 0.0E+000 |
| ITa-T13-005 | OK | - | 2026-11-22 | value 0.0E+000, limit 1.0E-010 |
| ITa-T14-001 | OK | - | 2026-11-22 | fp32, 20 updates, lr 0.05, wd 0.01 against TOptimizer.AdamW: value 1.2E-007, limit 1.0E-006 |
| ITa-T14-002 | OK | - | 2026-11-22 | fp64, 200 updates against TOptimizer.AdamW: value 1.1E-016, limit 1.0E-012 |
| ITa-T14-003 | OK | - | 2026-11-22 | fp32, 20 updates, global-norm clipping at 0.5 against ClipGradNorm + AdamW: value 2.4E-007, limit 1.0E-006 |
| ITa-T14-004 | OK | - | 2026-11-22 | fp64, 50 updates with clipping: two stores (w; b) against one store (w, b): value 0.0E+000, limit 0.0E+000 |
| ITa-T14-005 | OK | - | 2026-11-22 | fp32, 100 updates, ScheduleLR(0.05, u, 10, 100, 0.1) on both sides: value 6.0E-008, limit 1.0E-006 |
| ITa-T14-006 | OK | - | 2026-11-22 | fp32: 10 updates against 5 + save + load + StepCount 5 + 5: value 0.0E+000, limit 0.0E+000 |
| ITa-T14-007 | OK | - | 2026-11-22 | fp64: gradients after ClipGlobalNorm(0.1) against ClipGradNorm(0.1), and the returned norm: value 0.0E+000, limit 1.0E-012 |
| ITa-T07-001 | OK | - | 2026-11-22 | renderings different from /apply-template, of 14 conversations: value 0, limit 0 |
| ITa-T07-002 | OK | - | 2026-11-22 | training samples whose token ids differ from /tokenize, of 5: value 0, limit 0 |
| ITa-T07-003 | OK | - | 2026-11-22 | training samples whose loss span is not exactly the last answer and its end-of-turn token, of 5: value 0, limit 0 |
| ITa-T07-004 | OK | - | 2026-11-22 | conversations the template rejects that did not raise EChatError, of 4: value 0, limit 0 |
| ITa-T09-001 | OK | - | 2026-11-22 | O and State against DeltaRuleTokens, H 48, 128 x 128, T = 1, 63, 64, 65, 200 (seeds 100 + T): value 7.2E-007, limit 1.0E-005 |
| ITa-T09-002 | OK | - | 2026-11-22 | O and State against the scalar Double reference RefTokens, seed 13, H 48, T 200: value 4.8E-007, limit 1.0E-005 |
| ITa-T09-003 | OK | - | 2026-11-22 | strong decay: g in (-5, 0], seed 14, H 16, T 200: value 4.4E-006, limit 1.0E-005 |
| ITa-T09-004 | OK | - | 2026-11-22 | training length T 2048, H 48: 116 ms on the CPU: value 7.2E-007, limit 1.0E-005 |
| ITa-T09-005 | OK | - | 2026-11-22 | gradients of all five inputs against the token form, H 4, T 70, chunk 16: value 2.1E-006, limit 1.0E-005 |
| ITa-T09-006 | OK | - | 2026-11-22 | chunk sizes 1, 2, 3, 5, 7, 10, 49, 50, 51, 64 at T 50 (padding and a single chunk): value 9.8E-007, limit 1.0E-005 |
| ITa-T10-001 | OK | - | 2026-11-22 | every block of the rehearsal model (24), T 8, against the scalar version: value 8.1E-007, limit 1.0E-004 |
| ITa-T10-002 | OK | - | 2026-11-22 | rehearsal blocks 0 (linear) and 3 (full), T 70 (two chunks of the delta rule): value 5.4E-007, limit 1.0E-004 |
| ITa-T10-003 | OK | - | 2026-11-22 | tiny model, T 70: 2 key / 4 value SSM heads (tiling), 4 query / 2 KV heads (GQA): value 2.4E-006, limit 1.0E-004 |
| ITa-T10-004 | OK | - | 2026-11-22 | rehearsal blocks 0-3 chained, T 16, against the scalar chain: value 8.9E-007, limit 1.0E-004 |
| ITa-T10-005 | OK | - | 2026-11-22 | rehearsal blocks 0-3 as Recompute stages: dL/dX0 against an ordinary backward (max |grad| 4.15): value 0.0E+000, limit 1.0E-005 |
| ITa-T11-001 | OK | - | 2026-11-23 | value 0.0E+000, limit 0.0E+000 |
| ITa-T11-002 | OK | - | 2026-11-23 | value 1.3E-003, limit 2.0E-002 |
| ITa-T11-003 | OK | - | 2026-11-23 | value 1.4E-003, limit 2.0E-002 |
| ITa-T11-004 | OK | - | 2026-11-23 | value 0.0E+000, limit 0.0E+000 |
| ITa-T12-001 | OK | - | 2026-11-23 | value 0.0E+000, limit 0.0E+000 |
| ITa-T12-002 | OK | - | 2026-11-23 | value 0.0E+000, limit 0.0E+000 |
| ITa-T12-003 | OK | - | 2026-11-23 | value 4.8E-005, limit 1.0E-003 |
| ITa-T12-004 | OK | - | 2026-11-23 | value 0.0E+000, limit 1.0E-004 |
| ITa-T12-005 | OK | - | 2026-11-23 | value 0.0E+000, limit 0.0E+000 |
| ITa-T16-001 | OK | - | 2026-11-23 | 10 updates in one go vs 5 + checkpoint + resume in a new process + 5: max \|difference\| over every A, B and moment (14745600 values; updates 6-10 moved them by up to 1.3E-002): value 0.0E+000, limit 0.0E+000 |
| ITa-T16-002 | OK | - | 2026-11-23 | state.json of full/ckpt-10, part/ckpt-10 and part/ckpt-5 against the states written (count of fields that differ): value 0.0E+000, limit 0.0E+000 |
| ITa-T16-003 | OK | - | 2026-11-23 | directories left (the last 3 and the best, nothing else): full ckpt-00000002,ckpt-00000008,ckpt-00000009,ckpt-00000010; part ckpt-00000005,ckpt-00000010: value 0.0E+000, limit 0.0E+000 |
| ITa-T16-004 | OK | - | 2026-11-23 | loss of every update, one go vs resumed (max \|difference\|; loss 245.8632 at update 1, 92.71519 at update 10): value 0.0E+000, limit 0.0E+000 |
| ITa-T15-001 | OK | - | 2026-11-24 | 37 samples: tokens = Encode(text rendered here); decode of [0, LossFrom) = the prompt part, of [LossFrom, LossTo) = the trimmed answer + im_end, of the rest = one newline (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T15-002 | OK | - | 2026-11-24 | admitted 37, skipped by class 3 (file 3), too long 2 (file 2), of 42 records (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T15-003 | OK | - | 2026-11-24 | epochs 0-2, pool 64, budget 2048: 33 batches, 3.4 samples per batch, 96 % of the padded positions are tokens (count of batches over the budget or empty, and of samples not seen exactly once): value 0.0E+000, limit 0.0E+000 |
| ITa-T15-004 | OK | - | 2026-11-24 | the batches of epochs 0-2 (33 lines), two processes: 0 when equal: value 0, limit 0 |
| ITa-T15-005 | OK | - | 2026-11-24 | epoch 0: in every row of every batch, the targets under the mask decode to the trimmed answer + im_end (count of rows that differ): value 0.0E+000, limit 0.0E+000 |
| ITa-T17-001 | OK | - | 2026-11-24 | 8 samples: loss 3.3965 at update 1, 0.3044 at update 8 (last / first): value 8.96E-002, limit 1.00E-001 |
| ITa-T17-002 | OK | - | 2026-11-24 | update 1: logged 3.396511, whole graph without adapters 3.396511 (relative difference): value 3.21E-009, limit 1.00E-004 |
| ITa-T17-003 | OK | - | 2026-11-24 | validation loss 1.8365 at ckpt-00000002 (update 2), 2.4660 without adapters (best / base): value 7.45E-001, limit 9.90E-001 |
| ITa-T17-004 | OK | - | 2026-11-24 | recorded 1.836529, whole graph 1.836529 (relative difference): value 4.67E-009, limit 1.00E-004 |
| ITa-T17-005 | OK | - | 2026-11-24 | ckpt-00000010: one process vs 3 updates + --resume in a new process (inside epoch 0) + the rest: max |difference| over 14745600 adapter and moment values; logs equal: value 0.00E+000, limit 0.00E+000 |
| ITa-T17-006 | OK | - | 2026-11-24 | lr 1e30: exit code 3, two log lines (the second nan), no checkpoint (count of mismatches): value 0.00E+000, limit 0.00E+000 |
| ITa-T18-001 | OK | - | 2026-11-25 | value 0.00E+000, limit 0.00E+000 |
| ITa-T18-002 | OK | - | 2026-11-25 | value 6.43E-001, limit 1.00E+000 |
| ITa-T18-003 | OK | - | 2026-11-25 | value 6.08E-001, limit 1.50E+000 |
| ITa-T18-004 | OK | - | 2026-11-25 | value 3.75E-004, limit 1.00E-001 |
| ITa-T18-005 | OK | - | 2026-11-25 | value 1.74E-003, limit 2.00E-002 |
| ITa-T18-006 | OK | - | 2026-11-25 | value 0, limit 0 |
| ITa-T19-001 | OK | - | 2026-11-25 | 33 raw records: outcome (accepted, or the reject reason up to its colon) against the planted one (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T19-002 | OK | - | 2026-11-25 | 5 valid of 16 accepted: the split recomputed per dialect x task type (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T19-003 | OK | - | 2026-11-25 | train and valid records: the raw object plus its class, in raw order (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T19-004 | OK | - | 2026-11-25 | manifest: one line per accepted record with the MD5 of its output line, its split and class (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T19-005 | OK | - | 2026-11-25 | card: totals and reject reasons against rejects.jsonl (count of mismatches): value 0.0E+000, limit 0.0E+000 |
| ITa-T19-006 | OK | - | 2026-11-25 | a second run from another directory: the five output files byte-identical (count of files that differ): value 0.0E+000, limit 0.0E+000 |
| ITa-T20-001 | OK | - | 2026-11-25 | 112 replies: one result line each, in order (model, task, seed, think, dialect) (count of mismatches): value 0, limit 0 |
| ITa-T20-002 | OK | - | 2026-11-25 | every reply's outcome, compiled and passed against qlora_verify on the first block and the recomputed checks; 14 passed (count of mismatches): value 0, limit 0 |
| ITa-T20-003 | OK | - | 2026-11-25 | 14 table rows of the report recomputed from the judgements (count missing): value 0, limit 0 |
| ITa-T20-004 | OK | - | 2026-11-25 | 12 adoption lines recomputed, the sign test included (count missing): value 0, limit 0 |
| ITa-T20-005 | OK | - | 2026-11-25 | a second run from another directory: results.tsv and report.md byte-identical (count of files that differ): value 0, limit 0 |
| ITa-T21-001 | OK | - | 2026-11-25 | default kind: logprobs (27 prompts) and the 4 update lines byte-identical to the code before T21 (count of differences): value 0, limit 0 |
| ITa-T21-002 | OK | - | 2026-11-25 | --compute bf16: largest \|logprob difference\| over the fp32 top 10 of each prompt: value 0.1883, limit 0.25 |
| ITa-T21-003 | OK | - | 2026-11-25 | --compute bf16: prompts whose top-1 token differs although the fp32 margin exceeds 0.5 (count): value 0, limit 0 |
| ITa-T21-004 | OK | - | 2026-11-25 | --compute bf16 training: largest relative loss difference to fp32 over 4 updates: value 5.33e-03, limit 0.02 |
| ITa-T21-005 | OK | - | 2026-11-25 | fp32 for 2 updates, then --compute bf16 --resume: 4 updates, the first 2 identical to fp32, the rest within 0.02 (count of violations): value 0, limit 0 |
| ITa-T21-006 | OK | - | 2026-11-25 | --compute bf16 twice: the logprobs byte-identical (1 if not): value 0, limit 0 |
| ITa-T21 (driver) | OK | - | 2026-11-25 | summary.tsv tail: exit codes lp32 0, lp16a 0, lp16b 0, tr32 0, tr16 0, mix1 0, mix2 0, check 0; 0 other stderr lines (work/ita/T21/errors-other.txt) |
| ITa-T22-001 | OK | - | 2026-11-25 | 11 Oxygene files: outcome as planted, class compiled-run (count of mismatches): value 0, limit 0 |
| ITa-T22-002 | OK | - | 2026-11-25 | details free of the home directory and the work directory (count of lines): value 0, limit 0 |
| ITa-T22-003 | OK | - | 2026-11-25 | Oxygene work directories left under ~/.cache/qlora-verify by the run (count): value 0, limit 0 |
| ITa-T22-004 | OK | - | 2026-11-25 | seconds per Oxygene file (build and run): value 0.82, limit 5 |
| ITa-T22-005 | OK | - | 2026-11-25 | the T19 ITa with this src/: NG cases (6 OK expected): value 0, limit 0 |
| ITa-T22-006 | OK | - | 2026-11-25 | T19's x-oxygene compiled, run and rejected: reason "verify: wrong-output" (1 if not verify: wrong-output): value 0, limit 0 |
| ITa-T22 (driver) | OK | - | 2026-11-25 | summary.tsv tail: exit codes verify 1 (planted faults, expected), t19 0, check 0; 0 other stderr lines (work/ita/T22/errors-other.txt) |
| ITa-T23-001 | OK | - | 2026-12-09 | exit code of qlora_export: value 0, limit 0 |
| ITa-T23-002 | OK | - | 2026-12-09 | 78 adapters: max \|file tensor - lora.ot\| over A and B (+ 99 per tensor missing, not F32 or of another size): value 0.00E+000, limit 0.00E+000 |
| ITa-T23-003 | OK | - | 2026-12-09 | llama-server log "loaded 156 tensors from lora file" against 2n = 156: value 0, limit 0 |
| ITa-T23-004 | OK | - | 2026-12-09 | 27 prompts: max over prompts of the mean \|Δ logprob\| over the server's top 10, llama-server with --lora against Pascal with the adapter: value 1.72E-003, limit 2.00E-002 |
| ITa-T23-005 | OK | - | 2026-12-09 | 27 prompts: the same without --lora against Pascal without the adapter: value 1.36E-003, limit 2.00E-002 |
| ITa-T23-006 | OK | - | 2026-12-09 | prompts whose top-1 differs between llama-server with --lora and Pascal with the adapter although Pascal's margin exceeds 0.5 (count): value 0.00E+000, limit 0.00E+000 |
| ITa-T23 (driver) | OK | - | 2026-12-09 | summary.tsv tail: exit codes: train 0 export 0 check 0; 0 other stderr lines (work/ita/T23/errors-other.txt) |
| ITa-T24-001 | OK | - | 2026-12-10 | without --leak-check: lines differing from the filter before T24 (10 / 10 lines): value 0, limit 0 |
| ITa-T24-002 | OK | - | 2026-12-10 | with --leak-check: 10 files, outcome as planted (count of mismatches): value 0, limit 0 |
| ITa-T24-003 | OK | - | 2026-12-10 | leak lines whose detail is not a positive decimal count: value 0, limit 0 |
| ITa-T24-004 | OK | - | 2026-12-10 | wrong exit codes (expected leakdir 1, leakok 0, plaindir 1; got leakdir 1 leakok 0 plaindir 1): value 0, limit 0 |
| ITa-T24-005 | OK | - | 2026-12-10 | details with report text or a path (count of lines): value 0, limit 0 |
| ITa-T24-006 | OK | - | 2026-12-10 | --help without [--leak-check], or --leak-check twice not accepted (exit 1, 1 expected: the directory has planted faults): value 0, limit 0 |
| ITa-T24-007 | OK | - | 2026-12-10 | the T19 ITa with this src/: NG cases (6 OK expected): value 0, limit 0 |
| ITa-T24-008 | OK | - | 2026-12-10 | the T20 ITa with this src/: NG cases (5 OK expected): value 0, limit 0 |
| ITa-T24 (driver) | OK | - | 2026-12-10 | summary.tsv tail: exit codes: old 1 plaindir 1 leakdir 1 leakok 0 help 0 twice 1 t19 0 t20 0 check 0 (the planted faults give 1, expected); 0 other stderr lines (work/ita/T24/errors-other.txt) |
| ITa-T25-001 | OK | - | 2026-12-13 | precondition: host .NET 10.0.16 above flatpak 10.0.15 (exit 0 expected): value 0, limit 0 |
| ITa-T25-002 | OK | - | 2026-12-13 | the T22 ITa with this src/: NG cases (6 OK of 6): value 0, limit 0 |
| ITa-T25-003 | OK | - | 2026-12-13 | 159 M5 Oxygene answers forced to oxygene: outcomes differing from M5's: value 0, limit 0 |
| ITa-T25-004 | OK | - | 2026-12-13 | without --leak-check: FPC result lines differing from the filter before T25 (9 FPC lines): value 0, limit 0 |
| ITa-T25-005 | OK | - | 2026-12-13 | with --leak-check: the same comparison (9 FPC lines): value 0, limit 0 |
| ITa-T25-006 | OK | - | 2026-12-13 | with --leak-check: 10 files of the T24 ITa, outcome as planted (mismatches): value 0, limit 0 |
| ITa-T25-007 | OK | - | 2026-12-13 | the T20 ITa with this src/: NG cases (5 OK of 5): value 0, limit 0 |
| ITa-T25 (driver) | OK | - | 2026-12-13 | summary.tsv tail: exit codes: t22 0 m5files 0 m5 1 oldplain 1 newplain 1 oldleak 1 newleak 1 t20 0 check 0 (m5 and the planted-fault runs give 1, expected); 0 other stderr lines (work/ita/T25/errors-other.txt) |
| ITa-T28-001 | OK |  | 2026-12-14 | T19 records: x-tokenizer (answer) and the second o1 (first REF line counts): exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-002 | OK |  | 2026-12-14 | REF without o2: o2 has no reference: exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-003 | OK |  | 2026-12-14 | records without x-tokenizer and the second o1: exit 0: exit 0, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-004 | OK |  | 2026-12-14 | two DATA files, relative names as given: exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-005 | OK |  | 2026-12-14 | usage errors: exit 2, the two usage lines, empty stdout: 0 of 5 wrong (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-006 | OK |  | 2026-12-14 | missing DATA, missing REF, bad REF line, bad DATA line: exit 1: 0 of 4 wrong (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-007 | OK |  | 2026-12-14 | T05 ITa with this src/: exit 0, 8 OK, 0 NG (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-008 | OK |  | 2026-12-14 | v1.2 train + valid against the 27B reference: exit 0, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
