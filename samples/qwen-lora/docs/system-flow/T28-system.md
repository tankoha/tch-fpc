# T28 System Flow: The Tokenizer Check on the Training Side

## Before and After

```
Before T28 (tch-fpc, data sets v1–v1.2)
  raw.jsonl ──► qlora_dataset --model GGUF --ref-tokens REF ... ──► data set
                   (rejects records whose tokens differ: tokenizer)

After T28 and S5 (DESIGN 8.21)
  pascal-dialects-sft:  raw.jsonl ──► qlora_dataset ... ──► data/<family>/dataset-*/
                        (no tokenizer check; card: "by the training side")
  tch-fpc (training):
     llama-server (MODEL) ◄── tests/ita/T28/make-ref.bb ── data set ──► REF
     qlora_tokenize --check REF MODEL train.jsonl valid.jsonl
        exit 0 ──► qlora_train MODEL train.jsonl ...
        exit 1 ──► stop; the lines name file, id and part
```

## Flow of `--check`

```
RunTokenizeCLI(args)
  ├─ args[0] = '--check'?  no ──► T05 modes (unchanged)
  ├─ count < 4, or another '-' argument ──► usage (2 lines), exit 2
  ├─ read REF: id → (prompt ids, answer ids), first line of an id
  │     bad line ──► 'qlora_tokenize: REF line L: ...', exit 1
  ├─ open MODEL: TGgufFile → TQwenTokenizer (T05)
  ├─ for each DATA, each non-blank line:
  │     bad line ──► 'qlora_tokenize: <DATA> line L: ...', exit 1
  │     id not in REF ──► 'FILE\tID\tno reference'
  │     Encode(prompt), Encode(answer) vs REF ──► 'FILE\tID\tprompt|answer|prompt+answer'
  ├─ 'checked N records in F files: M match, X mismatch, Y no reference'
  └─ exit 0 when X = Y = 0, else 1
```

## Components

| Component | Change |
|---|---|
| `src/TokenizeCli.pas` (`RunTokenizeCLI`) | the `--check` mode; usage text gets its second line |
| `src/qlora_tokenize.pas` | none (forwards) |
| `QwenTokenizer`, `GgufFile` | none |
| `tests/ita/T28/make-ref.bb` | copy of `tests/ita/T19/make-ref.bb` (T19's ITa leaves with S5) |

## Unit Tests

`tests/ut/TokenizeCli_test.pas` with the tiny GGUF of T05's UT
(`TokenizerFixture`): REF and DATA files written by the test. Rows for:
match; each reason; first REF line of an id; several DATA files; the same
id twice; blank lines; CRLF; each usage error (also `--jsonl --check`, and
that T05's usage cases still see the first line unchanged); each error
(missing files named, bad REF and DATA lines with their line numbers,
the T05 tokenizer errors); bare and relative names; empty DATA file; the
summary line with zero counts.

## ITa

`tests/ita/T28-run.sh` (written by the harness owner; agents run it and do
not change it) runs the built `qlora_tokenize` from a fresh directory
outside the project with bare names, on the T19 ITa's records and reference
(copied to `tests/ita/T28/`) and the rehearsal model, then on data set
v1.2 from `pascal-dialects-sft` with the 27B and its reference. See
`tests/ita/cases/T28-ita.cases.md`.
