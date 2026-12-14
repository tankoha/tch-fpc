# T28 External Design: The Tokenizer Check on the Training Side (`qlora_tokenize --check`)

## Purpose

Until T28 the data set builder `qlora_dataset` (T19) had an optional check:
with `--model GGUF --ref-tokens REF` it encoded every record's `prompt` and
`answer` with `QwenTokenizer` and rejected a record whose token ids differ
from a reference made by the bundled `llama-server`'s `/tokenize`
(reasons `tokenizer` and `tokenizer: no reference`). Data sets v1–v1.2 were
built with it; no record was rejected by it.

The check belongs to training a Qwen model, not to the data: a data set is
made once and may be trained on by other models. tch-fpc DESIGN 8.21 moves
the data work to the repository `pascal-dialects-sft`; the builder there
loses the check (and `GgufFile`, `GgufQuant`, `QwenTokenizer`), and its
card says "Tokenizer check: by the training side". T28 gives tch-fpc that
check as a step before training: a new mode of `qlora_tokenize`.

User decision (2026-12-13, DESIGN 8.21 question 4; 2026-12-14 for the
form): the check moves to tch-fpc's training side, in `qlora_tokenize`'s
CLI.

## Command Line

```
qlora_tokenize [--jsonl] MODEL FILE                (T05, unchanged)
qlora_tokenize --check REF MODEL DATA [DATA...]    (T28)
```

- `--check` must be the first argument. Then `REF`, `MODEL` and at least
  one `DATA` file. Any other argument that starts with `-` (also `--jsonl`
  together with `--check`) is a usage error.
- `REF`: JSONL, one object per line: `{"id": S, "prompt": [ints],
  "answer": [ints]}` (the format of `tests/ita/T19/ref-tokens.jsonl`, made
  by `tests/ita/T28/make-ref.bb`). Blank lines are skipped. When an id has
  several lines, **the first line counts** (as in `qlora_dataset`).
- `MODEL`: the GGUF whose tokenizer is checked (the model to be trained).
- `DATA`: JSONL data set files (`train.jsonl`, `valid.jsonl`, or raw
  records). Every non-blank line is an object with string `id`, `prompt`
  and `answer`; other keys are ignored. All files are checked against the
  same reference; the same id in several places is checked each time.
- Paths may be absolute, relative or bare names (relative to the current
  directory).

## Behaviour

For every record of every DATA file, in file order then line order:

1. Look up the record's id in REF. Not there: the record is
   `no reference`.
2. Otherwise encode `prompt` and `answer` with `TQwenTokenizer.Encode`
   (the text as UTF-8 bytes, special tokens parsed, no BOS/EOS added: the
   same call as `qlora_dataset` and T05's JSONL mode) and compare each with
   the reference's array, element for element and in length.
3. Both equal: the record matches (nothing printed). Otherwise the record is
   a mismatch of `prompt`, `answer` or `prompt+answer`.

### Output (stdout)

One line per record that does not match, in the order checked:

```
FILE<TAB>ID<TAB>REASON
```

`FILE` as given on the command line; `REASON` one of `prompt`, `answer`,
`prompt+answer`, `no reference`. Then always one summary line:

```
checked N records in F files: M match, X mismatch, Y no reference
```

(`N = M + X + Y`; `F` the number of DATA arguments; the words do not change
with the numbers: `1 files`.)

### Exit Codes

- **0**: every record matches (also when the files hold no record).
- **1**: at least one mismatch or `no reference` (the lines and the summary
  are printed), or an error (below; then no summary line).
- **2**: usage error.

### Errors (exit 1, stderr, prefix `qlora_tokenize: `, nothing more is checked)

- a missing or unreadable REF, MODEL or DATA file (the message names the path);
- the tokenizer errors of T05 (`tokenizer: ...`, `invalid UTF-8 at byte K`);
- `REF line L: <why>`: a non-blank REF line that is not JSON, not an object,
  or lacks a string `id` or an integer array `prompt` or `answer`;
- `<DATA> line L: <why>`: a non-blank DATA line that is not JSON, not an
  object, or lacks a string `id`, `prompt` or `answer`.

Lines are counted from 1, blank lines included. Records printed before an
error in a DATA file stay printed.

### Usage

The usage text has two lines; the first is T05's, unchanged:

```
Usage: qlora_tokenize [--jsonl] MODEL FILE
       qlora_tokenize --check REF MODEL DATA...
```

It is printed (stderr, exit 2) for every usage error of either mode.

## Unchanged

- T05's modes (plain and `--jsonl`): output, errors and exit codes.
- `QwenTokenizer`, `GgufFile`: no change.

## Making the Reference

`tests/ita/T28/make-ref.bb PORT RAW OUT [--plant]` (copied from the T19 ITa,
which leaves tch-fpc with S5): posts every record's `prompt` and `answer` to
a running `llama-server`'s `/tokenize` (special tokens parsed, no BOS) and
writes one REF line per record. The user starts `llama-server` (CPU is
enough) with the model to be trained. The references of data sets v1–v1.2
(27B) are in `work/dataset-v1/ref-tokens.jsonl` and
`work/dataset-v1.2/ref-tokens.jsonl` (git-ignored).

## Out of Scope

- Rejecting or rewriting records: the check reports; the data set is fixed
  in `pascal-dialects-sft`.
- Starting `llama-server`.
- `qlora_train` running the check itself.

## Acceptance

The ITa of T28 (`tests/ita/cases/T28-ita.cases.md`, `tests/ita/T28-run.sh`):
on the T19 ITa's records and reference with the rehearsal model, exactly the
planted mismatch (`x-tokenizer`, `answer`) and the second record of the
duplicate id `o1` (`prompt+answer`, since the first reference line counts)
are reported; a reference without `o2` gives `no reference`; without the
two the check exits 0; usage and errors as above; T05's ITa passes; and data
set v1.2 (from `pascal-dialects-sft`) against its 27B reference: all 5 055
records match. The UT gate passes.
