# Data set card

Data set v1.2: data set v1.1 plus 85 Unleashed records of a class/match refill (2026-12-10/11; 71 non-fix, 14 fix): the local Qwen with a few-shot whose examples pass the leak check, the filter with `--leak-check` (T24), jobs asking for `unleashed.class` and/or `unleashed.match`. The v1.1 records and their splits are unchanged; the new records were checked by the data set builder together with v1's input (duplicates, near-duplicates, evaluation leaks, tokenizer) and take that run's split. Records: 5055 (train 4800, valid 255). New records listing `unleashed.class`: 61, `unleashed.match`: 42. The records v1.1 left out of v1 are in `excluded.tsv`.
Specification: spec-v4. Seed: 1.

| Dialect | Task type | Class | Train | Valid |
|---|---|---|---|---|
| delphi | convert | fpc-approx | 77 | 4 |
| delphi | extend | fpc-approx | 130 | 8 |
| delphi | fix | fpc-approx | 146 | 7 |
| delphi | unit | fpc-approx | 89 | 5 |
| delphi | write | fpc-approx | 468 | 24 |
| fpc-delphi | convert | compiled-run | 83 | 3 |
| fpc-delphi | extend | compiled-run | 138 | 7 |
| fpc-delphi | fix | compiled-run | 138 | 8 |
| fpc-delphi | unit | compiled-run | 89 | 5 |
| fpc-delphi | write | compiled-run | 468 | 24 |
| objfpc | convert | compiled-run | 84 | 3 |
| objfpc | extend | compiled-run | 143 | 8 |
| objfpc | fix | compiled-run | 144 | 6 |
| objfpc | unit | compiled-run | 98 | 5 |
| objfpc | write | compiled-run | 478 | 27 |
| oxygene | convert | compiled-run | 101 | 5 |
| oxygene | extend | compiled-run | 154 | 8 |
| oxygene | fix | compiled-run | 158 | 8 |
| oxygene | unit | compiled-run | 98 | 5 |
| oxygene | write | compiled-run | 535 | 28 |
| unleashed | convert | compiled-run | 95 | 7 |
| unleashed | extend | compiled-run | 153 | 5 |
| unleashed | fix | compiled-run | 145 | 11 |
| unleashed | unit | compiled-run | 90 | 5 |
| unleashed | write | compiled-run | 498 | 29 |
