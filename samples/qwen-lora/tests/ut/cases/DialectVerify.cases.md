# UT cases — `DialectVerify` (T06)

Rules: one fpcunit `TTest` method per row, method `UT_DialectVerify_NNN`.
`dialect` column tags which compiler dialect path the case exercises.
All "fake" tools are shell scripts written to `work/ut/bin` by the test setup.

Corrections 2026-11-17 (per `tasks/T06-facts.md`, corrected external design):
retired rows keep their old expectations verbatim; surviving rows read under the
corrected contracts. Legacy notation in surviving rows: `dialect-objfpc` ≙
`objfpc`, `dialect-unleashed` ≙ `unleashed`, `dialect-oxygene` ≙ `oxygene`,
surviving `dialect-delphi` rows mean `{$mode delphi}` ≙ `fpc-delphi`,
`RunWithLimit` ≙ `RunLimited`, `DialectValidateMain` ≙ `VerifyMain`.
New sequential cases 052+ cover the corrected behaviour.

| case ID | target function | dialect | branch / viewpoint | input | expected result |
|---|---|---|---|---|---|
| UT-DialectVerify-001 | DetectDialect | objfpc | `{$MODE OBJFPC}` literal hit | `{$mode objfpc}{$H+}` | `dialect-objfpc` |
| UT-DialectVerify-002 | DetectDialect | delphi | `{$MODE DELPHI}` hit, case-insensitive | text containing `{$MODE Delphi}` | `dialect-delphi` |
| UT-DialectVerify-003 | DetectDialect | unleashed | `{$MODE UNLEASHED}` hit | text containing `{$MODE UNLEASHED}` | `dialect-unleashed` |
| UT-DialectVerify-004 | [廃止] facts により `{$LIBRARYNAME}` の検出ルール廃止; Oxygene は「ファイルの先頭語が `namespace`」のみ (062/063) `{$LIBRARYNAME <name>}` hit | line `  {$LIBRARYNAME _}` | `dialect-oxygene` |
| UT-DialectVerify-005 | [廃止] 検出はファイル先頭語のみになったため、`// NAMESPACE` 行はもうヒットしない (062/063) `NAMESPACE` word-boundary hit | line starting `// NAMESPACE foo` | `dialect-oxygene` |
| UT-DialectVerify-006 | DetectDialect | objfpc | `NAMESPACE` embedded in longer word must NOT hit | line `// MYNAMESPACE foo` | `dialect-objfpc` |
| UT-DialectVerify-007 | DetectDialect | objfpc | no indicator at all → default | `program x; begin end.` | `dialect-objfpc` |
| UT-DialectVerify-008 | DetectDialect | delphi | earliest position wins | delphi line before objfpc line | `dialect-delphi` |
| UT-DialectVerify-009 | [廃止] facts により `QLORA_DELPHI_PATH` は不使用; `delphi` は `QLORA_FPC_UNLEASHED`+`fpc-approx` に (065) delphi without `QLORA_DELPHI_PATH` | DelphiPath=`''` | `Result=Fpc`, class=`fpc-approx` |
| UT-DialectVerify-010 | [廃止] `QLORA_DELPHI_PATH` 廃止 (065) delphi with `QLORA_DELPHI_PATH` set | DelphiPath=`/dq/comp` | `Result=/dq/comp`, class=`compiled-run` |
| UT-DialectVerify-011 | ChooseCompiler | unleashed | unleashed selection | env defaults | `Result=FpcUnleashed`, class=`compiled-run` |
| UT-DialectVerify-012 | ChooseCompiler | objfpc | objfpc selection | env defaults | `Result=Fpc`, class=`compiled-run` |
| UT-DialectVerify-013 | ChooseCompiler | oxygen | T22: oxygen 選択 (EBuild in the Elements flatpak) | `ChooseCompiler('oxygene', ReadEnvRec('', '', '/h'), Cls)` | `ExeSearch('flatpak')`; Cls `compiled-run` |
| UT-DialectVerify-014 | [廃止] コンパイラ不在は outcome `skipped` (失敗扱いしない) に (101) VerifyFile | objfpc | compiler path missing on disk | Fpc=`/no/such/fpc`, real `{$mode objfpc}` src | line class `static-only`, JSON `{}` |
| UT-DialectVerify-015 | [廃止] 存在しないパスは VerifyMain での usage エラー exit 2; VerifyFile は読み取れるソースを前提 (112) VerifyFile | objfpc | source file missing | non-existent src name | dialect `dialect-objfpc`, class `static-only`, JSON `{}` |
| UT-DialectVerify-016 | [廃止] outcome は TSV; 意図したエラー一致は `accepted` (098) VerifyFile | objfpc | compile fail + expect-error text found in log | `fcomp_bad` (3 error lines incl. `Identifier not found "brokenproc"`), src has `// expect-error: Identifier not found "brokenproc"` | `compiled=false`, `match="expect-error"`, no `exit_code`, no `timeout` |
| UT-DialectVerify-017 | [廃止] error_lines 方式廃止; `compile-error` + 最初のエラー行 detail (097, 079) VerifyFile | delphi | compile fail, no expect-error → empty match + error_lines | `fcomp_bad`, DelphiPath set, src without expect-error | `match=""`, `error_lines` length 3, first triple `["error","f.pas:2","..."]` |
| UT-DialectVerify-018 | [廃止] detail は最初の `Error:`/`Fatal:` 行のみ (079) VerifyFile | objfpc | log > 10 error lines → first 10 only | `fcomp_many` (15 error lines) | `error_lines` length exactly 10, last is line 10's |
| UT-DialectVerify-019 | [廃止] outcome は `compiled-but-should-fail` (100) VerifyFile | objfpc | compile SUCCESS while expect-error present → defect path | `fcomp_ok`, src has expect-error comment | `compiled=true`, `match=""`, program not run (no exit_code, no timeout in JSON) |
| UT-DialectVerify-020 | [廃止] outcome 語彙変更; 一致は `accepted` (092) VerifyFile | objfpc | run success, expected present, exact | `fexe_out` prints `ok\n`; expected file `ok\n` | `exit_code=0`, `match="exact"` |
| UT-DialectVerify-021 | [廃止] `.expected` なしは `no-expected` (094) VerifyFile | objfpc | run success, NO expected file → exact | `fexe_out`, no expected file | `match="exact"` (ITa-002 rule) |
| UT-DialectVerify-022 | [廃止] `partial` 廃止; バイト一致不一致は `wrong-output` (093) VerifyFile | objfpc | expected ⊂ actual → partial | expected `ok`, actual `ok-verbose` | `match="partial"` |
| UT-DialectVerify-023 | [廃止] `partial` 廃止 (093) VerifyFile | objfpc | actual ⊂ expected → partial | expected `ok-verbose`, actual `ok` | `match="partial"` |
| UT-DialectVerify-024 | [廃止] 不一致は `wrong-output` (093) VerifyFile | objfpc | no overlap → empty match | expected `foo`, actual `bar` | `match=""` |
| UT-DialectVerify-025 | [廃止] 非ゼロ終了は `run-error`, detail=終了コード (095) VerifyFile | unleashed | non-zero exit code still compared | `fexe_err1` (prints `boom`, exit 1), expected `boom` | `exit_code=1`, `match="exact"` (line exit = 1 overall) |
| UT-DialectVerify-026 | [廃止] `QLORA_TIMEOUT` 廃止; limit は `--timeout`/default 10 のみ; outcome `timeout`+detail=limit (096) VerifyFile | objfpc | run timeout | `fexe_sleep` (sleep 5), QLORA_TIMEOUT=1 | `timeout=true`, NO `exit_code` key, line good=false → `DialectValidateMain` exit 1 |
| UT-DialectVerify-027 | RunWithLimit | general | failed start → exception branch | `/no/such/binary arg` | `Started=False`, output contains `process error` |
| UT-DialectVerify-028 | RunWithLimit | general | clean start/read path | `/usr/bin/echo hello` | `Started=True`, `TimedOut=False`, output `hello`, exit 0 |
| UT-DialectVerify-029 | [廃止] CompareOutputs はバイト一致判定に; 空 vs 空 → `accepted` (092) CompareOutputs | general | expected file EMPTY + actual empty → exact | `''`/`''`, present=True | `exact` |
| UT-DialectVerify-030 | [廃止] 空 vs 非空は `wrong-output` (093) CompareOutputs | general | expected file EMPTY + actual non-empty → '' | `''`/`x`, present=True | `''` |
| UT-DialectVerify-031 | [廃止] TSV は 5 列 path dialect class outcome detail VerifyFile | objfpc | TSV line = 4 tab-separated cells, correct dialect/class | case-020 input | cells[1]=`dialect-objfpc`, cells[2]=`compiled-run`, cells[0]=src path |
| UT-DialectVerify-032 | [廃止] JSON 出力廃止 (TSV; facts) BuildOutcomeJSON | general | special chars escaped + field order | actual `a"b<TAB>c` | JSON contains `\"b\\tc`, order compiled→exit_code→stdout→expected→match→compiler_output |
| UT-DialectVerify-033 | [廃止] バイト一致のため CRLF vs LF は等価でない → `wrong-output` (093) CompareOutputs | general | CRLF stdout vs LF expected → exact | `ok\r\n` vs `ok\n` | `exact` |
| UT-DialectVerify-034 | [廃止] `--dir`/FILES モデル廃止; `PATH...` 混在引数 (111, 107) DialectValidateMain | general | `--dir` recursion + FILES order + exit 0 | dir with good `a.pas`, bad `sub/d.pas` | lines order = FILES then dir-sorted, exit code 1 (bad line) — and all-good variant exit 0 |
| UT-DialectVerify-035 | [廃止] `QLORA_TIMEOUT` 廃止; `--timeout` は default 10s に優先 (111, 096) DialectValidateMain | general | `--timeout` override beats QLORA_TIMEOUT | `--timeout 1`, `fexe_sleep` | `timeout=true` in outcome (1 s applied) |
| UT-DialectVerify-036 | DialectValidateMain | general | `--timeout` invalid (non-numeric) | `--timeout abc file.pas` | `False`, exit 2, usage line |
| UT-DialectVerify-037 | DialectValidateMain | general | unknown `--opt` | `--frobnicate a.pas` | `False`, exit 2, usage line |
| UT-DialectVerify-038 | ExtractExpectErrorText | general | directive present, capture text after colon | `// expect-error: broken proc` | `broken proc` |
| UT-DialectVerify-039 | [廃止] ExtractErrors トリプル方式廃止; detail は最初の `Error:`/`Fatal:` 行 (079) ExtractErrors | general | FPC-style Error/Fatal lines, col stripped | 2 `Error:` + 1 `Fatal:` line | 3 triples, `FileLine`=`f.pas:12` (no `,col`) |
| UT-DialectVerify-040 | [廃止] FirstCompilerErrorLine: 該当なし → `''` (080) ExtractErrors | general | non-matching lines ignored | compiler banner lines | `Length=0` |
| UT-DialectVerify-041 | [廃止] `--dir` 廃止; PATH なし → usage exit 2 (112) DialectValidateMain | general | `--dir` present but empty argv otherwise | `--dir ./emptydir` | `False`, exit 2, usage line (no target) |
| UT-DialectVerify-042 | [廃止] ReadEnvRec は `QLORA_FPC`/`QLORA_FPC_UNLEASHED` のみ (052-054) ReadEnvRec | general | all env vars set (PutEnv) | set 4 vars + override | all read from env, `TimeoutSec` from override |
| UT-DialectVerify-043 | [廃止] `QLORA_DELPHI_PATH`/`QLORA_TIMEOUT` 廃止; 残るデフォルトのみ (053) ReadEnvRec | general | all env vars unset → defaults | cleared env | `fpc`, `$HOME/unleashed/fpc/bin/fpc`, `''`, `2` |
| UT-DialectVerify-044 | [廃止] 期待ファイルは常に `<base>.expected`、拡張子指定なし (055/056) ExpectedPathFor | general | expected file exists / not | file present / absent | `<dir>/<base>.<ext>` / `''` |
| UT-DialectVerify-045 | [廃止] `.expected` は ReadTextFile 経由 (084/085) ReadExpectedFile | general | file read / missing | present / absent | content / `''` |
| UT-DialectVerify-046 | ExtractExpectErrorText | general | directive absent | text without `expect-error:` | `''` |
| UT-DialectVerify-047 | [廃止] `--expect` フラグ廃止; `.expected` は固定 (055/056) DialectValidateMain | general | `--expect` custom extension honored | `--expect want`, `<base>.want` file | expected found, `match="exact"` |
| UT-DialectVerify-048 | [廃止] detail 上限は 200 文字 (NormalizeDetail) (083) TruncateStr | general | long / short / exact length | 40/40/41 chars vs max 40 | truncated / identical / identical |
| UT-DialectVerify-049 | [廃止] ReadFileText → ReadTextFile (Boolean+text) (084/085) ReadFileText | general | readable file / missing file | file / non-path | content / `''` |
| UT-DialectVerify-050 | [廃止] 収集は `*.pas`/`*.dpr` のみ (`.pp` は対象外) (107) CollectPascalFiles | general | recursive, extension filter, empty dir, missing dir | nested `.pas`/`.pp`/`.dpr`/`.txt` | all pascal files sorted, `.txt` excluded |
| UT-DialectVerify-051 | SortStrings | general | n=0 / n=1 / n>1 unsorted | `['c','a','b']` etc. | sorted / unchanged / `[]` |
| UT-DialectVerify-052 | [廃止] ReadEnvRec は環境変数を読み不再、値を引数で渡す形に変更 (2.1; 新ケース 121) ReadEnvRec | general | `QLORA_FPC` 設定時はその値 | PutEnv `QLORA_FPC=/fp` | `Fpc='/fp'` |
| UT-DialectVerify-053 | [廃止] ReadEnvRec は環境変数を読み不再、値を引数で渡す形に変更 (2.1; 新ケース 122) ReadEnvRec | general | 両未設定 → デフォルト | env クリア, `AHomeDir='/h'` | `Fpc='fpc'`, `FpcUnleashed='/h/unleashed/fpc/bin/fpc'` |
| UT-DialectVerify-054 | [廃止] ReadEnvRec は環境変数を読み不再、値を引数で渡す形に変更 (2.1; 新ケース 123) ReadEnvRec | general | `QLORA_FPC_UNLEASHED` 設定時はその値 | PutEnv `=/up` | `FpcUnleashed='/up'` |
| UT-DialectVerify-055 | ExpectedPathFor | general | `.pas` ソース | `s/unit.pas` | `s/unit.expected` |
| UT-DialectVerify-056 | ExpectedPathFor | general | `.dpr` ソースにも `<base>.expected` (拡張子無視) | `s/main.dpr` | `s/main.expected` |
| UT-DialectVerify-057 | DetectDialect | fpc-delphi | `{$MODE DELPHI}` → 修正済み名前 | text containing `{$MODE Delphi}` | `fpc-delphi` |
| UT-DialectVerify-058 | DetectDialect | unleashed | `{$MODE UNLEASHED}` → 修正済み名前 | text containing `{$MODE UNLEASHED}` | `unleashed` |
| UT-DialectVerify-059 | DetectDialect | delphi | mode なし + ファイル名 `.dpr` (新ルール) | file `main.dpr`, text `program x;` | `delphi` |
| UT-DialectVerify-060 | DetectDialect | delphi | mode なし + `{$APPTYPE CONSOLE}` 行 (新ルール) | file `x.pas`, text with `{$APPTYPE CONSOLE}` line | `delphi` |
| UT-DialectVerify-061 | DetectDialect | objfpc | コメント内の `APPTYPE` は不算出 | text `// {$APPTYPE CONSOLE}` | `objfpc` |
| UT-DialectVerify-062 | DetectDialect | oxygen | ファイル先頭語 `namespace` (修正済みルール) | text first word `namespace` | `oxygene` |
| UT-DialectVerify-063 | DetectDialect | objfpc | 本文の `namespace` (先頭語でなく) は不算出 | text `program x; ... namespace foo;` | `objfpc` |
| UT-DialectVerify-064 | ChooseCompiler | fpc-delphi | `fpc-delphi` は `QLORA_FPC` | `Fpc='/fp'` | `Result='/fp'`, class=`compiled-run` |
| UT-DialectVerify-065 | ChooseCompiler | delphi | `delphi` は `QLORA_FPC_UNLEASHED`+`fpc-approx` (修正済み) | `FpcUnleashed='/up'` | `Result='/up'`, class=`fpc-approx` |
| UT-DialectVerify-066 | ChooseCompiler | — | 未知の dialect 名 (守衛ブランチ) | `'wat'` | `Result=''`, class=`''` |
| UT-DialectVerify-067 | BuildCompileCmdLine | objfpc | ベースフラグと順序 `-vew -l- -FE<out> -FU<out>` | paths set, AIsDelphi=False | 4 flags present in order, all quoted |
| UT-DialectVerify-068 | BuildCompileCmdLine | delphi | `-Mdelphiunicode -Manonymousfunctions -Mfunctionreferences -Minlinevars` | AIsDelphi=True | 4 `-M` switches present |
| UT-DialectVerify-069 | RewriteDelphiUnits | delphi | `System.SysUtils` → bare (uses 内) | `uses System.SysUtils;` | `uses SysUtils;` |
| UT-DialectVerify-070 | RewriteDelphiUnits | delphi | 9 単純ユニット全置換 | `System.SysUtils/Math/StrUtils/DateUtils/Classes/Types/Variants/TypInfo/Rtti` | all → bare names |
| UT-DialectVerify-071 | RewriteDelphiUnits | delphi | `System.Generics.Collections` → `Generics.Collections` | uses clause with it | `Generics.Collections;` |
| UT-DialectVerify-072 | RewriteDelphiUnits | delphi | 混合行の同時置換 | `System.SysUtils, System.Generics.Collections` | `SysUtils, Generics.Collections` |
| UT-DialectVerify-073 | RewriteDelphiUnits | delphi | 語境界: `XSystem.SysUtils` は不変 | text with `XSystem.SysUtils` | unchanged |
| UT-DialectVerify-074 | RewriteDelphiUnits | delphi | 語境界: `System.SysUtilsX` は不変 | text with `System.SysUtilsX` | unchanged |
| UT-DialectVerify-075 | RewriteDelphiUnits | delphi | `System.` なし → 不変 | `program x; begin end.` | unchanged |
| UT-DialectVerify-076 | ExtractExpectErrorText | general | 修正済み構文: 括弧 コメント | `{ bad call expect-error: broken proc }` | `broken proc` |
| UT-DialectVerify-077 | ExtractExpectErrorText | general | 複数ある → 最初 | 2 directive lines | first text only |
| UT-DialectVerify-078 | FirstCompilerErrorLine | general | 最初の `Error:` 行を返す | 3rd of 5 lines has `Error: ...` | that line |
| UT-DialectVerify-079 | FirstCompilerErrorLine | general | `Fatal:` 行は対象 | `Fatal: ...` line | that line |
| UT-DialectVerify-080 | FirstCompilerErrorLine | general | 該当なし → `''` | banner + notes only | `''` |
| UT-DialectVerify-081 | NormalizeDetail | general | タブ → スペース (facts) | `a<TAB>b` | `a b` |
| UT-DialectVerify-082 | NormalizeDetail | general | 上限 200: ちょうど 200 → 不変 | 200 chars | identical |
| UT-DialectVerify-083 | NormalizeDetail | general | 上限 200: 201 → 200 文字 | 201 chars | length exactly 200 |
| UT-DialectVerify-084 | ReadTextFile | general | 読み込み成功 | existing file | `True` + content |
| UT-DialectVerify-085 | ReadTextFile | general | 存在しない → False | non-path | `False`, text `''` |
| UT-DialectVerify-086 | IsPathUsable | general | 存在ファイル / 不在 | `f` / `/no/x` | `True` / `False` |
| UT-DialectVerify-087 | CompileStep | objfpc | コンパイル成功 → csOk + 実行可能 | fake fpc (exit 0, exe writes) | `csOk`, `AExePath='<out>/<name>'` |
| UT-DialectVerify-088 | CompileStep | objfpc | コンパイル失敗 → csFail | fake fpc (exit 3, 出力 `Error: ...`) | `csFail`, `AExePath=''`, log holds output |
| UT-DialectVerify-089 | CompileStep | general | タイムアウト → csTimeout | fake sleep 5, limit 1 | `csTimeout` |
| UT-DialectVerify-090 | CompileStep | general | コンパイラ不在 → csNoCompiler | `Fpc='/no/fpc'` | `csNoCompiler` |
| UT-DialectVerify-091 | CompileStep | delphi | delphi は書き換えコピーを `<out>` にコンパイル | fake fpc が引数・コピー内容をログ | 引数=`<out>/<name>`, copy holds `Generics.Collections` |
| UT-DialectVerify-092 | VerifyFile | objfpc | fake fpc+exe: ok 結果 → `accepted` | sample ok + `.expected` | line outcome `accepted`, `AOVOK=True` |
| UT-DialectVerify-093 | VerifyFile | objfpc | 出力不一致 → `wrong-output` | actual `bar`, expected `foo` | `wrong-output`, `AOVOK=False` |
| UT-DialectVerify-094 | VerifyFile | objfpc | `.expected` なし → `no-expected` | no expected file | `no-expected` |
| UT-DialectVerify-095 | VerifyFile | objfpc | 実行終了コード 3 → `run-error` | fake exe exit 3 | `run-error`, detail `3` |
| UT-DialectVerify-096 | VerifyFile | general | 実行タイムアウト (limit 1) → `timeout` | fake sleep 5, ATimeoutSec=1 | `timeout`, detail `1` |
| UT-DialectVerify-097 | VerifyFile | objfpc | コンパイル失敗+pitfall なし → `compile-error` | fake fpc fail | `compile-error`, detail = 最初の `Error:` 行 |
| UT-DialectVerify-098 | VerifyFile | objfpc | pitfall+エラー一致 → `accepted` | `{ expect-error: X }` + log `Error: ... X` | `accepted` |
| UT-DialectVerify-099 | VerifyFile | objfpc | pitfall+エラー不一致 → `wrong-error` | mismatch text | `wrong-error`, detail = 最初の `Error:` 行 |
| UT-DialectVerify-100 | VerifyFile | objfpc | pitfall ありでコンパイル成功 → `compiled-but-should-fail` | fake fpc ok + directive | `compiled-but-should-fail` |
| UT-DialectVerify-101 | VerifyFile | objfpc | コンパイラ不在 → `skipped` (失敗扱いせず) | `Fpc='/no/fpc'` | `skipped`, `AOVOK=True` |
| UT-DialectVerify-102 | VerifyFile | general | コンパイルハング → `skipped`, detail `timeout` | fake sleep, limit 1 | `skipped`, detail `timeout` |
| UT-DialectVerify-103 | VerifyFile | oxygen | T22: 先頭語 `namespace` → flatpak でビルド&実行 (static 検分廃止) | E := `OxyEnv('dv-103')`; `work/ut/dv-103/o.pas` = `namespace Demo; type T = class of object end; end.`; `VerifyFile(.., '', 10, E, '', OK)` | OK False; column 4 `compile-error`, 2 `oxygene`, 3 `compiled-run`, 5 `E: semicolon (;) expected, got "end" [Program.pas (1)]` |
| UT-DialectVerify-104 | VerifyFile | oxygen | T22: `oxygene` 強制、非 namespace ソース | E := `OxyEnv('dv-104')`; `work/ut/dv-104/p.pas` = `program p; begin end.`; `VerifyFile(.., 'oxygene', 10, E, '', OK)` | OK False; column 4 `compile-error` |
| UT-DialectVerify-105 | VerifyFile | delphi | forced dialect: `delphi` が `{$mode objfpc}` を上書き、`QLORA_FPC_UNLEASHED` 使用 | `--dialect delphi`, fake unleash fpc with `-M` | line dialect `delphi`, `accepted` |
| UT-DialectVerify-106 | VerifyFile | general | 2 ファイル連続 → 別々の fresh `<out>` | two ok samples, fake exe logs own path | both `accepted`, two distinct workdirs logged |
| UT-DialectVerify-107 | CollectPascalFiles | general | dir: `.pas`/`.dpr` のみ、`.pp`/`.txt` 除外、ソート | dir with 4 files | 2 files, sorted |
| UT-DialectVerify-108 | CollectPascalFiles | general | 大文字 `.DPR` も収集 | `UPPER.DPR` | collected |
| UT-DialectVerify-109 | IsGoodOutcome | general | accepted/static-ok/skipped → True | 3 outcomes | all `True` |
| UT-DialectVerify-110 | IsGoodOutcome | general | 残り 8 outcome → False | all others | all `False` |
| UT-DialectVerify-111 | VerifyMain | general | 混在引数 (file + dir) 両方検証 | `x.pas ./d` (good) | 2 lines, exit 0 |
| UT-DialectVerify-112 | VerifyMain | general | PATH なし → usage, exit 2 | `--timeout 5` only | `False`, exit 2, usage line |
| UT-DialectVerify-113 | VerifyMain | general | `--dialect` 不正値 → usage, exit 2 | `--dialect wat x.pas` | `False`, exit 2 |
| UT-DialectVerify-114 | VerifyMain | general | `--dialect delphi x.pas` 有効 | + fake unleash fpc | forced line, outcome decides exit |
| UT-DialectVerify-115 | VerifyMain | general | 同名 file 2 引数 → 2 行 | `x.pas x.pas` | 2 identical lines, exit per outcome |
| UT-DialectVerify-116 | VerifyMain | general | 良しと悪し混在 → exit 1 | good.x + bad.x | 2 lines, exit 1 |
| UT-DialectVerify-117 | VerifyMain | general | 全て `skipped` → exit 0 | no fpc in PATH, 1 src | 1 `skipped` line, exit 0 |
| UT-DialectVerify-118 | VerifyFile | objfpc | `.expected` 空 + 実行出力空 → バイト一致 → `accepted` (029 承継) | empty expected, empty stdout | `accepted` |
| UT-DialectVerify-119 | VerifyFile | objfpc | `.expected` 空 + 出力非空 → `wrong-output` (030 承継) | expected `''`, actual `x` | `wrong-output` |
| UT-DialectVerify-120 | VerifyFile | objfpc | CRLF stdout vs LF expected → バイト不一致 → `wrong-output` (033 承継) | expected `ok\n`, actual `ok\r\n` | `wrong-output` |
| UT-DialectVerify-121 | ReadEnvRec | general | `AFpc` 渡時はその値 (052 新形) | `ReadEnvRec('/fp','','/h')` | `Fpc='/fp'` |
| UT-DialectVerify-122 | ReadEnvRec | general | 両渡されず → デフォルト (053 新形, `AHome='/h'`) | `ReadEnvRec('','','/h')` | `Fpc='fpc'`, `FpcUnleashed='/h/unleashed/fpc/bin/fpc'` |
| UT-DialectVerify-123 | ReadEnvRec | general | `AFpcUnleashed` 渡時はその値 (054 新形) | `ReadEnvRec('','/up','/h')` | `FpcUnleashed='/up'` |
| UT-DialectVerify-124 | DetectDialect | objfpc | ファイル先頭語検出の前置き空白をスキップ (既定へ) | 先頭にスペースのテキスト `   hello world`、ファイル `f.pas` | `objfpc` |
| UT-DialectVerify-125 | DetectDialect | fpc-delphi | CRLF 改行の行でも mode 指示行を検出 | `{$MODE Delphi}` の CRLF 終了行 | `fpc-delphi` |
| UT-DialectVerify-126 | ExtractExpectErrorText | general | ディレクティブ文本後の CRLF は除去 | `// expect-error: broken proc` + CRLF 終了 | `broken proc` |
| UT-DialectVerify-127 | ExtractExpectErrorText | general | 長い単語に埋もれたマーカーは指令でない | `xexpect-error: broken proc` | `''` |
| UT-DialectVerify-128 | FirstCompilerErrorLine | general | CRLF 終了のエラー行も返す | 任意行 + CRLF で終わる `Error: boom` 行 | `Error: boom` |
| UT-DialectVerify-129 | ExpectedPathFor | general | ディレクトリ部分なし (裸ファイル名) | `unit.pas` | `unit.expected` |
| UT-DialectVerify-130 | IsPathUsable | general | 空パスは使用不可 | `''` | `False` |
| UT-DialectVerify-131 | IsPathUsable | general | 存在するが読めないファイル (read 権限なし) は False | `chmod 000` 済みのファイル | `False` |
| UT-DialectVerify-132 | CompileStep | delphi | delphi 書き換えでソースが読めない場合 → csFail | 存在しない `s.pas`, ADelphi=True | `csFail`, `AExePath=''` |
| UT-DialectVerify-133 | VerifyFile | objfpc | T06c: プログラムは **`<out>` 内で実行** — exe `s` は相対名 `data.txt` を読み取る。`data.txt` は fake fpc が exe と同じ `<out>` に書き出す (facts: "run the program inside `<out>`") | `s.pas` 最小; `s.expected = FROM-OWN-DIR`+`read-ok` (LF); カスタム fake fpc: `data.txt` → `<out>`, exe = `cat data.txt`/`echo read-ok` | `OK=True`; `accepted` (修正前は継承 cwd なので相対 `data.txt` 読込失敗 → `wrong-output`) |
| UT-DialectVerify-134 | RunVerifyCLI | general | T06c: `--help` は usage を出力し終了コード 0 を返す (VerifyMain の True パス) | `AArgs=['--help']`, `AEnv=ReadEnvRec('','','')`, 任意のワークルート | 戻り値 `0`; 標準出力に usage 文 |
| UT-DialectVerify-135 | RunVerifyCLI | general | T06c: 引数なしは usage + usage-error 分岐 (`if not VerifyMain` → `Result := 2`) | `AArgs=[]` (空配列), `AEnv=ReadEnvRec('','','')` | 戻り値 `2`; 標準出力非空 (usage 文) |
| UT-DialectVerify-136 | RunVerifyCLI | objfpc | T06c: 実ファイル 1 つ + fake fpc は `accepted` 行を出力し終了コード 0 を返す (VerifyMain が 0 で True を返すパス) | `s.pas` 最小; `WriteFakeFpc('echo ok')`; `AEnv.Fpc=<fake>`; `AArgs=['--dialect','objfpc','<s.pas 絶対パス>']` | 戻り値 `0`; 標準出力に `accepted` を含む 1 行 |
| UT-DialectVerify-140 | ExtractExpectErrorText | general | T06c2 BUG-001: 大文字小文字が混ざった pitfall 指示 → 文字の大小はそのまま保持 (ログ一致は大文字小文字区別、`grep -F` と同) | `{ expect-error: SyNtAx ErRoR }` (mixed case) | `SyNtAx ErRoR` (unchanged) |
| UT-DialectVerify-141 | ChooseCompiler | general | T06c2 BUG-002: `fpc` のような裸のコンパイラ名は `PATH` で解決される (ゲートは `IsPathUsable`; 修正前は裸名 → `skipped`) | `Fpc='fpc', fpc in $PATH` | `Result='fpc', class='compiled-run'` |
| UT-DialectVerify-142 | RunLimited | general | T06c4 BUG-003: 裸のコンパイラ名 (no `/`) は `PATH` で解決 — `RunLimited` は cwd 前の再解決 (relative→absolute) が先で `<cwd>/<name>` になり ENOENT → `process error`/`Result=False`. `IsPathUsable` (BUG-002) は裸名を `ExeSearch` 済みだが、`RunLimited` は解いていなかった. 修正後: 裸名は `ExeSearch` で絶対パス化し実行. 裸名が `ExeSearch` できなければ従来の cwd 接頭 (相対 exe の挙動) にフォールバック | 裸名 `echo` (PATH 上、cwd にファイルなし), `RunLimited('echo', ['dv142-marker'], '', 5000, …)` | `Result=True`, exit 0, 出力 `dv142-marker` (修正前は `Result=False`, 出力 `process error`) |
| UT-DialectVerify-301 | ReadEnvRec | oxygen | T22: Oxygene フィールド (Elements, OxyRoot) | `ReadEnvRec('', '', '/h')` | Elements `com.remobjects.earth`; OxyRoot `/h/.cache/qlora-verify` |
| UT-DialectVerify-302 | FirstCompilerErrorLine | general | T22: EBuild の `E: ` 行 (行頭の `E: ` のみを取り選ぶ) | `FirstCompilerErrorLine` of `Building`, `XE: not this`, `E: Unknown identifier "Foo" [Program.pas (7)]`#13, `E: second` (lines); of ` E: indented`, `e: lower` | `E: Unknown identifier "Foo" [Program.pas (7)]`; `''` |
| UT-DialectVerify-303 | OxygeneStep | oxygen | T22: flatpak でのビルド&実行、各 state、log から作業ディレクトリ除去 | E := `OxyEnv('dv-303')`, Fp := `ExeSearch('flatpak')`; sources `OXY_OK` and `OxyWith('      writeLn(Foo);'#10)` under `work/ut/dv-303/src`; `OxygeneStep(Fp, E.Elements, ok, <OxyRoot>/a, 60000, Log)`; the bad one into `/b`; with `''` as the flatpak; with `/nonexistent/flatpak`; the good one with a time limit of 1 ms | `csOk`, and `/a` holds `Program.pas`, `Ex.elements`, `Bin/Ex.dll`; `csFail`, `FirstCompilerErrorLine(Log)` = `E: Unknown identifier "Foo" [Program.pas (8)]`, the directory not in Log; `csNoCompiler`; `csNoCompiler`; `csTimeout` |
| UT-DialectVerify-304 | RemoveTree | general | T22: 再帰でツリー削除、親ディレクトリは残す | files `work/ut/dv-304/t/a.txt`, `t/s/b.txt`, `t/s/u/c.txt`; `RemoveTree('work/ut/dv-304/t')` | `t` gone, `work/ut/dv-304` still there |
| UT-DialectVerify-305 | VerifyFile | oxygen | T22: Oxygene の各 outcome、作業ディレクトリの削除 | E := `OxyEnv('dv-305')`; under `work/ut/dv-305/s`: `ok.pas` = `OXY_OK` with `OXY_OUT`; `wrong.pas` = `OXY_OK` with `Hello`#10; `noexp.pas` = `OXY_OK` without an expected file; `code.pas` = `OxyWith` of `writeLn('x')` and `exit 3;` with `x`#10; `pit.pas` = `OxyWith` of `writeLn(Foo); // expect-error: Unknown identifier "Foo"`; `pit2.pas` = the same with `// expect-error: Type mismatch`; each `VerifyFile(.., '', 10, E, 'work/ut/dv-305/w', OK)` | ok: OK True, columns `oxygene`, `compiled-run`, `accepted`; `wrong-output`; `no-expected`; `run-error` with detail `3`; `accepted`; `wrong-error` with detail `E: Unknown identifier "Foo" [Program.pas (8)]`; afterwards no entry under E.OxyRoot and no `work/ut/dv-305/w` |
| UT-DialectVerify-306 | CompileStep | delphi | 2026-12-03: delphi は `<src>` と同じディレクトリの他の `.pas` (複数ファイルのレコードのユニット) も書き換えて `<out>` に同名でコピー。`.pas` 以外とメインは対象外、元のファイルは変えない | `work/ut/dv-306/s/`: `s.pas` (`uses U;`)、`U.pas` (`uses System.SysUtils, System.Generics.Collections;`)、`Notes.txt` (`System.SysUtils`); fake fpc; ADelphi=True | `csOk`; `<out>/U.pas` は `uses SysUtils, Generics.Collections;`; `<out>/Notes.txt` なし; 元の `U.pas` は `System.SysUtils` のまま |
| UT-DialectVerify-307 | CompileStep | fpc-delphi | 2026-12-03: delphi 以外 (ADelphi=False) は他の `.pas` をコピーしない | 306 と同じ配置; ADelphi=False | `csOk`; `<out>/U.pas` なし |
| UT-DialectVerify-308 | CompileStep | delphi | 2026-12-03: delphi のコンパイラは `<out>` を作業ディレクトリにして動かす (FPC はユニットを作業ディレクトリから先に探すので、元のユニットではなく書き換えたコピーを使わせる。実測: `-Fu<out>` だけでは元のユニットが勝つ) | fake fpc が `pwd` をログ; ADelphi=True; `<out>` は相対 `work/ut/dv-308/out` | ログ = `<cwd>/work/ut/dv-308/out` |
| UT-DialectVerify-309 | CompileStep | objfpc | 2026-12-03: delphi 以外は作業ディレクトリを変えない | 308 と同じ; ADelphi=False | ログ = テストの作業ディレクトリ |
| UT-DialectVerify-401 | UnfreedBlocks | general | T24: parsing the report line `N unfreed memory blocks : M`; first matching line wins; `-1` when none | a full report (`Heap dump by heaptrc unit of /x/p`, `29 memory blocks allocated : 1589/1616`, `27 memory blocks freed     : 1381/1408`, `2 unfreed memory blocks : 208`, `True heap size : 196608`); the same with `0 unfreed memory blocks : 0`; `1 unfreed memory blocks : 8`; the lines CRLF-terminated; a text with `x unfreed memory blocks : 1` then `7 unfreed memory blocks : 56`; `-3 unfreed memory blocks : 1`; `''`; a report cut before the unfreed line; the line ` unfreed memory blocks : 4` (no number) | `2`; `0`; `1`; `2`; `7` (the bad line is skipped); `-1`; `-1`; `-1`; `-1` |
| UT-DialectVerify-402 | IsGoodOutcome | general | T24: the new outcome constant and usage line; `leak` is not a good outcome (any case) | `OUT_LEAK`; `IsGoodOutcome('leak')`, `('LEAK')`, `('accepted')`; `K_USAGE` | `OUT_LEAK = 'leak'`; `False`, `False`, `True`; `K_USAGE` = `usage: qlora_verify [--dialect D] [--timeout SECONDS] [--leak-check] PATH...` |
| UT-DialectVerify-403 | CompileStep | objfpc | T24: option absent — the compiler's arguments are exactly the old ones, no `-gh`; the six-argument form and the form with `ALeakCheck=False` give the same list | fake fpc logging its arguments (absolute log path); `CompileStep(.., False, L, P)` (old form) and `CompileStep(.., False, False, L, P)` | both runs log `-vew`, `-l-`, `-FE<abs out>`, `-FU<abs out>`, `<src>` in this order (5 lines each); no `-gh`; `csOk` |
| UT-DialectVerify-404 | CompileStep | objfpc | T24: option present (non-delphi) — `-gh` is the one extra argument, before `-vew` | as 403; `CompileStep(.., False, True, L, P)` | logged lines: `-gh`, `-vew`, `-l-`, `-FE<abs out>`, `-FU<abs out>`, `<src>` (6 lines); `csOk` |
| UT-DialectVerify-405 | CompileStep | delphi | T24: delphi flags — with the option `-gh` follows `-Minlinevars`; without it there is no `-gh` | as 403 with `ADelphi=True`, once with `ALeakCheck=True`, once with `False` | with: `-Mdelphiunicode`, `-Manonymousfunctions`, `-Mfunctionreferences`, `-Minlinevars`, `-gh`, `-vew`, `-l-`, `-FE`, `-FU`, `<out>/<src name>` (10 lines); without: the same without `-gh` (9 lines) |
| UT-DialectVerify-406 | RunLimitedEnv | general | T24: `AExtraEnv` adds one variable to the inherited environment (the rest, e.g. `HOME` and `PATH`, stays); empty `AExtraEnv` adds nothing; `RunLimited` is the empty case | `/bin/sh -c 'echo "[$T24_VAR][$HOME]"'` with `AExtraEnv='T24_VAR=hello'`; with `''`; via `RunLimited` | `[hello][<HOME>]`; `[][<HOME>]`; `[][<HOME>]`; `Result=True`, exit 0 each |
| UT-DialectVerify-407 | VerifyFile | objfpc | T24: real `fpc`, a program that frees everything, option on → `accepted`; the report is the file `<out>/heaptrc.log`, not in the output | `{$mode objfpc}` program creating and freeing a `TObject`, printing `ok`; `.expected` = `ok`+LF; `VerifyFile(.., 'work/ut/dv-407/w', True, OK)` with `Fpc='fpc'` (found in `PATH`) | `OK=True`; columns `objfpc`, `compiled-run`, `accepted`, detail `''`; `heaptrc.log` exists in the single out directory under `w` and contains `0 unfreed memory blocks : 0` |
| UT-DialectVerify-408 | VerifyFile | objfpc | T24: real `fpc`, a program that leaks one object, option on → `leak` with the count | same program without the `Free`; `.expected` = `ok`+LF | `OK=False`; `leak`; detail `1`; the line contains no `heaptrc`, `Heap dump` or `/`; `heaptrc.log` has `1 unfreed memory blocks :` |
| UT-DialectVerify-409 | VerifyFile | objfpc | T24: leak plus wrong output → `wrong-output` (the leak check does not run) | the leaking program of 408, `.expected` = `no`+LF | `wrong-output`, detail `''`, `OK=False` |
| UT-DialectVerify-410 | VerifyFile | objfpc | T24: leak plus non-zero exit → `run-error` | the leaking program with `Halt(3)` after printing `ok`; `.expected` = `ok`+LF | `run-error`, detail `3` |
| UT-DialectVerify-411 | VerifyFile | objfpc | T24: leak with no expected file → `no-expected` (as without the option) | the leaking program, no `.expected` | `no-expected` |
| UT-DialectVerify-412 | VerifyFile | fpc-delphi | T24: `{$mode delphi}` path, real `fpc`: freeing → `accepted`, leaking → `leak` 1 | `{$mode delphi}` programs, detected without a forced dialect | columns `fpc-delphi`, `compiled-run`; `accepted`; `leak` with `1` |
| UT-DialectVerify-413 | VerifyFile | unleashed | T24: `{$mode unleashed}` path with the real Unleashed compiler (`<HOME>/unleashed/fpc/bin/fpc`); when that file does not exist the case checks nothing (the rule of the other rows for tools not present) | `{$mode unleashed}` programs, free and leak | `unleashed`, `compiled-run`; `accepted`; `leak` with `1` |
| UT-DialectVerify-414 | VerifyFile | delphi | T24: forced dialect `delphi` (class `fpc-approx`, Unleashed compiler, delphi rewrite) with the option; same guard as 413 | programs with `uses System.SysUtils`, free and leak; forced `delphi` | `delphi`, `fpc-approx`; `accepted`; `leak` with `1` |
| UT-DialectVerify-415 | VerifyFile | objfpc | T24: pitfall samples are unchanged with the option: the compile error that matches → `accepted` with no report written; one that does not match → `wrong-error`; a sample that compiles → `compiled-but-should-fail` | real `fpc`; `writeLn(Foo); // expect-error: Identifier not found "Foo"`; the same with `// expect-error: Type mismatch`; a valid program with an `expect-error:` line | `accepted` and no `heaptrc.log` in the out directory; `wrong-error` with the first error line; `compiled-but-should-fail` |
| UT-DialectVerify-416 | VerifyFile | oxygene | T24: Oxygene with the option is unchanged: the option is ignored, `accepted` for the OK sample, the work directory is deleted, `wrong-output` stays | `OXY_OK` (+ `.expected` `OXY_OUT`, and one with a wrong `.expected`), `OxyEnv('dv-416')`, option on | `accepted`; `wrong-output`; nothing under `E.OxyRoot` afterwards |
| UT-DialectVerify-417 | VerifyFile | objfpc | T24: no report file (the program never wrote it) → `leak` `no heap report` (fail closed) | fake fpc whose exe prints `ok`; `.expected` = `ok`+LF; option on | `leak`, detail `no heap report`, `OK=False` |
| UT-DialectVerify-418 | VerifyFile | objfpc | T24: a report file without the `unfreed` line (cut report) → `leak` `no heap report` | fake exe writes `Heap dump by heaptrc unit of /x` only to the `log=` path | `leak`, `no heap report` |
| UT-DialectVerify-419 | VerifyFile | objfpc | T24: the unfreed line decides: `0` → `accepted`; `3 unfreed memory blocks : 24` → `leak` `3`; the detail has no path | fake exe writes the line to the `log=` path (taken from `HEAPTRC`) | `accepted` with `''`; `leak` with `3` |
| UT-DialectVerify-420 | VerifyFile | objfpc | T24: option absent — default: the compiler is called without `-gh`, the program gets the unchanged environment (`HEAPTRC` as the test process has it, normally empty), a leak report the program writes is not read; the six-argument form and the seven-argument form with `False` give the same line | fake fpc logging arguments; fake exe writes `$HEAPTRC` to an absolute file and a report with `5 unfreed memory blocks : 40` to `<out>/heaptrc.log`; both forms | both lines `accepted` with detail `''`; no `-gh` logged; the recorded `HEAPTRC` equals `GetEnvironmentVariable('HEAPTRC')` of the test |
| UT-DialectVerify-421 | VerifyFile | objfpc | T24: option present, relative work root — `-gh` logged; the program's environment has `HEAPTRC=log=<cwd>/<root>/<n>/heaptrc.log` (absolute) and the inherited `HOME` and `PATH` | fake fpc and exe as 420 (the exe also records `$HOME` and `$PATH`); root `work/ut/dv-421/w` | `-gh` in the arguments; `HEAPTRC` starts with `log=<cwd>/work/ut/dv-421/w/` and ends with `/heaptrc.log`; `HOME` and `PATH` equal the test's |
| UT-DialectVerify-422 | VerifyFile | objfpc | T24: option present, absolute work root — the same with `<cwd>/work/ut/dv-422/w` as root | as 421 | `HEAPTRC` starts with `log=<cwd>/work/ut/dv-422/w/` (no doubled path) |
| UT-DialectVerify-423 | VerifyMain | objfpc | T24: `--leak-check` anywhere before the paths, repeated = once: the same lines and exit code; a leak gives exit 1 | fake fpc/exe writing `2 unfreed memory blocks : 16`; args `--leak-check P`, `--dialect objfpc --leak-check P`, `P --leak-check` (a path then the option), `--leak-check --leak-check P` | each: one line `<P>\tobjfpc\tcompiled-run\tleak\t2`, exit code 1, `True` |
| UT-DialectVerify-424 | VerifyMain | general | T24: default — without the option the same fake gives `accepted`, exit 0 | the setup of 423; args `--dialect objfpc P` | `accepted` line, exit 0 |
| UT-DialectVerify-425 | VerifyMain | general | T24: after `--` the word `--leak-check` is a path (a missing file → usage, exit 2); written in capitals or with a value it is an unknown option → usage, exit 2; the option alone without a path → usage, exit 2 | `-- --leak-check`; `--LEAK-CHECK P`; `--leak-check=1 P`; `--leak-check` | each `False`, exit 2, `K_USAGE` |
| UT-DialectVerify-426 | VerifyMain | general | T24: `--help` and the usage errors print the new usage line | `--help`; no arguments | `K_USAGE` (with `[--leak-check]`), exit 0 and 2 |
| UT-DialectVerify-427 | RunVerifyCLI | objfpc | T24: real `fpc`, the CLI with the option: a freeing program → 0, a leaking one → 1 | args `--dialect objfpc --leak-check <abs path>` for each | `0`; `1` |
| UT-DialectVerify-428 | PinPatchVersion | general | T25: text rule `A.B.C` (three non-empty digit strings) → `A.B.0`; every other form is returned unchanged | `10.0.16`; `10.0.0`; `010.2.7`; `10.0`; `10`; `10.0.0-rc.1`; ` 10.0.16`; `10.0.16 `; `1.2.3.4`; `+1.0.0`; `$A.0.0`; `1..3`; `.1.2`; `1.2.`; `a.b.c`; `''`; `99999999999999999999.1.5` | `10.0.0`; `10.0.0`; `010.2.0`; `10.0`; `10`; `10.0.0-rc.1`; ` 10.0.16`; `10.0.16 `; `1.2.3.4`; `+1.0.0`; `$A.0.0`; `1..3`; `.1.2`; `1.2.`; `a.b.c`; `''`; `99999999999999999999.1.0` |
| UT-DialectVerify-429 | PinRuntimeConfig | general | T25: a single `framework` object | file `{"runtimeOptions":{"tfm":"net10.0","framework":{"name":"Microsoft.NETCore.App","version":"10.0.16"}}}` | `True`; reread: `framework.version` = `10.0.0`, `framework.name` and `tfm` unchanged |
| UT-DialectVerify-430 | PinRuntimeConfig | general | T25: `frameworks` array with mixed elements; each object element is handled on its own | `frameworks`: `{name a, version 10.0.16}`, `{name b, version 9.1}`, `{name c, version 7}` (number), `{name d}` (no version), `"text"`, `null`, `{name e, version 8.0.3}`; `framework` absent | `True`; versions `10.0.0`, `9.1`, number 7, absent, kept, kept, `8.0.0`; names unchanged; the array has 7 elements |
| UT-DialectVerify-431 | PinRuntimeConfig | general | T25: `framework` and `frameworks` both present, both changed | both with `10.0.16` and `11.2.5` | `True`; `10.0.0` and `11.2.0` |
| UT-DialectVerify-432 | PinRuntimeConfig | general | T25: versions of other forms only: nothing is written, file bytes identical | `framework.version` = `10.0`, then `10.0.0-rc.1`, then ` 10.0.16`, then the number `10`; each file written with odd layout (extra blanks, key order) | `False` each; file bytes equal to what was written |
| UT-DialectVerify-433 | PinRuntimeConfig | general | T25: missing file, empty file, invalid JSON (`{"runtimeOptions":`, `not json`) | a path that does not exist; empty file; the two texts | `False` each; existing files unchanged byte for byte |
| UT-DialectVerify-434 | PinRuntimeConfig | general | T25: missing keys or other JSON types: root `[]`; root `{}`; `runtimeOptions` a string; `runtimeOptions` `{}`; `framework` a string; `framework` `{}` with only `name`; `framework.version` null; `frameworks` an object | one file for each, with an `A.B.C` nowhere changeable | `False` each; bytes unchanged |
| UT-DialectVerify-435 | PinRuntimeConfig | general | T25: other keys and values keep their meaning (`configProperties` with a bool, an int, a string, a nested object; `includedFrameworks`; extra keys of the framework object) | a realistic file with `framework.version` `10.0.16` | `True`; reread: every other key has the same type and value; only `version` differs (`10.0.0`) |
| UT-DialectVerify-436 | PinRuntimeConfig | general | T25: already `A.B.0` is a no-op (no rewrite, bytes identical); a second call after a change returns `False` | `10.0.0`; then the file of 429 called twice | `False`, bytes identical; `True` then `False` |
| UT-DialectVerify-437 | PinRuntimeConfig | general | T25: write error is caught (no exception, no new outcome): a read-only file; the case checks nothing when the process may write it anyway (root) | the file of 429 with mode 0444 | `False`, bytes unchanged (skipped when `FileExists` after chmod shows it is still writable by access test) |
| UT-DialectVerify-438 | VerifyFile | oxygene | T25: the flatpak's runtime is older in patch than the host's packs; an Oxygene program gives `accepted` (303, 305 and 416 pass on this host again) | `OXY_OK` + `.expected` `OXY_OUT`, `OxyEnv('dv-438')`, no leak check and with it | `OK=True`, `oxygene`, `compiled-run`, `accepted`, detail `''` both; nothing left under `E.OxyRoot` |
| UT-DialectVerify-439 | VerifyFile | objfpc | T25: an FPC dialect is unaffected: a program that is `accepted` still gives the same line, and a file named `Bin/Ex.runtimeconfig.json` in its out directory is not touched | fake fpc whose exe writes `Bin/Ex.runtimeconfig.json` (version `10.0.16`) next to itself and prints `ok`; `.expected` `ok`+LF | `accepted`; the file in the out directory still says `10.0.16` |
