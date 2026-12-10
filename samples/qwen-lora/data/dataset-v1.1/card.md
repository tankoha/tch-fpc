# Data set card

Data set v1.1: data set v1 (5419 records: train 5147, valid 272) without the 449 records that the filter rejects with `--leak-check` (T24, 2026-12-10): heap blocks left unfreed at exit, or a memory error that heaptrc exposes. Records: 4970 (train 4723, valid 247). Train and valid splits as in v1. Oxygene records are not checked (.NET). The excluded ids with the filter's outcome are in `excluded.tsv`.
Specification: spec-v4. Seed: 1 (v1's splits).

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
| unleashed | convert | compiled-run | 88 | 6 |
| unleashed | extend | compiled-run | 140 | 4 |
| unleashed | fix | compiled-run | 133 | 9 |
| unleashed | unit | compiled-run | 82 | 4 |
| unleashed | write | compiled-run | 461 | 26 |

| Dialect | Excluded: leak | Excluded: memory error |
|---|---|---|
| delphi | 96 | 1 |
| fpc-delphi | 96 | 1 |
| objfpc | 67 | 0 |
| unleashed | 185 | 3 |
