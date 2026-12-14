# TokenizeCli `--check` Flow Diagram (T28)

## Dispatch

```mermaid
flowchart TD
    A[RunTokenizeCLI args] --> B{args 0 = --check?}
    B -- no --> T05[T05 modes unchanged; usage errors print 2 lines]
    B -- yes --> C{fewer than 4 args, or a - argument after --check?}
    C -- yes --> U[stderr: 2 usage lines, exit 2]
    C -- no --> D[RunCheck]
```

## RunCheck

```mermaid
sequenceDiagram
    participant CLI as RunCheck
    participant Ref as LoadRef
    participant Tok as TQwenTokenizer
    participant Out as AOut / AErr

    CLI->>Ref: REF path
    Ref-->>CLI: ids -> prompt ids, answer ids (first line of an id)
    Note over Ref,Out: bad REF line: raise 'REF line L: why'
    CLI->>Tok: open MODEL (TGgufFile, Create)
    loop each DATA file, each non-blank line
        CLI->>CLI: ParseObject, id / prompt / answer strings
        Note over CLI,Out: bad line: raise 'DATA line L: why'
        alt id not in REF
            CLI->>Out: FILE TAB ID TAB no reference
        else
            CLI->>Tok: Encode(prompt), Encode(answer)
            CLI->>CLI: SameIds against the reference
            CLI->>Out: FILE TAB ID TAB prompt / answer / prompt+answer (if differing)
        end
    end
    CLI->>Out: checked N records in F files: M match, X mismatch, Y no reference
    Note over CLI: exit 0 if X = Y = 0, else 1
    Note over CLI,Out: any exception: 'qlora_tokenize: message' on AErr, exit 1, no summary
```

## Record Decision

```mermaid
stateDiagram-v2
    [*] --> Lookup
    Lookup --> NoReference: id not in REF
    Lookup --> Compare: id in REF
    Compare --> Match: prompt and answer equal
    Compare --> Prompt: only prompt differs
    Compare --> Answer: only answer differs
    Compare --> PromptAnswer: both differ
    NoReference --> [*]
    Match --> [*]
    Prompt --> [*]
    Answer --> [*]
    PromptAnswer --> [*]
```
