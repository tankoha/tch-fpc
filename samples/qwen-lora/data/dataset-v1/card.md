# Data set card

Raw records: 5451. Accepted: 5419 (train 5147, valid 272). Rejected: 32. Yield: 99.4 %.
Specification: spec-v4. Seed: 1. Valid: 5 % per dialect × task type. Tokenizer check: QwenTokenizer against ref-tokens.jsonl.

| Dialect | Task type | Class | Train | Valid |
|---|---|---|---|---|
| delphi | convert | fpc-approx | 98 | 5 |
| delphi | extend | fpc-approx | 150 | 8 |
| delphi | fix | fpc-approx | 152 | 8 |
| delphi | unit | fpc-approx | 95 | 5 |
| delphi | write | fpc-approx | 507 | 27 |
| fpc-delphi | convert | compiled-run | 100 | 5 |
| fpc-delphi | extend | compiled-run | 150 | 8 |
| fpc-delphi | fix | compiled-run | 151 | 8 |
| fpc-delphi | unit | compiled-run | 100 | 5 |
| fpc-delphi | write | compiled-run | 506 | 27 |
| objfpc | convert | compiled-run | 100 | 5 |
| objfpc | extend | compiled-run | 150 | 8 |
| objfpc | fix | compiled-run | 152 | 8 |
| objfpc | unit | compiled-run | 101 | 5 |
| objfpc | write | compiled-run | 507 | 27 |
| oxygene | convert | compiled-run | 101 | 5 |
| oxygene | extend | compiled-run | 154 | 8 |
| oxygene | fix | compiled-run | 158 | 8 |
| oxygene | unit | compiled-run | 98 | 5 |
| oxygene | write | compiled-run | 535 | 28 |
| unleashed | convert | compiled-run | 105 | 6 |
| unleashed | extend | compiled-run | 162 | 9 |
| unleashed | fix | compiled-run | 163 | 9 |
| unleashed | unit | compiled-run | 105 | 6 |
| unleashed | write | compiled-run | 547 | 29 |

| Reject reason | Count |
|---|---|
| dialect | 7 |
| near-duplicate | 25 |
