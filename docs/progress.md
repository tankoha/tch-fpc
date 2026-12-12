# Progress

Japanese version: [progress_jp.md](progress_jp.md)

At-a-glance status of the work started on 2026-11-16 (DESIGN 7 and 8).
The detailed log and the next steps are in [HANDOFF.md](HANDOFF.md);
decisions and numbers in [DESIGN.md](DESIGN.md). Update this page at the
end of every session, together with HANDOFF.

Last updated: 2026-12-12, local session 18 (the 27B trained on data set v1.2 with M4's settings, 2 205 updates, ended 2026-12-12 22:43, best `ckpt-00002205` at validation 0.1158 on v1.2's valid; exported as `qwen-pascal-v12-2205.lora.gguf` and published on Hugging Face next to 2396, not evaluated yet; leak rate of M5's passed FPC answers: base 2/118, 2396 6/163 with thinking on, Unleashed 1/22 → 5/46, in the card's new "Memory leaks" section; `qwen-pascal-lora` back on 2396). Before: 2026-12-11, local session 17 (data set v1.2: v1.1 plus 85 Unleashed class/match records, 5 055 records; devstral objfpc pilot: 9/20 against Qwen's 15/20 and no better in code quality, so objfpc is not remade; T24 leak check `qlora_verify --leak-check` done; data set v1.1: v1 without 444 leaking and 5 memory-error records, 4 970 records). Before: 2026-12-09, end of local session 16 (Theme B in use: the adapter served by `llama-server` as Hermes's sub-agent at 128k; the adapter and data set v1 published on Hugging Face). Before: 2026-12-09, local session 16 continued (M5 done: `ckpt-00002396` adopted and deployed as `qwen3.8-27b-80k-pascal`, verified aggregate 94 → 160 / 320 with thinking on, Python 326 → 322 / 328 not significant; H45 and H49 hold). Before: 2026-12-08, local session 16 continued (M4 done: the 27B trained 2 epochs on data set v1, best checkpoint 2396 at validation loss 0.11556; M3 done 2026-12-05). Before: 2026-11-27, local session 16 continued (M3: run 1 paused at 1 218 jobs, 1 154 accepted but skewed (fix 31 %, unit 6 %, convert 7 %, Oxygene topics 0–12); `gen.bb run` now keeps quotas per task type (532/158/105/105) and topic (cap 60) and 1 220 jobs were appended; Oxygene repair hints from 14:31; restarted 12:34, expected end about 2026-12-02/03). Before: 2026-11-26, local session 16 continued (M3: the user chose the local Qwen3.8 27B as the generator of run 1; few-shot with accepted Mistral replies, data-spec spec-v4; pilots on 89 jobs: Qwen 40 % without and 53 % with examples, Mistral 57 %; full run started 2026-11-26 06:56 in work/gen/v1, about 4–5 days). Before: local session 16 (M3: generator driver improved (repairs show the actual output and the source around a compile error, parallel workers, per-dialect targets), data-spec spec-v3; pilot3 62 % accepted against 44 % on the same jobs, about $1.6 per 100 jobs; waiting for the user: cost limit and workers of the full run, about 7 900 jobs and $125). Before: end of local session 15 (M3 in progress: T22 done, data-spec spec-v1, evaluation tasks v1, generator pilot 43 % accepted). Before: local session 15 (T19 `qlora_dataset` done: UT 735/735, ITa 6/6 equal to the prototype; T20 `qlora_eval` done: UT 751/751 and 100 % line coverage, ITa 5/5 equal to the prototype; all of M2's units done; 36 no-op `Assert` calls in agents' tests replaced. T18 `GgufMerge`/`qlora_merge` done: UT 716/716 and 100 % line coverage, ITa 6/6, the merged file byte-identical to the prototype; H47 holds with the agents' code (1.74e-3); the merged small model imports into Ollama and reproduces trained answers: **M2's exit conditions all hold** (T19, T20 remain); fidelity judged against the Q8_0 retyping floor as decided by the user. M2 exit run passed: 32 samples to 2.7 % of the first loss. T17 `qlora_train` done: UT 696/696 and 100 % line coverage, ITa 6/6 equal to the prototype). Before: local session 14 continued (T17 prepared: 29 UT rows and the ITa run against a prototype, one sample per forward as decided by the user. T15 `TrainData` done: UT 667/667 and 100 % line coverage, ITa 5/5; open for T17: the model runs one sequence per forward. T16 `Checkpoint` done: UT 643/643 and 100 % line coverage, ITa 0 / 0 / 0 / 0 (exact resume), moments stored by variable name; T12 `Lora` done: UT 611/611 and 100 % line coverage, ITa 0 / 0 / 4.8e-5 / 0 / 0, equal to the prototype; next the rest of M2). Before: local session 14 (M2 started: T12 prepared; T11 done: UT 559/559 and 100 % line coverage, ITa 0 / 1.3e-3 / 1.4e-3 / 0 and GPU split 1.1e-4; H43 holds with the agents' code; M1 complete; T11a overran its scope and was partly reverted). Before: local session 13 (T11 prepared: facts, skeletons, fixtures, ITa; H43 measured with the prototype: 1.3e-3 and top-1 24/24 against llama-server on an F32 copy with an f32 KV cache, while llama-server on the Q4_K_M file itself is off by up to 1.8). Before that: local session 12 (local models compared on H39; Oxygene verified; T07–T10, T13, T14 done).

## Goals

- **Theme A (DESIGN 7):** an LLM-facing knowledge package (skill with
  examples, pitfalls and traps) shipped in this repository, so that users
  and their coding agents (Claude Code, Hermes) write correct tch-fpc code.
- **Theme B (DESIGN 8):** a tch-fpc sample that fine-tunes the local
  Qwen3.8 27B (LoRA on the GGUF's packed weights) to write better Pascal in
  five dialects, on the two RX 9070 cards; the code to be generated by the
  local Qwen through the Hermes SDLC process. Stop and discuss if it turns
  out infeasible.

## Status

| Item | Status | Where |
|---|---|---|
| Theme A design | done (design session 9) | DESIGN 7, UML 9 |
| Theme A implementation | **done** incl. H39 (local session 10): skill, 24 checked files, CI, README | HANDOFF local session 10 |
| Theme B feasibility analysis | done: GO with conditions | DESIGN 8.1–8.8 |
| ROCm libtorch on this host | restored, `build/libtch-rocm` built, CI tests pass on the CPU | HANDOFF local session 9 |
| GPU gate (C2: H40–H42) | **passed**: T = 1024 and T = 2048 fit with the 36/28 split (T = 2048 with saved inputs in host memory) | DESIGN 8.8 "Gate results", "Gate re-run" |
| Display moved to the iGPU | done 2026-11-17 (HDMI monitor not detected at the time) | HANDOFF local session 9, step 1 |
| H42 re-run (re-balanced split, T = 2048 with host offload) | done 2026-11-17 | same, step 2 |
| C1 deployment path (D2 / D3 / D4) | **decided 2026-11-17: D3** (merged GGUF, adapted tensors Q8_0, `ollama create`) | DESIGN 8.8 "Decisions" |
| C3 inputs | 2026-11-17: Mistral terms settled (Apache-2.0); GGUF base for the first run, original after it; Oxygene in scope (licence requested from RemObjects); blob read access done with read-only ACLs. **C3 done** | DESIGN 8.8 "Decisions", HANDOFF C3 |
| Theme B detailed design (milestones, modules, LoRA, data spec, evaluation) | **done** (design session 10, 2026-11-17); questions answered 2026-11-17; Oxygene (2) closed 2026-11-22 by the arrival of the compiler (Oxygene is compiled and run, in the first run; HANDOFF local session 12) | DESIGN 8.9–8.19, UML 10, HANDOFF design session 10 |
| Rehearsal model (a small `qwen35` GGUF, Q4_K_M) | **downloaded 2026-11-17**: Qwen3.5 0.8B Q4_K_M (Unsloth) + mmproj BF16 in `build/models/`, sha256 verified; has Q5_K/Q8_0, tied head, no MTP | DESIGN 8.11, HANDOFF question 1 |
| M0 preconditions (C4, rehearsal model, SDLC skeleton, H50) | **done** (local session 10) | HANDOFF local session 10 |
| M1 read and reproduce (T01–T11; H46, H43 on the rehearsal model) | **done** (2026-11-23): T01–T11, T13 and T14, each agrees with its oracle; a task takes 1–3 h without prepared facts, 25–30 min with them (main and sub GLM 5), 60–120 min each for T07, T09 and T14 with the local Qwen as sub-agent, about 2.5 h for T10b1–T10c, about 4 h for T11 | DESIGN 8.18, HANDOFF local sessions 11–14 |
| M2 train and deploy in small (T12–T20; H47), M2g GPU smoke | **in progress**: T12 (`Lora`) done (2026-11-23: UT 611/611, ITa 5/5 equal to the prototype); T16 (`Checkpoint`) done (UT 643/643, ITa 4/4, exact resume); T15 (`TrainData`) done (UT 667/667, ITa 5/5); T17 (`qlora_train`) done (2026-11-24: UT 696/696, ITa 6/6 equal to the prototype); M2 exit run passed (2026-11-25: 32 samples, loss to 2.7 % of the first in 16 updates); T18 (`GgufMerge`, `qlora_merge`) done (2026-11-25: UT 716/716, ITa 6/6, H47); the merged small model imported into Ollama by the user (2026-11-25): **M2's exit conditions all hold**; T19 (`qlora_dataset`) done (2026-11-25: UT 735/735, ITa 6/6); T20 (`qlora_eval`) done (UT 751/751, ITa 5/5): all of M2's units done; T21 (bf16 compute) done (UT 762/762, ITa 6/6); **M2g done** (2026-11-25: bf16 on both cards follows the CPU fp32 curve, ends at 2.9 % of the first loss; fp32 within 5.5e-3) | DESIGN 8.13, 8.15, 8.18, HANDOFF local session 15 |
| M3 data set v1, evaluation tasks, baseline evaluation | **done** (2026-12-05): data set v1 `bed0be5` (train 5 147, valid 272); baseline evaluation 94/320 (thinking on) and 60/320 (off) verified passes, Oxygene 3/160 (HANDOFF). Before: T22 (Oxygene filter row) done; data-spec spec-v1; evaluation tasks v1 (230); generator driver and pilot (43 % accepted, about $1.4 per 100 jobs); local session 16: driver improved, data-spec spec-v3, pilot3 62 % accepted (about $1.6 per 100 jobs); 2026-11-26: Qwen with few-shot (spec-v4) chosen as generator, full run 1 running since 06:56; 2026-11-27: quotas per task type and topic, 1 220 jobs appended | DESIGN 8.16, 8.17 |
| M4 27B run | **done** (2026-12-08): 2 epochs, 2 396 updates, about 54 h; best checkpoint `ckpt-00002396`, validation loss 0.11556; one OOM, fixed by split 40 and `expandable_segments` | DESIGN 8.11 "M4 measured" |
| M5 merge / H45 / evaluation | **done** (2026-12-09): `ckpt-00002396` adopted by the user, deployed as `qwen3.8-27b-80k-pascal` (Q8_0 merge, 80k context); verified aggregate 94 → 160 / 320 with thinking on (flips 93 / 27), Oxygene 3 → 39, Unleashed 22 → 46; Python (HumanEval) 326 → 322 / 328, 4 down, p = 0.125, accepted; fidelity check over the limit from Q8_0 rounding (ratio 7.0, F16 0.66), accepted | DESIGN 8.11, HANDOFF |
| T23 `qlora_export` (LoRA adapter GGUF for `llama-server`) | **done** (2026-12-09): UT 21 cases (gate 793/793, 100 % lines), ITa 6/6; the 27B adapter fits at 128k and matches the training-time forward at the frame's level (worst 0.36 against 1.02 for the Q8_0 merge); served as `qwen-pascal-lora.service` for Hermes's sub-agent; published on Hugging Face with data set v1 (`Tankoha/qwen3.8-27b-pascal-lora`, `datasets/Tankoha/pascal-dialects-sft-v1`) | DESIGN 8.11, HANDOFF |
| Second data run: objfpc by the local devstral-small-2 | **not done** (2026-12-10): pilot on the 20 objfpc jobs of Qwen's pilot: 9/20 accepted, 7.3 calls per record (Qwen 15/20, 2.8); estimated 58 h for about 900 records; on the six jobs both accepted Qwen's code better in three, devstral's in one | HANDOFF local session 17 |
| T24 leak check (`qlora_verify --leak-check`) | **done** (2026-12-10): FPC dialects built with `-gh`, outcome `leak`; off by default (evaluation and data set building unchanged), used by `gen/gen.bb`; UT 821/821 and 100 % lines, ITa 8/8 | DESIGN 8.16, 8.18, HANDOFF |
| Data set v1.1 | **built** (2026-12-10): v1 without 444 leaking and 5 memory-error records found by the leak check; 4 970 records (train 4 723, valid 247), v1's splits; published on Hugging Face as the default config (v1 stays as config `v1`), not trained on | `samples/qwen-lora/data/dataset-v1.1`, DESIGN 8.16 |
| Data set v1.2 | **built** (2026-12-11): v1.1 plus 85 Unleashed class/match records (71 non-fix, 14 fix) generated with a leak-free few-shot and the leak check; 5 055 records (train 4 800, valid 255), v1.1's splits; Unleashed class 50 → 111, match 49 → 91; published on Hugging Face as the default config (v1.1 stays as config `v1.1`) | `samples/qwen-lora/data/dataset-v1.2`, DESIGN 8.16 |
| Training on data set v1.2 | **done** (2026-12-11 02:29 to 12-12 22:43): a new adapter from the base with M4's settings, 2 205 updates, one try; best `ckpt-00002205`, validation 0.1158 on v1.2's valid (M4 0.1156 on v1's); exported as `qwen-pascal-v12-2205.lora.gguf` and published on Hugging Face next to 2396 (user, 2026-12-12), **not evaluated yet**; smoke 2/4 (small mistakes). Next: M5's evaluation, Python and leak rate against 2396 | `samples/qwen-lora/work/v12`, HANDOFF local session 18 |

## Hypotheses of this work

| | Question | Status |
|---|---|---|
| H37 | Claude Code and Hermes both load the planned skill tree | **Hermes holds**; Claude Code after the push |
| H38 | every planned pitfall fails with a stable message | **holds**: six pitfalls, messages quoted in SKILL.md |
| H39 | the skill raises the local Qwen's pass rate on ten tasks | **measured**: 10/10 with and without (ceiling); the skill halves the time (29 against 55 min). C4: Qwen writes small tch-fpc programs. Session 12, without an agent: Qwen 9/10 with, 1/10 without (the API is invented without it); magistral and devstral 24B 0–2/10 |
| H40 | bf16 / fp16 products work and are fast on gfx1201 | **holds**: 100 / 81 TFLOP/s bf16 (XT / 9070); fp32 only 1.6 / 1.3 |
| H41 | Q4_K / Q6_K dequantisation in tensor ops is correct and fast | **holds**: exact; 3.2 / 4.7 ms per 89 M weights |
| H42 | one training step fits and runs from one process on two GPUs | **holds**: 36/28 split, 167 tokens/s at T = 1024 (13.1 / 13.9 GiB), 172 at T = 2048 with host offload (14.0 / 14.7 GiB) |
| H43 | the Pascal forward matches the running model's log-probabilities | **holds on the rehearsal model** (2026-11-23, prototype, then the agents' code in T11c): 1.3e-3, top-1 24/24 against llama-server on an F32 copy, f32 KV (on the Q4_K_M file llama-server itself is off by up to 1.8); GPU split against the CPU 1.1e-4; 27B at M4 (2026-12-06): against our own CPU fp32 forward top-1 27/27, but chat-005 at 0.160 over the 0.15 limit, accepted by the user |
| H44 | the bundled `llama-server --lora` applies an adapter to `qwen35` | off the plan (design session 10); **holds** with T23 (2026-12-09): the exported adapter on the Q4 blob matches the training-time forward at the frame's level |
| H45 | Ollama imports and runs a merged GGUF with Q8_0 tensors | **holds** (2026-12-09) at 80k context, all on the GPU; at 128k only 58 of 66 layers fit |
| H46 | a Pascal BPE tokenizer matches `llama-server /tokenize` | **holds** (T05): 2978/2978 records, 260 253 tokens, incl. 2000 random strings |
| H47 | the bundled `llama-server` reads a merged rehearsal GGUF and matches the Pascal forward with the adapter | **holds** with the T18 prototype (2026-11-25): `llama-server` on an F32 copy of the merged file against the Pascal forward on it, 1.3e-3, top-1 27/27; criterion revised (DESIGN 8.15 "Decision"); confirmed with the agents' code at T18c (1.74e-3, top-1 27/27) |
| H48 | at least 40 % of the generator's samples pass the filter, under 20 % near-duplicates | open; M3. Pilots: 43 % (spec-v1), 44 % (v2), 62 % (v3) pass the verifier; Qwen 53 % (v4, 89 jobs); near-duplicates measured on the full run |
| H49 | generation speed with the MTP draft stays at 70 % or more after the merge | **holds** (2026-12-09): 0.875 (median 41.5 → 37.4 tokens/s); draft acceptance 0.795 → 0.689 |
| H50 | a coverage tool gives the SDLC gate an lcov report for FPC | **holds**: kcov 43 + Babashka converter; `sdlc.bb gate ut . --run` OK on a probe unit |

## Measured numbers to keep in mind

- Training speed on the synthetic stack: 167–172 tokens/s (planning value
  in DESIGN 8.6 was 100).
- Split 36/28 (the 9070 holds the head): peak 14.7 of 15.9 GiB at
  T = 2048 with saved inputs in host memory.
- Design numbers (DESIGN 8.13–8.15): LoRA rank 16 on 208 tensors, 39.58 M
  parameters; merged file 20.08 GB (about 24.3 GB in Ollama); about 7 h per
  epoch of 4.25 M positions (five dialects, Oxygene included).
- Never train on a card that drives the display: it hung the gfx ring and
  restarted the desktop session. The display is on the iGPU now.
