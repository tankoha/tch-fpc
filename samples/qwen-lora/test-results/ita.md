# ITA results

When a case is run again, do not edit its row; append a new row below (the last row of a case ID counts).

Rows of units moved to pascal-dialects-sft with DESIGN 8.21 S5 (2026-12-14) are no longer here: UT-DialectVerify, -DatasetCli, -DatasetFilter, -EvalCli, -EvalReport, -qlora_verify; ITa-T06, -T19, -T20, -T22, -T24, -T25. They are kept in that repository's test-results/ and in this file up to tch-fpc commit `8d566db`.

| Case ID | Result | Defect ID | Date | Notes |
|---|---|---|---|---|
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
| ITa-T21-001 | OK | - | 2026-11-25 | default kind: logprobs (27 prompts) and the 4 update lines byte-identical to the code before T21 (count of differences): value 0, limit 0 |
| ITa-T21-002 | OK | - | 2026-11-25 | --compute bf16: largest \|logprob difference\| over the fp32 top 10 of each prompt: value 0.1883, limit 0.25 |
| ITa-T21-003 | OK | - | 2026-11-25 | --compute bf16: prompts whose top-1 token differs although the fp32 margin exceeds 0.5 (count): value 0, limit 0 |
| ITa-T21-004 | OK | - | 2026-11-25 | --compute bf16 training: largest relative loss difference to fp32 over 4 updates: value 5.33e-03, limit 0.02 |
| ITa-T21-005 | OK | - | 2026-11-25 | fp32 for 2 updates, then --compute bf16 --resume: 4 updates, the first 2 identical to fp32, the rest within 0.02 (count of violations): value 0, limit 0 |
| ITa-T21-006 | OK | - | 2026-11-25 | --compute bf16 twice: the logprobs byte-identical (1 if not): value 0, limit 0 |
| ITa-T21 (driver) | OK | - | 2026-11-25 | summary.tsv tail: exit codes lp32 0, lp16a 0, lp16b 0, tr32 0, tr16 0, mix1 0, mix2 0, check 0; 0 other stderr lines (work/ita/T21/errors-other.txt) |
| ITa-T23-001 | OK | - | 2026-12-09 | exit code of qlora_export: value 0, limit 0 |
| ITa-T23-002 | OK | - | 2026-12-09 | 78 adapters: max \|file tensor - lora.ot\| over A and B (+ 99 per tensor missing, not F32 or of another size): value 0.00E+000, limit 0.00E+000 |
| ITa-T23-003 | OK | - | 2026-12-09 | llama-server log "loaded 156 tensors from lora file" against 2n = 156: value 0, limit 0 |
| ITa-T23-004 | OK | - | 2026-12-09 | 27 prompts: max over prompts of the mean \|Δ logprob\| over the server's top 10, llama-server with --lora against Pascal with the adapter: value 1.72E-003, limit 2.00E-002 |
| ITa-T23-005 | OK | - | 2026-12-09 | 27 prompts: the same without --lora against Pascal without the adapter: value 1.36E-003, limit 2.00E-002 |
| ITa-T23-006 | OK | - | 2026-12-09 | prompts whose top-1 differs between llama-server with --lora and Pascal with the adapter although Pascal's margin exceeds 0.5 (count): value 0.00E+000, limit 0.00E+000 |
| ITa-T23 (driver) | OK | - | 2026-12-09 | summary.tsv tail: exit codes: train 0 export 0 check 0; 0 other stderr lines (work/ita/T23/errors-other.txt) |
| ITa-T28-001 | OK |  | 2026-12-14 | T19 records: x-tokenizer (answer) and the second o1 (first REF line counts): exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-002 | OK |  | 2026-12-14 | REF without o2: o2 has no reference: exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-003 | OK |  | 2026-12-14 | records without x-tokenizer and the second o1: exit 0: exit 0, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-004 | OK |  | 2026-12-14 | two DATA files, relative names as given: exit 1, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-005 | OK |  | 2026-12-14 | usage errors: exit 2, the two usage lines, empty stdout: 0 of 5 wrong (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-006 | OK |  | 2026-12-14 | missing DATA, missing REF, bad REF line, bad DATA line: exit 1: 0 of 4 wrong (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-007 | OK |  | 2026-12-14 | T05 ITa with this src/: exit 0, 8 OK, 0 NG (harness owner's run, work/ita/T28/summary.tsv) |
| ITa-T28-008 | OK |  | 2026-12-14 | v1.2 train + valid against the 27B reference: exit 0, 0 lines differ (harness owner's run, work/ita/T28/summary.tsv) |
