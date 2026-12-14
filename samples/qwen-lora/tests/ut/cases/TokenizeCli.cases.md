# UT cases — unit TokenizeCli (T05b3)

| Case ID | Title | Target function | Input (short) | Expected result | Notes |
|---|---|---|---|---|---|
| UT-TokenizeCli-001 | | | MODEL, a file `hello world<|im_end|>` | exit 0; out `259 264 267`; err none |
| UT-TokenizeCli-002 | | | MODEL, an empty file | exit 0; out one empty line |
| UT-TokenizeCli-003 | | | `--jsonl`, lines `{"id":"a","text":"hello"}`, `{"text":"aaa"}`, empty, `{"id":"c","text":"<think>x"}` | exit 0; out `a\t259`, `2\t265 97`, `c\t268 120` |
| UT-TokenizeCli-004 | | | `--jsonl`, `{"text":"é あ"}` | exit 0; out `1\t195 169 32 227 129 130` |
| UT-TokenizeCli-005 | | | `--jsonl`, the same text as raw UTF-8 (`#$C3#$A9 #$E3#$81#$82`) | the same as 004 |
| UT-TokenizeCli-006 | | | no arguments | exit 2; err `Usage: qlora_tokenize [--jsonl] MODEL FILE` | T28: the usage is now two lines; line 1 is unchanged, line 2 is `       qlora_tokenize --check REF MODEL DATA...` |
| UT-TokenizeCli-007 | | | MODEL only | exit 2; the usage line | T28: the usage is now two lines; line 1 is unchanged, line 2 is `       qlora_tokenize --check REF MODEL DATA...` |
| UT-TokenizeCli-008 | | | MODEL, FILE, `x` | exit 2; the usage line | T28: the usage is now two lines; line 1 is unchanged, line 2 is `       qlora_tokenize --check REF MODEL DATA...` |
| UT-TokenizeCli-009 | | | `--x`, MODEL, FILE | exit 2; the usage line | T28: the usage is now two lines; line 1 is unchanged, line 2 is `       qlora_tokenize --check REF MODEL DATA...` |
| UT-TokenizeCli-010 | | | a missing model file | exit 1; err starts with `qlora_tokenize: ` and names the path |
| UT-TokenizeCli-011 | | | a missing text file | exit 1; err names the path |
| UT-TokenizeCli-012 | | | model written with model `llama` | exit 1; err `qlora_tokenize: tokenizer: model llama, expected gpt2` |
| UT-TokenizeCli-013 | | | pre `llama3` | exit 1; err `qlora_tokenize: tokenizer: pre llama3, expected qwen35` |
| UT-TokenizeCli-014 | | | merges omitted | exit 1; err `qlora_tokenize: tokenizer: key tokenizer.ggml.merges missing` |
| UT-TokenizeCli-015 | | | `--jsonl`, lines `{"text":"x"}`, `not json` | exit 1; out `1\t120`; err starts with `qlora_tokenize: line 2: not JSON (` |
| UT-TokenizeCli-016 | | | `--jsonl`, `{"text": 5}` | exit 1; err `qlora_tokenize: line 1: no string "text"` |
| UT-TokenizeCli-017 | | | `--jsonl`, `"["text"]"` | exit 1; err `qlora_tokenize: line 1: no string "text"` |
| UT-TokenizeCli-018 | | | a file `ok#$FF` | exit 1; err `qlora_tokenize: invalid UTF-8 at byte 3` |
| UT-TokenizeCli-019 | | | after `SetCurrentDir(Dir)` (restore it in a `finally`): `tiny.gguf`, `a.txt` (bare names) | exit 0; out `259 264 267` |
| UT-TokenizeCli-020 | | | `-x`, FILE (two arguments) | exit 2; err `Usage: qlora_tokenize [--jsonl] MODEL FILE` | T28: the usage is now two lines; line 1 is unchanged, line 2 is `       qlora_tokenize --check REF MODEL DATA...` |
| UT-TokenizeCli-021 | check: match | RunTokenizeCLI | `--check REF MODEL DATA`; REF `{"id":"a","prompt":[259],"answer":[120]}`; DATA `{"id":"a","prompt":"hello","answer":"x","dialect":"k"}` without a final LF | exit 0; out exactly `checked 1 records in 1 files: 1 match, 0 mismatch, 0 no reference`; err none | T28; other keys ignored |
| UT-TokenizeCli-022 | check: prompt differs | RunTokenizeCLI | as 021, REF prompt `[260]` | exit 1; out `DATA\ta\tprompt` then `checked 1 records in 1 files: 0 match, 1 mismatch, 0 no reference`; err none | T28; DATA is the path as given |
| UT-TokenizeCli-023 | check: answer differs | RunTokenizeCLI | as 021, REF answer `[121]` | exit 1; out `DATA\ta\tanswer`, summary 0 match, 1 mismatch | T28 |
| UT-TokenizeCli-024 | check: both differ | RunTokenizeCLI | as 021, REF prompt `[260]`, answer `[121]`; also a REF array shorter (`[]`) and longer (`[259,1]`) than the encoding | exit 1; out `DATA\ta\tprompt+answer`, summary 0 match, 1 mismatch (lengths compared too: a prompt `[259,1]` gives `prompt`, an answer `[]` gives `answer`) | T28; three DATA records a, b, c |
| UT-TokenizeCli-025 | check: no reference | RunTokenizeCLI | REF holds only id `a`; DATA id `b` | exit 1; out `DATA\tb\tno reference`, summary `checked 1 records in 1 files: 0 match, 0 mismatch, 1 no reference` | T28 |
| UT-TokenizeCli-026 | check: first REF line of an id (right, then wrong) | RunTokenizeCLI | REF two lines for `a`: correct, then a wrong one | exit 0; summary `1 match` only | T28 |
| UT-TokenizeCli-027 | check: first REF line of an id (wrong, then right) | RunTokenizeCLI | REF two lines for `a`: prompt `[260]`, then the correct one | exit 1; out `DATA\ta\tprompt`, summary 0 match, 1 mismatch | T28 |
| UT-TokenizeCli-028 | check: several DATA files | RunTokenizeCLI | DATA files `d1.jsonl` (record a matches), `d2.jsonl` (record b answer differs, record c no reference); paths absolute as given | exit 1; out `<d2>\tb\tanswer`, `<d2>\tc\tno reference`, summary `checked 3 records in 2 files: 1 match, 1 mismatch, 1 no reference` | T28; FILE is d2's path as given |
| UT-TokenizeCli-029 | check: the same id twice in DATA | RunTokenizeCLI | DATA records `a` (hello, x) then `a` (prompt `x`, answer `x`); REF for `a` hello, x | exit 1; out `DATA\ta\tprompt`, summary `checked 2 records in 1 files: 1 match, 1 mismatch, 0 no reference` | T28; each occurrence checked |
| UT-TokenizeCli-030 | check: blank lines | RunTokenizeCLI | REF and DATA with empty lines at the start, between and at the end | exit 0; summary `checked 2 records in 1 files: 2 match, 0 mismatch, 0 no reference` | T28 |
| UT-TokenizeCli-031 | check: CRLF | RunTokenizeCLI | REF and DATA lines end in CR LF; one DATA record differs in the answer | exit 1; out `DATA\ta\tanswer`, summary `checked 2 records in 1 files: 1 match, 1 mismatch, 0 no reference` (the id printed without CR) | T28 |
| UT-TokenizeCli-032 | check: empty DATA file | RunTokenizeCLI | DATA with 0 bytes | exit 0; out exactly `checked 0 records in 1 files: 0 match, 0 mismatch, 0 no reference` | T28 |
| UT-TokenizeCli-033 | check: empty REF file | RunTokenizeCLI | REF with 0 bytes, DATA one record | exit 1; out `DATA\ta\tno reference`, summary 1 no reference | T28 |
| UT-TokenizeCli-034 | check: mixed counts and order | RunTokenizeCLI | DATA records a (ok), b (answer differs), c (no reference), d (ok), e (prompt differs) | exit 1; out `DATA\tb\tanswer`, `DATA\tc\tno reference`, `DATA\te\tprompt`, summary `checked 5 records in 1 files: 2 match, 2 mismatch, 1 no reference` | T28; lines in record order |
| UT-TokenizeCli-035 | check: ids compared literally | RunTokenizeCLI | REF id `A`; DATA id `a` | exit 1; out `DATA\ta\tno reference`, summary 1 no reference | T28 |
| UT-TokenizeCli-036 | check: usage, `--check` alone | RunTokenizeCLI | `--check` | exit 2; out none; err exactly the two usage lines | T28 |
| UT-TokenizeCli-037 | check: usage, no DATA | RunTokenizeCLI | `--check`, REF, MODEL | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-038 | check: usage, `--jsonl --check` | RunTokenizeCLI | `--jsonl`, `--check`, REF, MODEL, DATA | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-039 | check: usage, `-x` after DATA | RunTokenizeCLI | `--check`, REF, MODEL, DATA, `-x` | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-040 | check: usage, `-x` in place of REF | RunTokenizeCLI | `--check`, `-x`, MODEL, DATA | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-041 | check: usage, `-x` in place of MODEL | RunTokenizeCLI | `--check`, REF, `-x`, DATA | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-042 | check: usage, `--check` not first | RunTokenizeCLI | MODEL, `--check`, REF, DATA | exit 2; the two usage lines | T28 |
| UT-TokenizeCli-043 | check: missing REF | RunTokenizeCLI | REF path of a file that does not exist | exit 1; out none (no summary); err one line starting `qlora_tokenize: ` and naming the path | T28 |
| UT-TokenizeCli-044 | check: missing MODEL | RunTokenizeCLI | MODEL path of a missing file | exit 1; out none; err one line `qlora_tokenize: ` naming the path | T28 |
| UT-TokenizeCli-045 | check: missing DATA after a checked file | RunTokenizeCLI | `d1.jsonl` (one mismatching record), then a missing `d2.jsonl` | exit 1; out only `<d1>\ta\tprompt` (kept, no summary); err one line naming d2's path | T28 |
| UT-TokenizeCli-046 | check: REF line not JSON | RunTokenizeCLI | REF: an empty line, then `not json`; DATA with one record | exit 1; out none; err starts `qlora_tokenize: REF line 2: not JSON (` | T28; blank lines are counted |
| UT-TokenizeCli-047 | check: REF line not an object | RunTokenizeCLI | REF line 1 `[1]` | exit 1; err `qlora_tokenize: REF line 1: not an object` | T28 |
| UT-TokenizeCli-048 | check: REF without id | RunTokenizeCLI | REF line 1 `{"prompt":[1],"answer":[2]}` | exit 1; err `qlora_tokenize: REF line 1: no string "id"` | T28 |
| UT-TokenizeCli-049 | check: REF id not a string | RunTokenizeCLI | REF line 1 `{"id":5,"prompt":[1],"answer":[2]}` | exit 1; err `qlora_tokenize: REF line 1: no string "id"` | T28 |
| UT-TokenizeCli-050 | check: REF without prompt | RunTokenizeCLI | REF line 1 a good record, line 2 `{"id":"b","answer":[2]}` | exit 1; err `qlora_tokenize: REF line 2: no integer array "prompt"` | T28 |
| UT-TokenizeCli-051 | check: REF prompt with a non-integer element | RunTokenizeCLI | REF `{"id":"a","prompt":[1,"x"],"answer":[2]}` | exit 1; err `qlora_tokenize: REF line 1: no integer array "prompt"` | T28 |
| UT-TokenizeCli-052 | check: REF prompt with a float | RunTokenizeCLI | REF `{"id":"a","prompt":[1.5],"answer":[2]}` | exit 1; err `qlora_tokenize: REF line 1: no integer array "prompt"` | T28 |
| UT-TokenizeCli-053 | check: REF without answer | RunTokenizeCLI | REF `{"id":"a","prompt":[1]}` | exit 1; err `qlora_tokenize: REF line 1: no integer array "answer"` | T28 |
| UT-TokenizeCli-054 | check: REF answer not an array | RunTokenizeCLI | REF `{"id":"a","prompt":[1],"answer":"x"}` | exit 1; err `qlora_tokenize: REF line 1: no integer array "answer"` | T28 |
| UT-TokenizeCli-055 | check: DATA line not JSON | RunTokenizeCLI | DATA line 1 a mismatching record, line 2 `not json` | exit 1; out only `<DATA>\ta\tprompt` (kept, no summary); err starts `qlora_tokenize: <DATA> line 2: not JSON (` | T28 |
| UT-TokenizeCli-056 | check: DATA line not an object | RunTokenizeCLI | DATA line 1 `"a"` | exit 1; err `qlora_tokenize: <DATA> line 1: not an object` | T28 |
| UT-TokenizeCli-057 | check: DATA without id | RunTokenizeCLI | DATA `{"prompt":"hello","answer":"x"}` | exit 1; err `qlora_tokenize: <DATA> line 1: no string "id"` | T28 |
| UT-TokenizeCli-058 | check: DATA id not a string | RunTokenizeCLI | DATA `{"id":7,"prompt":"hello","answer":"x"}` | exit 1; err `... line 1: no string "id"` | T28 |
| UT-TokenizeCli-059 | check: DATA without prompt | RunTokenizeCLI | DATA `{"id":"a","answer":"x"}` | exit 1; err `... line 1: no string "prompt"` | T28 |
| UT-TokenizeCli-060 | check: DATA prompt not a string | RunTokenizeCLI | DATA `{"id":"a","prompt":5,"answer":"x"}` | exit 1; err `... line 1: no string "prompt"` | T28 |
| UT-TokenizeCli-061 | check: DATA without answer | RunTokenizeCLI | DATA `{"id":"a","prompt":"hello"}` | exit 1; err `... line 1: no string "answer"` | T28 |
| UT-TokenizeCli-062 | check: DATA answer not a string | RunTokenizeCLI | DATA `{"id":"a","prompt":"hello","answer":[1]}` | exit 1; err `... line 1: no string "answer"` | T28 |
| UT-TokenizeCli-063 | check: invalid UTF-8 in a prompt | RunTokenizeCLI | DATA line 1 a mismatching record, line 2 prompt `ok#$FF` | exit 1; out only line 1's mismatch line (no summary); err `qlora_tokenize: invalid UTF-8 at byte 3` | T28; the tokenizer error of T05 |
| UT-TokenizeCli-064 | check: invalid UTF-8 in an answer | RunTokenizeCLI | DATA answer `ok#$FF` | exit 1; out none; err `qlora_tokenize: invalid UTF-8 at byte 3` | T28 |
| UT-TokenizeCli-065 | check: tokenizer error of the model | RunTokenizeCLI | MODEL written with model `llama` | exit 1; out none; err `qlora_tokenize: tokenizer: model llama, expected gpt2` | T28 |
| UT-TokenizeCli-066 | check: bare names | RunTokenizeCLI | after `SetCurrentDir(Dir)`: `--check ref.jsonl tiny.gguf d.jsonl`; the record differs in the answer | exit 1; out `d.jsonl\ta\tanswer`, summary 0 match, 1 mismatch | T28; FILE printed as the bare name |
| UT-TokenizeCli-067 | check: relative paths | RunTokenizeCLI | after `SetCurrentDir(Dir)`: `--check ./ref.jsonl ./tiny.gguf sub/d.jsonl` | exit 0; summary `1 match` | T28 |
| UT-TokenizeCli-068 | check: special tokens and non-ASCII | RunTokenizeCLI | DATA prompt `hello world<|im_end|>` answer `é あ` (raw UTF-8); another record `<think>x` / `é あ`; REF `[259,264,267]`/`[195,169,32,227,129,130]` and `[268,120]`/the same | exit 0; summary `2 match` | T28; ids as in 001, 003, 004 |
| UT-TokenizeCli-069 | check: JSON escapes | RunTokenizeCLI | DATA answer written `é あ`, prompt with `\n` (`a\nb`); REF as 068's answer and the encoding of `a` LF `b` | exit 0; summary `1 match` | T28; the text compared is the decoded string |
