# Data set card

Raw records: 5382. Accepted: 5354 (train 5086, valid 268). Rejected: 28. Yield: 99.5 %.
Specification: spec-v4. Seed: 1. Valid: 5 % per dialect × task type. Tokenizer check: QwenTokenizer against ref-tokens.jsonl.

| Dialect | Task type | Class | Train | Valid |
|---|---|---|---|---|
| delphi | convert | fpc-approx | 98 | 5 |
| delphi | extend | fpc-approx | 150 | 8 |
| delphi | fix | fpc-approx | 151 | 8 |
| delphi | unit | fpc-approx | 95 | 5 |
| delphi | write | fpc-approx | 503 | 26 |
| fpc-delphi | convert | compiled-run | 100 | 5 |
| fpc-delphi | extend | compiled-run | 150 | 8 |
| fpc-delphi | fix | compiled-run | 151 | 8 |
| fpc-delphi | unit | compiled-run | 100 | 5 |
| fpc-delphi | write | compiled-run | 503 | 27 |
| objfpc | convert | compiled-run | 100 | 5 |
| objfpc | extend | compiled-run | 150 | 8 |
| objfpc | fix | compiled-run | 151 | 8 |
| objfpc | unit | compiled-run | 101 | 5 |
| objfpc | write | compiled-run | 503 | 26 |
| oxygene | convert | compiled-run | 100 | 5 |
| oxygene | extend | compiled-run | 149 | 8 |
| oxygene | fix | compiled-run | 151 | 8 |
| oxygene | unit | compiled-run | 98 | 5 |
| oxygene | write | compiled-run | 500 | 26 |
| unleashed | convert | compiled-run | 105 | 6 |
| unleashed | extend | compiled-run | 162 | 9 |
| unleashed | fix | compiled-run | 163 | 9 |
| unleashed | unit | compiled-run | 105 | 6 |
| unleashed | write | compiled-run | 547 | 29 |

| Reject reason | Count |
|---|---|
| dialect | 7 |
| near-duplicate | 21 |
