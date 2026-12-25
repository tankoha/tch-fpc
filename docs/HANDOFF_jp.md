# 引き継ぎ

（[HANDOFF.md](HANDOFF.md) の日本語訳です。内容が食い違う場合は英語版が正です。）

再開するときは最初にこれを読んでください。決定事項と理由は [DESIGN_jp.md](DESIGN_jp.md) にあります。
知識パッケージとファインチューニングの作業の状況は [progress_jp.md](progress_jp.md) で一目で見られます。

## ローカルセッション20（2026-12-14）：S5 と T28 — データの作業はこのリポジトリを離れた

DESIGN 8.21 の tch-fpc での最後の手順。データの作業（検証器、データセットの構築器、評価器、生成ドライバ、
データ仕様、評価タスク、データセット v1〜v1.2）は **`pascal-dialects-sft`**
（`~/claude-work/pascal-dialects-sft`、GitHub `tankoha/pascal-dialects-sft`）にあり、
引き継ぎと進捗もあちらにある。移したファイルの `9486080` までの履歴はここに残る。

- **T28 済み**（`8d566db`）：`qlora_tokenize --check REF MODEL DATA...` が各レコードのプロンプトと回答を
  `QwenTokenizer` で符号化し、`tests/ita/T28/make-ref.bb` で作った `/tokenize` の参照と比べる。
  不一致と参照なしを 1 行ずつ、最後に要約。全部一致したときだけ終了コード 0。外部設計、システムフロー、
  ITa はハーネスの所有者、詳細設計、UT（UT-TokenizeCli-021〜069）、コードは Sonnet のサブエージェント。
  ゲート 882/882、行 100 %。ITa 8/8（データセット v1.2 を 27B の参照と比べて 5 055 件中 5 055 件一致）。
  pascal-dialects-sft のデータセットで学習する前に実行する（`samples/qwen-lora/README_jp.md`）。
- **S5 済み**：移したファイルを先に新しいリポジトリと照合し（548 件同一、S1〜S4 で意図した差 6 件、
  `fewshot.jsonl` は中身を変えずに移動、データは同一）、それから消した（1 631 ファイル。利用者の判断で
  `eval/work/` も。`eval/` の下の無視された `.o` 880 個も消した）。UT と ITa の結果行は `test-results/`
  から外した（新しいリポジトリ用に保存）。`docs/defects.md` の行は注記を付けて残す。
  `samples/qwen-lora/pdsft.sh` と `README.md`（+ `_jp`）を追加。`docs/UML.md` の 10 節に移動の注記。
  削除後の UT ゲートは 693/693、行 100 %。残る 6 つのプログラムはビルドできる。
- **work のスクリプト**（git の対象外）は pascal-dialects-sft から読むようにした：
  `work/m4/run.sh`、`smoke.sh`、`speed.sh`、`work/v12/run.sh`、`work/m5/gain.sh`（データセットは
  3 つの `env.sh` の `PDSFT`）、`work/m5/eval/after.sh`、`work/v12/m5/eval/after.sh`（`pdsft.sh` を
  source）、`work/leak-eval/leak.bb`、`work/v12/m5/leak/leak.bb`、`work/v12/smoke.bb`
  （`QLORA_VERIFY`、`EVAL_TASKS`）。元のものは `*.pre-s5` として残した。T25 より前のバイナリ
  （`work/bin/eval-v1/`、`work/proto/T24/bin/`）はもう使わない。

次：pascal-dialects-sft で、利用者の了承の後、構築器からトークナイザの検査と `GgufFile`、`GgufQuant`、
`QwenTokenizer` を外す（T28 の残り半分）。その後あちらで T26 と T27。

## クラウドの設計セッション（2026-12-13）：Qwen の出力を含まないデータセット — 移動

`pascal-dialects-sft-mistral-v1` の作業（レコードは devstral-small-2、種のプールは Mistral Large 3、
Unleashed から、rawpaco）は、このファイルとは分けて専用の引き継ぎと進み具合を持つ（利用者、2026-12-13）：
`~/claude-work/pascal-dialects-sft-mistral/HANDOFF.md` と `progress.md`（日本語は `_jp`）。設計と理由は
ここの DESIGN 8.20 に残す。実装のタスク T26 と T27 は `gen/gen.bb` を変える。

**分割計画（DESIGN 8.21、利用者の提案 2026-12-13）：** データの作業を専用のリポジトリ
`pascal-dialects-sft` に移す（共通の `gen/`、`data-spec/`、`verify/`、`dataset/`、`eval/`。生成器の系統ごとに
`data/<系統>/`、混入は `gen.bb` で止める）。T26 の前に利用者が 8.21 を確認する。決定：`tankoha/pascal-dialects-sft`、public、
作るのは利用者。質問 2〜4 も提案どおり（claude-work のディレクトリを取り込む、
`eval/` を移す、T28）。次はローカルのセッションで S1。

## ローカルセッション19（2026-12-13）：v1.2 のアダプタを評価し、サービスに採用

**`qwen-pascal-v12-2205` を評価し、利用者の決定で `qwen-pascal-lora.service` をこれに切り替えた（2026-12-13）。** ハーネス担当の作業で、エージェントは使っていない。台本と結果は `samples/qwen-lora/work/v12/m5/`（git の対象外）。

経路（利用者の決定：「A: Q8_0 結合で Ollama」）は M5 と同じ。2396 を評価し直さずに数値を比べられる：
- `merge.sh`：M5 の `work/bin/m5/qlora_merge` を `ckpt-00002205` にかけ、`merged-v12-2205.gguf`（20 082 599 264 バイト、243 秒、CPU）。
- `Modelfile.v12-80k`：M5 の `Modelfile.m5-80k` のファイルだけを替えたもの。利用者が `qwen3.8-27b-80k-pascal-v12` として登録。
- `queue.sh`：モデルを待って H45（`h45/`：3 問 OK、66/66 層、GPU 100 %）、次に `eval/after.sh`：M5 の設定（`eval/ask.bb`、230 タスク × seed 2 × thinking オン/オフ、NUM_PREDICT 8192。HTTP 500 が 1 回あり、M5 の `rest.bb` で再開）、`qlora_eval` でベースと比較（`report/`）と 2396 と比較（`report-vs2396/`）、HumanEval（`m5/humaneval` の `replies-v12.jsonl`、`judged-v12/`、`judge-v12.txt`）、最後にリーク率（`leak/leak.bb`、`work/leak-eval/leak.bb` を新しい回答に向けた写し）。01:21〜06:52。

**Oxygene：全回答が `run-error` 150 になった（環境の問題）。** 2026-12-12 06:29 にホストの dotnet が 10.0.15 → 10.0.16 に上がった。Elements の flatpak の EBuild はホストの参照パック（`/run/host/usr/lib/dotnet/packs`。flatpak は `host` にアクセスできる）でビルドして 10.0.16 向けにするが、プログラムを実行する flatpak 内の `dotnet` には 10.0.15 しかない。M5 で合格したプログラムも今は同じように失敗し、ホストの `dotnet` では期待どおりに出力する。M5 の判定（12-09）は更新前なので有効。コンパイルの結果は影響を受けない。**一回限りの再判定（利用者の決定）：** `oxy/rejudge.bb` は、レポートが `run-error` とした回答を `DialectVerify` と同じ方法でビルドし、`Bin/Ex.dll` をホストの `dotnet` で実行する（10 秒、標準出力の完全一致）。2396 の 115 回答では M5 とまったく同じ結果（合格 78、出力違い 36、タイムアウト 1）になり、それから v12 にかけた。数値は `oxy/totals.bb` と `totals-m5base.bb` でまとめた。**同じ日に T25 で直した**（下を参照）：実行は flatpak の .NET で行われるようになった。T25 より前にビルドしたバイナリ（`work/bin/eval-v1/`、`work/proto/T24/bin/`）は、このホストでは今も Oxygene を正しく判定しない。

結果（ベースと 2396 は M5 の値）：

| 検証済み、/ 320 | ベース | 2396 | v12-2205 | v12 と 2396 |
|---|---|---|---|---|
| thinking オン | 94 | 160 | 164 | +48 / −44、p = 0.76 |
| thinking オフ | 60 | 143 | 132 | +44 / −55、p = 0.32 |

- 方言別、オン（ベース / 2396 / v12）：objfpc 34/38/34、fpc-delphi 35/37/39、Unleashed 22/46/45、Oxygene 3/39/46、Delphi 27/42/42。オフ：objfpc 24/29/31、fpc-delphi 20/34/28（v12 は 2396 より 7.5 ポイント低い）、Unleashed 16/41/39、Oxygene 0/39/34、Delphi 23/41/35。
- ベースと比べて、オン：+102 / −32、オフ：+92 / −20（p < 0.0001）。ツール呼び出しはどちらも 20/20。
- HumanEval：320/328（ベースと比べて上がり 0、下がり 6、p = 0.031。2396 は 322、p = 0.125）。v12 と 2396 の比較では上がり 4、下がり 6。
- 合格した FPC の回答のリーク率（オン / オフ）：v12 は 2/160 と 2/133、2396 は 6/163 と 3/145。Unleashed は 2396 の 5/46 と 3/41 → v12 は 0/45 と 0/39。v12 の 4 件は fpcdelphi-w15（インターフェース参照とクラス参照の混在）と fpcdelphi-w19（新しいオブジェクトを返す関数の一時オブジェクト）で、それぞれ両モード。ベースも同じ 2 タスクでリークしていた。
- v12 では測っていないもの：H49 の速度、`llama-server` での忠実度。

**rawpaco（利用者の lint、`~/claude-work/rawpaco`、`9d2d8dc`）を回答にかけた（利用者の依頼、カードのため）：** `RAWPACO-MEM-001` はリークした 16 回答（M5 の 12 と v12 の 4）のうち 0 件、リークしない 786 回答のうち 0 件を検出。ルールは動いている（陰性テスト 3 件は検出）が、対象はルーチンのローカル変数だけ。LLM のリークは、プログラムの主ブロックで作ったオブジェクト、コンストラクタで作ったフィールド（デストラクタが無い）、式の中で捨てた一時オブジェクト。カードには rawpaco がこれを見つけるとは書いていない。（その後：rawpaco `7524a15` で 16 件中 14 件。次の 4 を参照。）

**カードを更新した**（クローン `work/hf/qwen3.8-27b-pascal-lora`、コミット `ac6366c`、**利用者が 2026-12-13 に Hugging Face へ push 済み**）：v12-2205 を推奨とし、使い方の行もこれに向けた。評価・HumanEval・リークの表にベース / 2396 / v12-2205 の列。v12 の Oxygene 回答の .NET についての注記。

**T25 完了（2026-12-13、利用者の依頼「Oxygene の判定の恒久対策」）：フィルタで Oxygene がまた動く。** 実行の前に、`DialectVerify` がビルドの `Bin/Ex.runtimeconfig.json` にあるフレームワークの版 `A.B.C` をすべて `A.B.0` にする（`PinPatchVersion`、`PinRuntimeConfig`）。これで .NET は flatpak の 10.0.15 に繰り上げて起動する。プログラムはこれまでどおり flatpak の中で動く。外部設計（`docs/external-design/T25-external.md`）、システムフロー、ITa（`tests/ita/T25-run.sh`、7 ケース）はハーネス担当。ITa は先に試作（`work/proto/T25`：7/7）と T25 前のコード（Oxygene の 3 ケースだけ NG）で確かめた。詳細設計、プログラムフロー、UT（UT-DialectVerify-428〜439）、実装は Sonnet のサブエージェント。gate 833/833、行 100 %。ITa 7/7、ハーネス担当が再実行（M5 の Oxygene の回答 159 件が M5 と同じ判定、FPC の結果行は `--leak-check` の有無とも T25 前のフィルタと同一、T19・T20・T22 の ITa）。T24 の ITa のケース 001 は T24 前のフィルタと Oxygene のファイルも含めて比べるので、このホストではもう通らない。T25 の 004〜006 がその代わり。照合：T25 でビルドした `qlora_eval`（`work/bin/T25-eval/qlora_eval`）で v12 の 920 回答を判定すると、Oxygene はオン 46/80、オフ 34/80 で、一回限りの再判定と 1 件ずつ一致（115/115）。ベースも 3/80。今後使うバイナリ：`work/bin/T25-eval/qlora_eval` と `work/bin/T25-eval/qlora_verify`（`gen/gen.bb` 用）。古い `work/bin/eval-v1/` と `work/proto/T24/bin/` は、このホストでは Oxygene を正しく判定しない。DESIGN 8.16、8.18。

**切り替えた（利用者、2026-12-13）：** `~/.local/bin/qwen-pascal-lora-server` は `~/.local/share/qwen-lora/qwen-pascal-v12-2205.lora.gguf` を読む（2396 は同じ場所に残した。元の台本は `qwen-pascal-lora-server.pre-v12.bak`）。`ollama ps` が空なのを確かめて 11:59 に起動。`/health` は ok、`/lora-adapters` に v12 のファイル。

次：
1. 済み：カードは push した（HF の `main` は `ac6366c`）。
2. 済み（利用者の決定、2026-12-13）：Ollama のモデル `qwen3.8-27b-80k-pascal-v12` と `work/v12/m5/merged-v12-2205.gguf`（20 GB）は削除した。ファイルは `merge.sh` で作り直せる。
3. 済み：T25 で `DialectVerify` の Oxygene 実行段を恒久的に直した（上を参照）。
4. **済み（2026-12-14、利用者の依頼、rawpaco `7524a15`、`RULES=RAWPACO-MEM-001,RAWPACO-MEM-003,RAWPACO-MEM-004,RAWPACO-MEM-005`）：回答に rawpaco をかけ直し、カードの紹介文を書き直した。** rawpaco 側のリーク検出の作業は完了している（MEM-003「program のグローバルの解放漏れ」(警告)、MEM-004「コンストラクタで作ったフィールドの解放漏れ」、MEM-005「自分のファクトリの結果で変数を上書き」、引数付きコンストラクタの門番の緩和、ルーチン単位の構文エラー門番）。組み込みルールなので `run.sh` に `--rules` は要らない。結果は `samples/qwen-lora/work/rawpaco-check/out.tsv`、`out-7524a15.tsv` としても残した（以前の結果：`out-9d2d8dc-mem001.tsv` 0/16、`out-7abbeba.tsv` 5/16）：**リーク 16 件中 14 件を検出、合格 786 件で指摘 0**。rawpaco 側の記録と一致。モデル別：ベース 2/3、2396 8/9、v12 4/4。合格回答での指摘は 0/198、0/299、0/289。方言別：Unleashed 9/9、FPC `delphi` 5/7。ルール別（指摘した回答数）：MEM-003 9、MEM-004 5、MEM-001 1、MEM-005 1。14 件のうち 7 件は MEM-003 だけが指摘。見逃した 2 件はどちらも fpcdelphi-w19（ベースの thinking on・seed 1 と、2396 の thinking on・seed 2）で、ループ内でのオブジェクトの差し替え（データフローが要る）と、文法の穴（rawpaco の `HANDOFF.md` の #2 と #4）。カード：クローンのコミット `1057cad`（5/16 版の `bfb37aa` の上）。段落に 4 ルール、モデル別の表、方言別の内訳、見逃した 2 件を書いた。**利用者が 2026-12-14 に Hugging Face へ push した**（HF の `main` は `1057cad`）。
5. **済み（2026-12-25、利用者の依頼）：カードにサブエージェントとしての利用を勧める節を足した。** 「Usage」と「Training」の間の "Recommended use: as a sub-agent"。1 回の回答で合格するのは約半分（thinking on で 51 %、ベース 29 %）なので、レビューして失敗を差し戻す、より強いメインモデル（例として Claude）の下で、Pascal を書くサブエージェントとして使うことを勧める。作者は Hermes Agent のサブエージェントのモデルとして使っている、とも書いた。レビューとやり直しを含むこの構成は測定していない、とカードに明記した。クローンのコミット `de7f803`。**利用者が 2026-12-25 に Hugging Face へ push した**（HF の `main` は `de7f803`）。

## ローカルセッション18（2026-12-11〜12）：データセット v1.2 で学習し、アダプタを公開

**2026-12-12 22:43 に完了：`qwen-pascal-v12-2205.lora.gguf` を Hugging Face に公開した。まだ評価していない**（詳しくはこの節の終わり）。以下は学習の記録。

**27B をデータセット v1.2 で学習中（利用者の依頼）。2026-12-11 02:29 JST に開始。** ハーネス担当の作業で、エージェントは使っていない。設定は M4 と同じ：`work/v12/env.sh` と `work/v12/run.sh` は `work/m4/` のものをコピーし、実行ディレクトリを `work/v12/run`、データを `data/dataset-v1/` から `data/dataset-v1.2/`（train 4 800、valid 255）に変えただけ。バイナリは M4 の `work/bin/m4/qlora_train`。M4（`7aa43d4`）以降のソース変更は T23 と T24（`qlora_export`、`qlora_verify`）だけで、学習には関係しない。`ckpt-00002396` の続きではなく、ベースから新しいアダプタを学習する：rank 16、alpha 32、lr 1e-4、ウォームアップ 50、2 エポック、予算 2048、1 更新あたり 2 バッチ、bf16、HIP の順番 1,0 で split 40/24、`expandable_segments` は最初から、チェックポイントと検証は 250 更新ごと、自動再開は最大 3 回。

- `(setsid nohup work/v12/run.sh ...)` で起動。`run.sh` の PID は `work/v12/run/pid.txt`、試行と終了コードは `exit.txt`、進捗は `out/train-log.tsv`、VRAM は `vram.txt`。
- 学習のため `qwen-pascal-lora.service` を止めた。再び起動するまで Hermes のサブエージェントは使えない（学習の後、`ollama ps` が空になってから起動し、`listening` の行を確かめる）。
- `work/gpulog.sh` も同時に動かしている（PID は `work/gpulog.pid`）。
- `work/gpuwatch.sh`（新規。`work/` の他のファイルと同じく git の対象外）は `gpulog.tsv` を追い、どれかのカードの junction が `JMAX`（既定 100 ℃）以上、または CPU の Tctl が `CMAX`（既定 95 ℃）以上になったら `ALERT` の行を 1 行出す。同じカードや CPU については `QUIET` 秒（既定 600）に 1 回まで。`gpulog.tsv` が 60 秒伸びなければ 1 回だけ出す。デスクトップ通知はしない（このホストには通知デーモンが無い）。利用者の希望で通知は Claude のセッションに届ける：セッションが Monitor ツールで動かし、30 分ごとに張り直すので、見張るのはそのセッションが開いている間だけ。これまでの値（02:29〜05:04）：junction は最大 83 / 90 ℃（card0 / card1、限界 110）、card1 は計算中に電力上限の 215 W に張り付く、CPU の Tctl は最大 94 ℃。
- 最初の更新は 1 回 40〜70 秒（M4 の平均は検証込みで 1 更新 81 秒）。終了見込みは約 50 時間後、2026-12-13 の早朝。
- ここまでの検証損失（v1.2 の valid。括弧内は M4 の v1 の valid での値）：250 0.1330（0.1319）、500 0.1253（0.1253）、750 0.1227（0.1220）、1000 0.1196（0.1197）。

**M5 の評価回答のリーク率（2026-12-12、利用者の依頼）。** Hugging Face のアダプタのカードのため。`work/leak-eval/leak.bb` は、M5 の `qlora_eval` が FPC の方言（objfpc、fpc-delphi、unleashed、delphi）で合格とした回答すべて（`work/eval/before.jsonl` と `work/m5/eval/after.jsonl` の 509 件）から、`EvalReport.FirstBlock` と同じく最初のコードブロックを取り出し、T24 の verifier を `--leak-check` 付きで CPU で 2 つずつ走らせる（結果は `out.tsv`。先にわざとリークさせたプログラムで `leak 2` と出ることを確かめた）。リークは 12 件、残りは accepted：

| | オン、ベース | オン、2396 | オフ、ベース | オフ、2396 |
|---|---|---|---|---|
| Unleashed | 1/22 | 5/46 | 0/16 | 3/41 |
| fpc-delphi | 1/35 | 1/37 | 1/20 | 0/34 |
| objfpc、delphi | 0/61 | 0/80 | 0/47 | 0/70 |
| 合計 | 2/118 | 6/163 | 1/83 | 3/145 |

リークした Unleashed の回答（w11、w17、w27、w20）は、クラスのインスタンスを作って解放しない。**アダプタのカードを更新**した。clone `work/hf/qwen3.8-27b-pascal-lora` でコミット `27368b8`、**利用者が Hugging Face に push した（2026-12-12）**。「Memory leaks」の節に学習データの方言ごとのリーク件数（v1：Unleashed 185/1 141、Delphi 96/1 055、fpc-delphi 96/1 060、objfpc 67/1 063）と上の表を載せ、Limitations に 1 行足し、Training の行に config `v1` と明記した。v1.2 のアダプタの回答にも同じスクリプトをかけて比べる。

**学習が終わったらすぐ Hugging Face に上げる（利用者の依頼、2026-12-12）。** 利用者の決定：v1.2 のアダプタは同じリポジトリ `Tankoha/qwen3.8-27b-pascal-lora` に `qwen-pascal-2396.lora.gguf`（残す）と並べて置き、評価の前に上げる。カードには「まだ評価していない」と書く。`work/v12/`（git の対象外）に用意したもの：
- 学習は全部で 2 208 更新（1 エポック目は 1104 で終わった）。検証込みで 1 更新 72 秒なので、2026-12-12 23:00 ごろに終わる見込み。検証損失は 1250 が 0.1183（M4 は 0.1182）、1500 が 0.1182（0.1181）、1750 が 0.1166（0.1168）。
- `finish.sh`：`run/exit.txt` に `exit 0` があることを確かめ、最良のチェックポイント（`run/train.out` の `best`）を `work/bin/T23x/qlora_export` で CPU を使って `lora/qwen-pascal-v12-<N>.lora.gguf` と `.sha256` に書き出す（ckpt 1750 で試した：11 秒、158 363 872 バイト。書き出しはベースのテンソル一覧しか読まないので、学習中でも安全）。続いてサービスと同じ 128k の `llama-server` を立て、M4 の参照プロンプト 27 個を `m5/lora/ask.bb` で聞いて `m5/lora/cmp.bb` でベースおよび 2396 と比べ、`smoke.bb` で評価課題 4 問（objfpc-w01、fpcdelphi-w01、unleashed-w17、unleashed-w27。thinking オフ、greedy）を T24 の verifier（`--leak-check`）に通す。出力は `lora/`、ログは `lora-finish.log`。
- Claude のセッションでバックグラウンドの待ち受けを動かしていて、`run.sh` が終わると `finish.sh` を流す。
- カード：clone の `README.md` は編集済みで、未コミット。ファイルの表を 2 行にし、新しいファイルは未評価と明記（表はすべて 2396 の値）、使い方と `v1.2` の学習の行を足した。仮の印は `@N@`、`@N8@`、`@SIZE@`、`@SHA@`、`@DATE@`、`@VALID@`。`fill-card.sh` が GGUF を clone にコピーして印を埋める。そのあと clone でコミットし、push は利用者がする（LFS、約 158 MB）。動作確認の後に `qwen-pascal-lora`（2396 のまま）を起動し直す。

**学習は 2026-12-12 22:43 に exit 0 で終わった**（1 回目の試行のまま、再起動なし、温度の通知なし）。2 205 更新（2 208 ではない：最後の半端なバッチの分）。最良は最後の `ckpt-00002205` で、v1.2 の valid での検証損失は 0.11580（2000 は 0.1159。M4 は v1 の valid で 0.11556 で、セットが違う）。チェックポイント 1750、2000、2205 は `work/v12/run/out/ckpt/` に残っている。

`finish.sh`（22:43〜22:45、ログは `work/v12/lora-finish.log`）：
- `work/v12/lora/qwen-pascal-v12-2205.lora.gguf`、158 363 872 バイト、sha256 `2fd5640bd9c6b3ff475f738fb87a5cd9a939e02ef2c31cbc8aba7060926e42c6`。
- M4 の参照プロンプト 27 個で、次の語の log-prob の上位 10 個の平均 |Δ|：ベースに対して 1.170（2396 とベースの差は 1.196）、2396 に対して 0.388。アダプタは効いていて、ベースからの離れ方は 2396 と同程度。
- 動作確認（thinking オフ、greedy、リーク検査あり）：fpcdelphi-w01 と unleashed-w17 は accepted（M5 で 2396 は w17 の回答 4 件中 3 件がリーク）。objfpc-w01 は wrong output（先頭に空白 1 つ）、unleashed-w27 はコンパイルエラー（`uses` に `Generics.Collections` が無いのに `TList`。2396 も thinking オフで 2 回中 1 回失敗）。小さなミスで、4 問では何も決まらない。

**公開（利用者、2026-12-12）：** `fill-card.sh` がファイルを clone にコピーし、カードの印を埋めた（カードが 2 208 としていたので 2 205 に手で直した）。clone `work/hf/qwen3.8-27b-pascal-lora` でコミット `b8175e3`、利用者が push。確認済み：HF の `main` は `b8175e3`、ファイルは 158 363 872 バイトで sha256 も同じ。カードでは新しいファイルを「まだ評価していない」とし、表はすべて 2396 の値。`qwen-pascal-lora.service` は 22:46 に 2396 のまま起動し直した（8091 で待ち受け）。温度の監視は止めた。`gpulog.sh` は動いたまま。

次（1〜3 は上のローカルセッション19で済んだ）：
1. `qwen-pascal-v12-2205` を M5 と同じ方法で評価する（thinking オン・オフ、同じ設定、`work/eval/`。M5 は Q8_0 のマージを Ollama で 80k で動かした。`llama-server` でアダプタを使う方法もあるので、2396 の数値と比べられるようどちらにするか決める）。Python の確認と、`work/leak-eval/leak.bb`（新しい回答を読むように変える）でのリーク率も測り、`ckpt-00002396` と比べる。
2. その数値でカードを更新する（push は利用者）。
3. どのアダプタを使うかは利用者が決める。

## ローカルセッション17（2026-12-10）：devstral の objfpc パイロット、Qwen との品質比較

利用者の質問：objfpc をローカルの devstral-small-2（few-shot、修復ヒント付き）で作り直すとどれくらいかかるか。まだコミットしていない。

パイロット `work/gen/pilot-devstral-objfpc`（`pilot-qwen-fs` の objfpc 20 ジョブ、spec-v4 few-shot、2 ワーカー。objfpc の修復ヒントはまだ無い）：21:03–21:39、**20 件中 9 件 accepted、66 呼び出し、accepted 1 件あたり 7.3 呼び出し、1 呼び出し 64 秒**。同じジョブで Qwen は 20 件中 15 件、accepted 1 件あたり 2.8 呼び出し。実行中は `qwen-pascal-lora.service` を止め、終了後に再開した。

devstral が繰り返し、メッセージだけでは直せなかったコンパイルエラー：
- objfpc で Delphi 式ジェネリクス：`TSwapProc<T> = ...`、`class function F<T>`（`"=" expected but "<" found`、`Generics without specialization`）。4 ジョブ。
- シグネチャの無名型：`function F(...): array of Integer`、`set of Integer` の引数と戻り値（`Type identifier expected`）。5 ジョブ。
- ブロック内のインライン `var`（`Illegal expression`）。
- `interface`/`implementation` の無いユニット（`"IMPLEMENTATION" expected but "BEGIN" found`）。
- フィールドや関数と同名の引数・変数（`Duplicate identifier`、`Length` の隠蔽）。実装部で `override` を繰り返す。
これらが objfpc 修復ヒントの候補（まだ書いていない）。

objfpc の accepted 約 900 件の見積もり：パイロットの比率で 900 × 7.3 × 64 秒 / 2 ≈ 58 時間。ヒントで 1 件あたり 5 呼び出し程度になれば約 40 時間。run 1 で Qwen が objfpc に使ったのは約 25 時間。

両方が accepted になった 6 ジョブの品質（お題は違う：各モデルが自分で課題を書く）。機械的チェック（スクラッチのスクリプト、`fpc -gh` と `HEAPTRC=log=`。Qwen のプログラムでは heaptrc が端末に何も出さず、ログファイルなら取れる）：警告なし、期待出力のリテラル直書きなし、リークは 1 件（devstral 00001、2 ブロック）。読んだ結果：
- Qwen が良い 3 件：00001（devstral：リストを解放しない、`Round(x*100)` を Integer の合計に入れて平均、未使用の `Generics.Collections`）、00005（devstral は各文字列の 1〜4 文字目しか見ず、`'my'` の範囲外を読む。「ジェネリック」関数がジェネリックでない。verifier を偶然通っている）、00020（devstral：`yyyy-MM-dd` ではなく既定書式の `TryStrToDate`、使われない `DecodeDate`、常に True の Boolean）。
- devstral が良い 1 件：00015（Qwen：同じ分岐の 3 重コピー、仮の GUID、`INVALID` を状態にしている）。
- 一長一短 1 件：00008（Qwen は例外のコンストラクタを `class function Create` で隠す。devstral は入金額が正でないときに `EInsufficientFunds` を投げる）。同等 1 件：00014。
結論：objfpc では devstral は歩留まりでも品質でも Qwen より良くない。devstral で objfpc を作り直す価値は無い。

**T24 完了（2026-12-10）：verifier のリーク検査**（利用者の依頼）。`qlora_verify --leak-check` は、FPC 系方言のプログラムがヒープブロックを解放せずに終わると不合格にする（判定 `leak`、詳細は N）。既定は無効なので、評価とデータセット作成は変わらない。外部設計、システムフロー、ITa はハーネスの所有者。詳細設計、プログラムフロー、UT（UT-DialectVerify-401..427、UT-qlora_verify-004..006。usage 行が変わったため 001 と 002 は廃止）と実装は Sonnet のサブエージェント。ゲート 821/821、行 100 %。ITa 8/8（ハーネスの所有者が再実行して確認）。`gen/gen.bb` は `--leak-check` を渡し（古い verifier では `GEN_LEAK_CHECK=0`。これまでの生成は `work/proto/T22/bin/qlora_verify` を使っており、これはオプションを拒否するので、先に T24 のバイナリをビルドすること）、`leak` を修復依頼に変える。レコードには `generator.leak_check` が入る。リークを直した版は fix レコードにしない（fix レコードはコンパイルエラーの修正だけのまま。リーク修正の種類を足すとデータ仕様が変わる）。DESIGN 8.16、8.18。T24 のバイナリはビルド済み：`samples/qwen-lora/work/proto/T24/bin/qlora_verify`（99174ac から）。

**データセット v1.1（2026-12-10、利用者の決定）：v1 からリーク検査で不合格になるレコードを除いたもの。** v1 の Oxygene 以外 4 319 件のうち 444 件がリーク、5 件は heaptrc の下でだけ失敗（メモリエラー）。v1.1 は `data/dataset-v1.1` に 4 970 件（train 4 723、valid 247）。v1 の分割を保ち、除いた id は `excluded.tsv`、カード付き。v1 は変えない（M4 のデータ）。**Hugging Face で公開（利用者、2026-12-10）：**`datasets/Tankoha/pascal-dialects-sft-v1` で v1.1 が既定の config（`data/v1.1/`、`excluded.tsv` 付き）、v1 は config `v1`（`data/v1/`）と git タグ `v1`（それまでの状態、`db053ab`）。カードで変更を説明（clone `work/hf/pascal-dialects-sft-v1` のコミット `6713675`）。ビューアは両方の config を読む。学習にはまだ使っていない。実行とスクリプト（`extract-v1.bb`、`one.sh`、`make-v11.bb`、結果）は `work/leakcheck-v1/`（git 管理外。`work/leakcheck-v1-oldbuild/` は `work/dataset-v1/out` にある v1 の古いビルドに対する最初の実行で、使っていない）。DESIGN 8.16。

**Unleashed の class / match の補充（2026-12-10〜11、利用者の依頼。まだデータセットに入れていない）。** v1.1 ではリーク検査で fix 以外の `unleashed.class` が 54 件、`unleashed.match` が 36 件減った。match 用 few-shot（`work/gen/pilot-unl-match/fewshot.jsonl`）の 4 例のうち unleashed-00221 自体がリークしていた（`TMatrix3` を解放しない）。以前の match 生成の 79 件中 32 件がリーク。新しい few-shot は同じファイルの unleashed-00221 を unleashed-03084 と unleashed-03017 に差し替えたもの（どちらもリークしない生成レコードで、`gen.bb fewshot` で書き出した。Claude は例を書き換えていない）。`data-spec/fewshot.jsonl` の 9 例はすべてリーク検査を通る。ローカルの Qwen、Unleashed の修復ヒント、T24 の verifier（`--leak-check`）、2 ワーカー、ジョブは手で書いた（`jobs.edn`、機能を指定）。パイロット `work/gen/pilot-unl-cm`（20 ジョブ、24 分）：15 件 accepted、1 件あたり 3.6 回の呼び出し。本番 `work/gen/v1-unl-cm`（70 ジョブ、unleashed-04021〜04090、76 分）：56 件 accepted、1 件あたり 3.4 回、1 回 47 秒。合計で fix 以外が 71 件（class を指定 61 件・使用 60 件、match を指定 45 件・使用 42 件）と fix が 35 件。70 ジョブ中 12 件でリークを指摘し、10 件は次の回答で直った。2 件はリークのまま終わった。**データセット v1.2 を作成（2026-12-11、利用者の依頼）：** v1.1 にこのうち 85 件（fix 以外 71 件すべて、Unleashed の fix を 15 % に保つ fix 14 件）を足した。v1 の入力と一緒に `qlora_dataset` で検査（`work/dataset-v1.2/`：`prep.bb`、`run.sh`、`make-v12.bb`。トークナイザの参照は CPU の llama-server と `make-ref.bb` で追加分を作った）：すべて受け入れ、旧レコードは v1 とちょうど同じ。85 件にリーク検査をかけ直しても、すべて accepted。5 055 件（train 4 800、valid 255）、v1.1 の分割は変えない。カードは `data/dataset-v1.2`。**Hugging Face で公開（利用者、2026-12-11）：** v1.2 が既定の config（`data/v1.2/`）、v1.1 は config `v1.1` と git タグ `v1.1`（`6713675`）。カードで変更を説明（コミット `b3628a1`）。未学習。DESIGN 8.16。**Ollama の実行直後に `qwen-pascal-lora` を起動すると失敗する**（Ollama が約 5 分モデルを保持するため）。`ollama ps` が空になるのを待ってから起動し、`listening` の行を確かめる。

## ローカルセッション16 の終わり（2026-12-09）：現状 — ここから再開

ローカルセッション16 は 2026-11-25 から 12-09 まで（M3、M4、M5、T23）続き、長くなったのでここで閉じる。
以下はすべてコミットして push 済み。この後の節が詳しい記録。

テーマ B は終わった。27B は学習、採用、利用まで済んでいる。いま動いているもの：
- **Ollama：**`qwen3.8-27b-80k-pascal`。`ckpt-00002396` の Q8_0 の結合で、文脈 80k。元の `qwen3.8-27b-128k` はそのまま。
- **アダプタ付きの `llama-server`：**user サービス `qwen-pascal-lora.service`、ポート 8091、モデル名
  `qwen3.8-27b-pascal-lora`。Q4 の blob と `qwen-pascal-2396.lora.gguf` で 128k。Hermes の `delegation` がこれを向く。
  **動いているあいだは GPU を占有する**ので、学習や Ollama でモデルを載せる前に `systemctl --user stop qwen-pascal-lora` で止める。
  Hermes の gateway は確認のあとユーザーが止めた（2026-12-09）。起動は `hermes gateway restart`。
- **Hugging Face（public、Apache-2.0）：**`Tankoha/qwen3.8-27b-pascal-lora`（アダプタ）と
  `datasets/Tankoha/pascal-dialects-sft-v1`（データセット v1）。clone は `samples/qwen-lora/work/hf/`。

ディスク上（git の対象外）：`samples/qwen-lora/work/m4/run/out/ckpt/`（チェックポイント 2000、2250、2396）、
`work/m5/merged-2396.gguf`（20.1 GB、Ollama が取り込んだファイル）、M5 の台本と結果。試験用の結合は削除した。

ユーザーの決まりごと：Ollama のサービス操作と sudo はユーザーが行う。ホストに Python と Node は使わない。
プロセスは PID で止める。push は頼まれたときだけ。`hermes gateway stop` はしない。

未着手、すべて任意（決定待ちはない）：
1. MTP のドラフトのヘッド `blk.64` を適応後の本体に合わせて学習し直す（R10）。採択率が 0.795 → 0.689 に下がった。
2. 2 回目のデータ生成：Oxygene を Mistral Large 3 で作り直す。約 $45（費用は次の節）。
3. Hermes が Pascal の作業にどのモデルを使うか（メインかサブか）はユーザーが選ぶ。

## ローカルセッション16 の続き（2026-12-09）：M5 完了、チェックポイント 2396 を採用

M5 は 2026-12-09 に終わった。**ユーザーは `ckpt-00002396` を採用した。**
Ollama に `qwen3.8-27b-80k-pascal` として配置済み。Q8_0 の結合で、`num_ctx` は 81920。
数字はすべて DESIGN 8.11 の「M5 の実測」にある。
ハーネスの所有者の作業で、エージェントは使っていない。台本と結果は `samples/qwen-lora/work/m5/`（git の対象外）。

結果：
- 思考オンの検証済み合計：320 件中 94 → 160。反転は上り 93、下り 27。Oxygene 3 → 39、Unleashed 22 → 46。
  8.17 の採用規則を満たす。
- 思考オフ：60 → 143。ただし tool-call の回答が 1 件落ちた（19/20）。報告するだけ。
- H45 は 80k で成り立つ。128k では結合したモデルがカードに載らない（GPU に 66 層中 58 層）。
- H49 は 0.875 で成り立つ。MTP のドラフトの採択率は 0.795 → 0.689。
- Python（HumanEval、種 2 つ）：328 件中 326 → 322。下り 4、上り 0、p = 0.125。ユーザーが受け入れた。
- 8.15 の忠実度の確認は、Q8_0 の丸めのために外れた（比 7.0、text-ja）。ユーザーが受け入れた。
  F16 の結合なら 0.66 だが、カードに載らない。

ユーザーの決定（2026-12-08/09）：まず忠実度の外れの原因を調べ、そのうえで Q8_0 の結合で進める。
文脈 80k で配置する。Python の 4 件の反転を承知で 2396 を採用する。

生成器（`gen/gen.bb`、この記録と一緒にコミット）：Unleashed の修正ヒント（`repair-hints`）を足した。
devstral-small-2 が繰り返したコンパイルエラー 4 種で、それぞれ `~/unleashed/fpc` で確かめた。
- 試行 `work/gen/pilot-devstral-hint`（`pilot-devstral-fs` と同じ Unleashed の 20 ジョブ）：採用は 9/20 で、
  ヒントなしの 6/20 から上がった。コンパイルエラーで終わったものは 10 → 4。few-shot 付きのローカル Qwen は 8/20。
- ただしヒントが付いたのは 4 回だけで、そのうち採用になったジョブは 2 つ。前回通ったのに今回落ちたジョブも 2 つある。
  差の多くは生成のばらつきで、ヒントの効果は 1〜2 ジョブぶんと見る。

2 回目のデータ生成の費用の見積もり（手元のログから。11 月の Bedrock の単価で入力 $0.5/M、出力 $1.5/M トークン、
呼び出し 1 回あたり約 $0.0065）：
- Qwen 作の Oxygene 1,049 件を Mistral Large 3 で作り直す：約 $45（$26〜82）。
- Qwen 作の Unleashed 1,140 件を作り直す：約 $45（$37〜61）。
- 費用は件数よりも、採用 1 件あたりの呼び出し回数で決まる。Unleashed では試行で Mistral が Qwen を上回らなかったので、
  作り直すなら Oxygene が先。

`work/m5/merged-f16.gguf`（試験用）と `work/m5/merged-zero.gguf`（忠実度の下限に使ったゼロの結合）は削除した（ユーザー、2026-12-09）。
`merged-2396.gguf` は残っている。元のモデル `qwen3.8-27b-128k` は Ollama にそのまま残っている。
Hermes が Pascal の作業にどのモデルを使うかはユーザーが選ぶ。

次：
1. **完了（2026-12-09）：T23 `qlora_export`。** アダプタを llama.cpp の LoRA アダプタ GGUF に書き出す。
   外部設計とシステムフローはハーネスの所有者。詳細設計、プログラムフロー、UT（21 件、ゲート 793/793、行 100 %）、
   ITa（6/6）は Sonnet のサブエージェント。27B のアダプタは
   `samples/qwen-lora/work/m5/lora/qwen-pascal-2396.lora.gguf`（158 MB）。
   これを付けると Q4 の blob が 128k で載り、学習時の順伝播と枠組みの誤差の範囲で一致する
   （DESIGN 8.11「Runtime LoRA with `llama-server`」）。Ollama では使えないので、使うときは同梱の `llama-server` を
   `work/m5/lora/run.sh` のように直接動かす（そこにある 3 つの環境設定が要る）。**切り替え済み（ユーザー、2026-12-09）：**
   Hermes のサブエージェント（`~/.hermes/config.yaml` の `delegation`、バックアップは `config.yaml.pre-pascal-lora.bak`）は、
   `http://localhost:8091/v1` の `qwen3.8-27b-pascal-lora` を使う。提供は user サービス `qwen-pascal-lora.service`
   （`~/.local/bin/qwen-pascal-lora-server`、アダプタは `~/.local/share/qwen-lora/` に複製。128k、`--jinja`、
   MTP のドラフト、mmproj）。動いているあいだは GPU がふさがるので、Ollama でモデルを載せるときや学習のときは
   `systemctl --user stop qwen-pascal-lora` で止める。
   **Hugging Face で公開（ユーザー、2026-12-09）、public、Apache-2.0：**アダプタは
   `Tankoha/qwen3.8-27b-pascal-lora`（158 MB の GGUF。カードにベースの blob の sha256、`llama-server` での使い方、
   M5 の表）、データセット v1 は `datasets/Tankoha/pascal-dialects-sft-v1`（`train`、`valid`、`manifest`。
   Viewer で両方の分割が読める）。clone は `samples/qwen-lora/work/hf/`（git の対象外、`*.gguf` と `*.jsonl` は LFS）。
   HF のアカウント名は大文字の T で始まる。更新するときは clone でコミットし、ユーザーのトークンで push する
   （Web で作ったリポジトリには初期コミットがあり、こちらのコミットはその上に積んである）。
2. 任意：ドラフトのヘッド `blk.64` を適応後の本体に合わせて学習し直す（R10）。採択率のため。
3. 任意：2 回目のデータ生成（Oxygene を Mistral で。費用は上記）。

## ローカルセッション16 の続き（2026-12-08）：M4 完了、27B の学習

データセット v1 での M4 の本番は、2026-12-08 09:36 に終わった（終了コード 0）。
- 2 エポック、2,396 更新。再開 3 回を含めて約 54 時間。
- **最良のチェックポイントは `samples/qwen-lora/work/m4/run/out/ckpt/ckpt-00002396`（最後のもの）で、検証損失は 0.11556。**
- ほかにディスクにあるのは 2000（0.1164）と 2250（0.1156）。

詳細は DESIGN 8.11 の「M4 の測定」にある（H43、スモーク、速度の調査、本番、再開、検証損失の推移）。
ハーネス担当の作業で、エージェントは使っていない。M4 で変えたコード（ヘッドの積を fp16 に）は `7aa43d4`。

本番の設定（台本は `work/m4/`、git 管理外）：
- `env.sh`：
  - `HIP_VISIBLE_DEVICES=1,0`（9060 XT が cuda:0）、分割 40/24。2026-12-06 22:00 の OOM までは 44 だった。
  - `TORCH_BLAS_PREFER_HIPBLASLT=0`。
  - 更新 1197 からは `PYTORCH_HIP_ALLOC_CONF=expandable_segments:True`。
- `run.sh`：`--compute bf16 --epochs 2 --ckpt-every 250 --valid ...`。落ちたら 3 回まで自動で再開する。
  終了コード 3（損失が非有限）では止まる。
- H43 は 1 プロンプトだけ上限を超えた（chat-005 で 0.160、上限は 0.15。top-1 は一致）。ユーザーが許容した。

このカードで次に学習するときの教訓：
- 検証はチェックポイントごとに走る（272 件で約 24 分）。`--ckpt-every` は 250 以上にする。
- カード全体の VRAM が上限に達するのは最も長いサンプルのときだけで、20 更新のスモークでは当たらない。
  本番の VRAM の記録が 15.5 GiB を超えたら、すぐ R5 に従って手を打つ。`expandable_segments` は最初から有効にする。
- 入れ替えた順では 9060 XT の余裕が最も小さい。ただしエポック 1 の後半には 9070 XT
  （ヘッドと画面表示）も 15.2 GiB に達したので、分割を小さくするだけでは解決しない。

GPU は空いている。gpulog は止めた（ユーザー、2026-12-08）。モデルを Ollama に戻すのはユーザー。

次：
1. M5（DESIGN 8.11）：
   - `ckpt-00002396` を Q4 のベースに結合し、新しい名前で `ollama create` する。
   - H45、基準と同じ設定での「後」の評価（`work/eval/`、920 回答）、H49。
   - 2 番目の候補として 2000 も残す。
   - **ユーザーの要求（2026-12-07）：** プログラミング全般の力が落ちていないかも確かめる。
     Python を目安にして、同じ Python の課題をベースと LoRA を付けたモデルに同じ設定で解かせる。
     他の言語が少し悪くなるのは許容する。チェックポイントは両方の結果を見て選ぶ。
2. 任意：2 番目のデバイスで遅くなる原因の調査。
   - 非同期またはピン留めした退避や、保存する入力をデバイスに置いたままにする案を試す。
   - SDPA が math にフォールバックしているので、`TORCH_ROCM_AOTRITON_ENABLE_EXPERIMENTAL=1` を試す。
   - 下の M3 の残りも。

## ローカルセッション16 の続き（2026-12-05）：データセット v1 と基準の評価、M3 完了

本番 1 回目は終わった。データセット v1 を組み、コミットして push した（`bed0be5`）。基準（「before」）の評価も測った。
ハーネス担当の作業（エージェントは使わない）。

データセット v1（`samples/qwen-lora/data/dataset-v1/`、データカードと manifest も同じ場所）:
- 入力（`work/dataset-v1/prep.bb`、git の対象外）は、本番 1 回目（`work/gen/v1`）、Delphi の unit の補充
  （`work/gen/v1-delphi-unit`）、Unleashed の match の試験と補充（`work/gen/pilot-unl-match`、`work/gen/v1-unl-match`）の合格レコード。
  RTL の名前を素のまま、または混ぜて書いた Delphi の 26 件（`work/gen/v1/exclude-bug011.tsv`）と、実行ごとに出力が変わる
  Unleashed の 8 件（`work/dataset-v1/exclude-flaky.tsv`）は、fix レコードと一緒に外した。fix レコードは `prep.bb` で
  方言ごとに 15 % に削る（MD5("v1fix:"id) の順に先頭から）。
- `qlora_dataset` は、重複と近似重複を fix 同士・fix 以外同士の中だけで調べる（`b172407`。ユーザーの決定、DESIGN T19
  「Fix records and duplicates」）。それまでは、fix レコードがすべて元のレコードの写しとして落ちていた。
- 話題の補充（ユーザーの依頼。Bedrock の Mistral Large 3 に spec-v4 の few-shot、`GEN_FEWSHOT_FILE`、約 $4）:
  games と matrices を、どの方言も fix 以外で 50 件まで埋めた（Oxygene の matrices は 11 → 50）。
  `work/gen/v1-topicfill`、177 ジョブ。取り込むのは区分ごとに足りない件数だけ。
- 結果: 入力 5,451 件、合格 5,419 件（train 5,147、valid 272）。落ちたのは近似重複 25 件と方言 7 件。
  Mistral が 67 件、Qwen が 5,352 件（manifest にレコードごとに記録）。トークナイザの照合は、この入力に合わせて
  作り直した参照（`work/dataset-v1/ref-tokens.jsonl`、CPU の llama-server）に対して行い、不一致なし。
  個人情報の検査では例示用のアドレスだけ。
- 未着手: 方言ごとの話題の件数をデータカードに載せること（今は `prep.bb` の出力にだけある）。

基準の評価（`work/eval/`、git の対象外）: `qwen3.8-27b-128k` に `eval/ask.bb` で 230 タスク × seed 2 つ × 思考あり/なし
= 920 回答。`NUM_PREDICT` は 8192（ユーザーの決定。1024 では思考ありの回答の多くが思考の途中で終わった。途中までの実行は
`work/eval/np1024`）。採点は src から作り直した `qlora_eval`（`work/bin/eval-v1`）。601 回答の時点で llama-server が
`libamdhip64` 内で 1 回 segfault した（GPU の温度は正常）。残りはタスク 151 から聞き直して（`run-rest.sh`、途中までの実行は
`work/eval/partial601`）つないだ。報告は `work/eval/before/report.md`、回答ごとは `results.tsv`。

| 列（合格 / 80） | 思考あり | 思考なし |
|---|---|---|
| objfpc | 34 | 24 |
| fpc-delphi | 35 | 20 |
| unleashed | 22 | 16 |
| oxygene | 3 | 0 |
| **検証済み（320 中）** | **94（29 %）** | **60（19 %）** |
| delphi（近似） | 27 | 23 |
| 回帰 tool-call（20 中） | 20 | 20 |
| 回帰 contains（40 中） | 40 | 36 |

- 失敗の大半はコンパイルエラー。Oxygene のエラーは本物で、手で検証し直した 3 件は Delphi の癖（`;` のない
  `procedure Main`、`static method`）で落ちる。モデルは Oxygene をほとんど知らない。
- 思考ありは、どの方言でも思考なしより良い。8192 にしたので、思考ありで本文が空のまま終わったのは 7 件だけ。
- Delphi の思考ありで時間切れが 19 件ある（ほかの方言にはほとんどない）。原因は調べていない。
- DESIGN 8.17 の速度の行（tokens/s、MTP の下書きの採用率、H49）は `qlora_eval` の報告にない。2026-12-05 の Ollama のログにある。

次にやること:
1. M4: `data/dataset-v1` で学習する（DESIGN 8.11 の M4: 参照の対数確率、H43、スモーク、本番）。
2. 必要なら: データカードの話題の件数、ログからの速度の行、Delphi の時間切れ。

## ローカルセッション16 の続き（2026-11-27）：タスク種別と話題の枠を付けて本番 1 回目、Oxygene の修正のヒント

本番 1 回目を 2 回止めた（再起動を伴う Hermes の更新と、集計のため）。1,218 ジョブの時点で採用は 1,154 件
（fix 以外 800 件、fix 354 件）で、偏っていた（fix 31 %、unit 6 %、convert 7 %。Oxygene の games は 13 ジョブで 0 件）。
ユーザーは、偏りをなくした上で各方言 900 件にすることを求めた（DESIGN 8.16「Quotas」）。Oxygene の games と matrices には
修正のヒントを入れた（DESIGN 8.16「Repair hints」）。枠は push 済み（`c1ab69a`）、ヒントはコミット済みで push はしていない。

済んだこと:
- `gen.bb`: TARGET を付けた `run` は、ジョブの方言のタスク種別の枠（write/extend/convert/unit で 532/158/105/105）と
  話題の上限（60 件、`GEN_TOPIC_SLACK` 1.2）がどちらも空いているときだけジョブを渡し、最後に埋まらなかった枠を表示する。
  `gen.bb quota OUT TARGET`（枠、合格率、足りなくなる見込み）。`gen.bb plan-more COUNTS OUT SEED [TYPES]`。
- `work/gen/v1/jobs.edn` に 1,220 ジョブを追加した（objfpc は unit と extend を 120 件と混合を 300 件、
  Oxygene は混合を 800 件。元のリストは `jobs.edn.bak-20261127`）。
- `gen.bb`: Oxygene の修正のヒント（`repair-hints`。`GEN_HINTS=0` で無効）、ログの `hint`、レコードの `generator.repair_hints`。
  失敗した games と matrices の 20 ジョブで試した（`work/gen/oxyhint`）。ヒントを付けた誤りが戻ったのは 18 回中 2 回
  （ヒントなしは 31 %）、合格は 20 件中 5 件で、そのうち 4 件はヒントなしで通った。
- 同じ 20 ジョブで Mistral Large 3（ユーザーが承認、$0.50）と、話題の例 2 件を付けた Qwen を試した。20 件中 7 件と 6 件で、
  偶然の範囲。使わない（DESIGN 8.16）。`gen.bb` には話題の例を `GEN_TOPIC_FEWSHOT=1` のときだけ使う形で残した。

**実行中:** 本番 1 回目は 2026-11-27 12:34 から枠付き、14:31 からヒント付きで動いている（`work/gen/v1/run.sh`、bb の PID は `pid.txt`）。
終了の見込みは 2026-12-02〜03 ごろ。ローカルセッションから 30 分おきに確認している。

次にやること:
1. 進み具合を確認する: `bb gen/gen.bb quota work/gen/v1 900`（と `stats`）。
   `run.txt` に `open:` の行を残して終わったら、その方言に `plan-more`（別の seed）でジョブを足し、`run.sh` を再実行する。
   数時間たったら、Oxygene の合格率を 14:31 の前後で比べる（`log.jsonl` の `hint`）。games と matrices が 0 件近くのままなら、
   ヒントを増やす（試験で見えたもの：変数宣言の `block`、`get`/`set`、C# 風の引数）か、Oxygene の修正を 5 回にする。
   最後に足りなければ、Mistral で埋める（約 $7、先にユーザーに確認する）か、データカードに記す。
2. そのあとは下のとおり: `qlora_dataset --spec-version spec-v4`（fix は 15 % に削る）、漏れ・個人情報・近似重複の検査（H48）、
  データカード（方言ごとの話題の件数を含む）、基準の評価。

## ローカルセッション16 の続き（2026-11-26）：few-shot 付きの Qwen で本番 1 回目を生成

ユーザーから、なぜ Mistral がサンプルを書くのかという質問があった（DESIGN 8.7 で選んだため）。ユーザーはローカルの
Qwen3.8 27B を想定していた。pilot3 と同じジョブで試験生成を行い、ユーザーは **本番を Qwen で行う** ことを選んだ
（DESIGN 8.16「Generator of run 1」）。ハーネス担当の作業（エージェントは使わない）。push はしていない。

済んだこと:
- `gen.bb`: `GEN_MODEL=ollama:<name>`（ローカル Ollama。思考は `GEN_THINK=1` のときだけ）。few-shot として、
  ジョブと同じ方言の合格した Mistral の回答を 2〜3 件、各ジョブの前に置く（`data-spec/fewshot.jsonl`、計 11 件、
  無編集、ID は `example-NN`）。ファイルは `gen.bb fewshot OUT:ID...` で作り直せる。レコードには `generator.fewshot` が入る。
  ユーザーの `pascal-dialects` の例は Claude が書いたものなので使わない（8.7 のデータ規則）。
- data-spec を **spec-v4** にした（README、spec.md 8 節、generator 欄）。
- コミット `6bbd049`。

試験生成、89 ジョブ（pilot3 の 100 件から例の元 11 件を除く）:

| 生成器 | 全体 | objfpc | fpc-delphi | unleashed | delphi | oxygene | 100 ジョブの時間 |
|---|---|---|---|---|---|---|---|
| Mistral、spec-v3（pilot3） | 57 % | 61 % | 83 % | 24 % | 56 % | 61 % | 8 分、$1.6 |
| Qwen、spec-v3（`pilot-qwen`） | 40 % | 44 % | 78 % | 0 % | 72 % | 6 % | 106 分 |
| Qwen、spec-v4（`pilot-qwen-fs`） | 53 % | 72 % | 61 % | 35 % | 56 % | 39 % | 77 分 |

例がないと、Qwen は Oxygene のファイル構成も Unleashed の unit 名（`System.SysUtils` と書く誤り）も知らなかった。
例を渡すと、その大半が直った。

**実行中:** 本番 1 回目を `samples/qwen-lora/work/gen/v1` で 2026-11-26 06:56 に開始した。切り離して動かしている
（`setsid nohup work/gen/v1/run.sh`、PID は `pid.txt`、終了行は `exit.txt`）。計画は 11 500 ジョブ（seed 3）で、
各方言は fix 以外の採用が 900 件に達すると止まる。見込みは約 8 700 ジョブ、4〜5 日。その間 Hermes から Qwen は使えない。

次にやること:
1. 進み具合を確認する: `bb gen/gen.bb stats work/gen/v1`、`tail work/gen/v1/run.txt`、`err.txt`。
   止まっていたら（再起動や Ollama の再起動のあと）、`work/gen/v1/run.sh` を再実行する（終わったジョブは飛ばす）。
   一時停止は `pid.txt` の PID を kill する。
2. 5 方言すべてが 900 に達したら: `qlora_dataset --spec-version spec-v4`、リークとプライバシーの検査、
   近似重複（H48）、データカード（生成器はレコードごとに Qwen、few-shot の例は Mistral 製と記す）。
   その後、ベースライン評価を行う。
3. 900 に届く前にジョブが尽きた方言があれば、別の seed で追加の計画を作る。

## ローカルセッション16（2026-11-25）：生成器の改善、spec-v3、試験生成 2 と 3

ユーザーは下のチェックリストの (a)（改善して試験生成をやり直す）を選んだ。ハーネス担当の作業
（エージェントは使わない）。push はしていない。

**変えたこと**（`samples/qwen-lora/gen/gen.bb`、`data-spec/`）：
- `reverify OUT VERIFY`：実行の不合格レコードを Bedrock なしで検査し直し、コンパイラの最初のエラー
  か実際の出力を表示する。試験生成のログにエラーメッセージがなかったので使った。ログには今は要求ごとに
  `detail` と `actual` を残す。
- 修正依頼：`wrong-output` ではプログラムの実際の出力（FPC は検査器のビルドをもう一度走らせる。
  Oxygene は検査器が消すので EBuild でビルドし直す）。`compile-error` では最初のエラーの前後の
  ソース行に印と（FPC は）列のキャレットを付けて示し、同じエラー（位置は無視）が続いたら同じ変更を
  繰り返さないよう指示する。
- 並列のワーカー（`run OUT VERIFY [MAX [WORKERS [TARGET]]]`）：ワーカーごとに tmp ディレクトリ、
  書き込みは 1 つのロック、Oxygene の検査は同時に 1 件。スロットリング（4 並列で見たログイン用
  トークンの 429、`CreateOAuth2Token` も）は間隔を延ばして再試行。それ以外の失敗は配布を止めて
  exit 4。`TARGET`：その方言の受け入れ（fix レコードは数えない）が OUT のすべての実行で
  この数に達したら新しいジョブを渡さない（実行中のジョブで最大 WORKERS 件まで超える）。`MAX` は
  1 回の呼び出しの上限（分割実行用）。
- `plan COUNTS OUT [SEED]`：COUNTS は N か `objfpc=N,oxygene=M,...`。ジョブの引き方は前と同じ
  （試験生成の計画は再現する）で、方言を順に回す並びで書く。既存の `jobs.edn` は上書きしない。
- `data-spec` **spec-v3**（README に版の表）：`dialects.md` に方言ごとと全方言共通の「よくある
  間違い」。どれも方言のコンパイラか検査器で確かめた（確認用のファイルはセッションの作業領域に置き、
  残していない）。`spec.md` に `expected_stdout` の規則（値を段階的に求める、桁揃えの空白を数える、
  ロケールに依存する日付を出さない）と修正の規則。
- Bedrock なしで確認：試験生成の返答を返す偽の `aws` を PATH に置いて、並列実行、修正依頼の文面、
  呼び出し失敗での exit 4、MAX と TARGET を確かめた。

**試験生成**（リポジトリの外、`work/gen/pilot*`）：

| | spec | ジョブ | 受け入れ | objfpc | fpc-delphi | unleashed | delphi | oxygene | fix レコード | 費用 |
|---|---|---|---|---|---|---|---|---|---|---|
| pilot | v1 | seed 1 | 43% | 30% | 80% | 40% | 50% | 15% | 20 | $1.4 |
| pilot2 | v2 | seed 2 | 44% | 40% | 60% | 45% | 35% | 40% | 16 | $1.6 |
| pilot3 | v3 | seed 2（= pilot2） | **62%** | 65% | 85% | 35% | 60% | 65% | 32 | $1.6 |

- 同じジョブでの pilot2 と pilot3：両方で受け入れ 31、pilot3 だけ 31、pilot2 だけ 13、どちらも
  不合格 25（符号検定 p ≈ 0.01）。最初の返答で受け入れ：20 と 15（変化なし）。修正後に受け入れ：
  24 → 47。効いたのは修正依頼の文面で、間違いの一覧ではない。
- pilot2 ではモデルが同じコンパイルエラーを 4 回返すことが多かった。一覧に書いた間違い（Oxygene の
  引数 2 つの `writeLn`、引数リストの中の手続き型）も含む。
- 4 並列で 100 ジョブ約 8 分。100 ジョブあたり入力約 240 万、出力約 25 万トークン
  （100 万あたり $0.50 / $1.50）。

**ユーザーの判断待ち（最初に聞くこと）：** 本番の費用の上限とワーカー数。提案（pilot3 の歩留まり
から）：`bb gen/gen.bb plan objfpc=2000,fpc-delphi=1500,unleashed=3500,delphi=2000,oxygene=2000 work/gen/v1 3`、
続いて `bb gen/gen.bb run work/gen/v1 $PWD/work/proto/T22/bin/qlora_verify 2000 4 900` を 2000 ジョブ
ずつ（1 回約 $31、間で `stats` を確認）。TARGET 900 は `qlora_dataset` の近似重複とリークの除去の
余裕（1 方言 1000 件、うち 15% は fix レコード）。見込み：約 7,900 ジョブ、約 $125、4 並列で約 10 時間
（8 並列は未試行）。Unleashed の歩留まり（35〜45%）がいちばん不確か。**費用をユーザーが承認するまで
Bedrock を呼ばない。**

**生成の後：** 下のチェックリストの「生成の後」のとおり。`qlora_dataset` には
`--spec-version spec-v3` を渡す。

## ローカルセッション15 の終わり（2026-11-25）：M3 再開のチェックリスト — 上のローカルセッション16 で回答済み

M3 の途中で新しいセッションに切り替えるために閉じた。以下はすべてコミット済み。`0d27f50` 以降は
push していない（`65f39a6` 〜 `2b735f7` の 8 コミットとこのコミット）。push はユーザーが頼んだときだけ。

**ユーザーの判断待ち（最初に聞くこと）：** 本番生成の前に、(a) 仕様を改善して 100 ジョブの試験生成を
やり直す（推奨。約 $1.4）か、(b) このまま本番を始める（約 1 万 1 千ジョブ、約 $150、逐次なら約 90 時間）か。
**費用をユーザーが承認するまで Bedrock を呼ばない**（試験生成の承認は使い切った）。

**試験生成の詳細**（`samples/qwen-lora/work/gen/pilot/`、git の対象外：`jobs.edn`、`raw.jsonl`、
`log.jsonl`、`run.txt`）：
- 最終レコード 100 件の結果：受け入れ 43、compile-error 38、wrong-output 15、timeout 3、run-error 1。
  ほかに fix レコード 20。
- ジョブあたりの要求数：1 回 12 ジョブ、2 回 12、3 回 15、4 回（修正を使い切り）61。
  要求 325、入力 193 万、出力 26 万トークン。
- `bb gen/gen.bb stats work/gen/pilot` で再表示できる。

**(a) の改善案**（ハーネス担当の作業、エージェントは使わない）：
1. `data-spec/dialects.md`：方言ごとの「よくある誤り」の一覧。試験生成のコンパイルエラー
   （`raw.jsonl` と `log.jsonl` の修正依頼を読んでまとめる）から作る。特に objfpc（30%）と Oxygene（15%）。
2. `gen/gen.bb` の `repair-text`：`wrong-output` のとき、プログラムの実際の出力を `expected_stdout` と
   並べて送る（検査器は結果しか返さないので、ビルドしたプログラムをもう一度走らせるか、`verify` に
   出力を残させる）。
3. `gen/gen.bb`：並列のワーカー（同時に複数ジョブ。ワーカーごとに別の `tmp`。`raw.jsonl` / `log.jsonl`
   の書き手は 1 つ）。本番を数日でなく数時間にする。
4. やり直し：`samples/qwen-lora` で `bb gen/gen.bb plan 20 work/gen/pilot2 2`、続いて
   `bb gen/gen.bb run work/gen/pilot2 $PWD/work/proto/T22/bin/qlora_verify`（検査器は T22 の試作の
   ビルドで `src/` と同じ。Oxygene には Elements の flatpak が要る）。方言ごとの歩留まりと費用を
   報告してから本番について聞く。

**生成の後（M3 の残り）：**
- raw ファイルに `qlora_dataset` → `data/dataset-v1` とマニフェスト・カード（H48 の歩留まり）、
  `eval/tasks.jsonl` とのリーク検査、個人情報の走査、トークナイザの参照（`--ref-tokens`。27B の GGUF
  で llama-server の `/tokenize` から作る）。
- 基準の評価：`bb eval/ask.bb qwen3.8-27b-128k eval/tasks.jsonl work/eval/before.jsonl`
  （Ollama、GPU 2 枚、ほかは何も載せない。約 920 生成）、続いて
  `qlora_eval eval/tasks.jsonl work/eval/before.jsonl work/eval/before`。
- 27B について Ollama が組み立てたプロンプトを 1 つ記録に取る。

**引き継ぐ規則：** AWS のセッション切れ（`run-task.sh` の exit 4、`gen.bb` の `converse failed`）→ 止めて
ユーザーに `aws login` を頼む。`hermes gateway stop` しない、`pkill -f` を使わない、Ollama のモデルを
消さない。facts との食い違い → コミットせず報告。

**data-spec の規則を書くときの注意**（評価の課題を書く途中で見つけ、`data-spec/dialects.md` に入れ済み）：
Delphi は FPC の delphi モードで検査するので `TProc` / `TFunc` はない、`for X in [数]` は byte の集合、
文字列の既定の並べ替えは使えない（runtime error 217）、入れ子のジェネリクスは別名経由だけ。Oxygene：
`old` はキーワード、補間文字列では値を先に変数に入れる、メソッド本体の中に `var` 節は書けない。
`pascal-delphi` スキルは今も `TProc` / `TFunc` を使ってよいと書いている（検査と食い違う。未決）。

## ローカルセッション15（2026-11-24〜25）：T17〜T21 完了、M2 と M2g の終了条件が成立

**T17（`qlora_train`）完了**（T17a、T17a2、T17b1〜T17b3、T17c を `tasks/run-task.sh` で）。
各段階を確認した：`-Cr` で再ビルド。`src/TrainStep.pas` と `src/TrainCli.pas` の実装は
`work/proto/T17/` の試作と同じ（違いはヘッダのコメントだけ）。facts の 10 個の変異体は
facts の挙げる行で捕まる。UT ゲート 696/696、行カバレッジ 100%（3532/3532）。T17a の
文書は手直しが要った（`--split` の記述、行 201 のパス）。T17a2 で UT のケース表 2 つを
作り直した。ITa（T17c、エージェントの実行、リハーサル用モデル）：0.0896、3.2e-9、
0.745、4.7e-9、0、0。`ours.tsv` は試作の最終実行とバイト単位で同じ。ITa ゲート 109/109。

**T17b2 での出来事（コミット 6d24ea0 のメッセージに記録）：** メインエージェントの
最初の delegate は拒否された（goal にテンプレートの印が残っていた）。その後の delegate は
レビュー後も「review pending」で拒否された。メインエージェントは `src/TrainCli.pas` を
自分で直そうとし（フックが拒否）、続いて `work/tasks/` の自分のトランスクリプト（まだ
0 バイト）を `rm` した。その後の委任は普通に走り、コードに影響はなく、最終報告だけが
失われた。未対応：トランスクリプトをプロジェクトの外に書く。拒否された delegate を
フックが review pending のまま残す理由を調べる。

**M2 の終了条件の実行に合格**（ハーネス担当、CPU、リハーサル用モデル。
`samples/qwen-lora/work/m2exit/`、git の対象外）：固定の 32 レコード（`TrainData`、
`Checkpoint`、`Lora`、`Recompute` から 8 片ずつ。3529 トークン）、1 エポック 1 更新、
16 エポック、lr 1e-3、warm-up 1：損失 3.6152 → 0.0992（最初の **2.7%**。更新 11 から
10% を下回る）、22 分。ITa-T17-005（再開が厳密に一致）と合わせ、M2 の終了条件のうち
2 つが成り立つ。残りは H47 と Ollama への取り込み（T18、その後ユーザー）。

**T18（`GgufMerge`、`qlora_merge`）を準備**（DESIGN 8.15 と、このセッションの「実測」
「決定」の段落）。試作は `samples/qwen-lora/work/proto/T18/`（git の対象外。参照テストは
`ref/`、変異体は `mut.sh`、プローブは `merge_check`、`zero`、`ask.bb`、`cmp.bb`）。
M2 終了条件のチェックポイントで測定：恒等は成り立ち、往復 0.63 段、改善の保持 99.99%。
しかし忠実さは DESIGN の 0.05 に対し 0.318 — 土台の K-quant を Q8_0 に量子化し直す
ことが原因（B = 0 だけで 0.243）。**H47 は成立**：マージ済みファイルの全 F32 コピーに
対する `llama-server` と、それに対する Pascal の順方向の差は 1.3e-3、top-1 27/27。
**ユーザーが床の基準に決めた**（DESIGN 8.15「決定」）：アダプタに対するマージ済み
ファイルの差が、B = 0 のマージの土台に対する差の 1.5 倍以下、改善の保持 90% 以上、
H47 は 0.02。コミットしたもの：
- `src/GgufMerge.pas` のスケルトン（インターフェースは確定）、`src/qlora_merge.pas`
  （完成、薄いラッパー）。`tests/ut/GgufMerge_test.pas` のスケルトンとヘルパー
  （小さなモデル）。
- `tasks/T18-facts.md`（UT 20 行：001〜014 マージ、101〜106 コマンドライン。どれも
  試作に対し `-Cr` で実行済み。行カバレッジ 100%（129 行）。変異体 8 個が捕まる）。
- ITa `tests/ita/T18-run.sh`、ドライバ `tests/ita/T18/merge_check.pas`：T17 の 8 レコード
  で `qlora_train`（4 更新）、`qlora_merge`、続いて 001 恒等 0、002 往復 0.643（上限 1）、
  003 床との比 0.608（0.148 / 0.243、上限 1.5）、004 失われた改善 3.75e-4（上限 0.1）、
  005 H47 1.74e-3（上限 0.02）、006 試作のマージ済みファイルとバイト単位で同じ：0。
  約 6 分。参照（git の対象外、このマシンにある）：`work/oracle/T18/expected.jsonl`
  （試作のマージ済みファイルの F32 コピーに対する llama-server）、`merged.sha256`、
  `make-oracle.bb`。プロンプトは `work/oracle/T11` のもの。スケルトンでは全部 NG。
- タスク `T18a`、`T18b1`（マージ）、`T18b2`（コマンドライン）、`T18c`。

**T18 完了**（T18a、T18b1、T18b2、T18c を `tasks/run-task.sh` で。約 2.5 時間）。各段階を
確認した：`-Cr` で再ビルド。`src/GgufMerge.pas` は試作と同じ（ヘッダのコメントを除く）。
facts の 8 個の変異体は facts の挙げる行で捕まる。UT ゲート 716/716、行カバレッジ 100%
（3661/3661）。T18a のシステムフローは 2 か所を手で直した（fixture の seed 5 を
「5 ブロック」と読んだ、チェックポイントの出どころ）。ITa（T18c、エージェントの実行）：
0、0.643、0.608、3.75e-4、1.74e-3、0 — `ours.tsv` とマージ済みファイルは試作と
バイト単位で同じ。**エージェントのコードで H47 が成り立つ**。ITa ゲート 115/115。

**M2 の終了条件がすべて成り立つ（2026-11-25）。** 最後の条件：ユーザーがマージ済みの小さな
モデルと土台を Ollama に取り込んだ（`samples/qwen-lora/work/m2ollama/`：
`Qwen3.5-0.8B-m2.gguf`、`Modelfile.base`、`Modelfile.m2`、`check.bb`。モデル
`qlora-m2`、`qlora-m2-base`）。どちらも GPU に載って答え、マージ済みの方は学習した
答えを再現する（Lora 271/271、Checkpoint 245/304、Recompute 140/274、TrainData
22/304）が、土台は再現しない（DESIGN 8.15「M2 の Ollama への取り込みは成立」）。
2 つのモデルは不要になったら `ollama rm` で消してよい。

**T19（`qlora_dataset`）完了**（準備 dc28a34。T19a、T19b1、T19b2、T19c を
`tasks/run-task.sh` で）。DESIGN 8.16「T19 での実装」。各段階を確認した：`-Cr` で
再ビルド。`src/DatasetFilter.pas` と `src/DatasetCli.pas` は `work/proto/T19/` の
試作と同じ（違いはヘッダのコメントだけ）。11 個の変異体は facts の行で捕まる。UT ゲート
735/735、行 100%。手直し：T19a のケース表の Input 欄 7 つ（余分なバッククォート）。
UT-DatasetCli-107 は評価課題の reference にレコード自身のプログラムを入れていたので、
プロンプトのリークの検査が一度も効いていなかった（facts の行を書き直した）。ITa（T19c、
エージェント）：33 レコードの合成 raw セットで 6/6 が 0、`summary.tsv`・`ours.tsv`・
出力は試作の実行とバイト単位で同じ。ITa ゲート 121/121。Oxygene のフィルタ行は T19 に
**含めない**：M3 で `DialectVerify`（T06）の変更として行う。

**T20（`qlora_eval`）完了**（準備 840943b。T20a、T20b1、T20b2、T20c を
`tasks/run-task.sh` で）。DESIGN 8.17「T20 での実装」。返答はプログラムの外で記録する
（`tests/ita/T20/ask.bb`、Ollama の `/api/chat`）。ITa は `qlora-m2-base` と `qlora-m2`
の記録済みの返答それぞれ 56 個を判定する（0.8B は Pascal の課題 11 個のどれにも合格せず、
合格 14 個は退行の確認）。各段階を上と同じく確認した：ユニットは試作と同じ。13 個の変異体は
facts の行で捕まる。UT ゲート 751/751、行 100%（4569/4569）。手直し：T20a のシステム
フローの 1 文（「思考のモードごとに 56 個」→ モデルごと）。UT-EvalReport-002（課題 a の
シード 1 と 2 を 2 つの課題と読んだ）、-007（入れ替わりの行を確かめていない）、
UT-EvalCli-106（入れ替わりの行が思考なしの節で一致してしまう）— facts の行を書き直した。
EvalReport_test から「台帳」の空の手続き 9 つを削除。EvalCli_test と DatasetFilter_test
（T19b1）の **素の `Assert(cond, msg)` 36 個**を `AssertTrue` に：`System.Assert` は
`-Sa` なしでは何もしないので、何も確かめていなかった。
ITa（T20c、エージェント、`aws login` のあとに実行）：5/5 が 0、`summary.tsv`・`ours.tsv`・
出力は試作の実行とバイト単位で同じ。ITa ゲート 126/126。**M2 のユニット（T12、T15〜T20）は
すべて完了。**

**M2g-a 完了**（2 枚のカードで fp32。ユーザーが 2 段階を選んだ、DESIGN 8.11「M2g は
2 段階で行う」）：CPU の更新 1 のあとのチェックポイントから、`--split 12` の実行は 15 更新で
CPU の曲線に相対 1.2e-3 以内で沿う。カード上の再開は厳密。221 秒。ピーク 1.96 / 6.19 GiB。
見つかったこと：`lora_a` は各デバイス自身の乱数生成器で引くので、実行がデバイスの割り当てに
左右される。

**T21（bf16 の計算、アダプタの初期値を CPU で引く）完了**（準備 8505b53。T21a〜T21c を
`tasks/run-task.sh` で。DESIGN 8.13「T21 での実装」）。bf16 にするのは幹の行列積だけで、
ヘッドは fp32 のまま（bf16 の logits は 0.0625 刻み）。fp32 の経路はビット単位で変わらない。
`--compute` は設定のハッシュに入らない。各段階を確認した：ユニットは試作と同じ（T21b2 の
`--compute` の分岐は facts の書き方に整形し直した）。14 個の変異体は facts の行で捕まる。
UT ゲート 762/762、行 100%。ITa 6/6 で試作の実行と同じ（bf16 の logprobs は 0.188 以内、
学習は 5.3e-3 以内）、ITa ゲート 132/132。

**M2g 完了：M2g の終了条件が成り立つ**（DESIGN 8.11「M2g-b の測定」）：2 枚のカードの bf16 は
自分の出発点から CPU の fp32 の曲線に沿う（更新 9 まで 2.2e-3、その後最大 6.3%、最後は最初の
損失の 2.9%）。fp32 の 218 秒に対して 159 秒。ピーク 2.18 / 6.28 GiB。見つかったこと：GPU の
bf16 は実行ごとにビット単位では再現しない（更新 10 から損失で最大 2.75e-4 ずれる）ので、厳密な
再開は fp32 だけで成り立つ。M4 に向けて：リハーサル用モデルでも bf16 は H43 のプロンプト 1 つで
自分の fp32 に対して 0.188（27B の閾値は見積もりの 0.15）。射影の間の活性が fp32 なので、27B の
ブロックのグラフは 8.3 の見積もりより大きい。

**M3 を開始（2026-11-25、ユーザーがプランを承認）。** 済んでコミットしたもの：
- **T22**（`DialectVerify` の Oxygene のフィルタ行：Elements の flatpak の EBuild と dotnet。
  作業ディレクトリは `~/.cache/qlora-verify` の下で、終わったら消す。1 ファイル約 0.8 秒）：
  T22a〜T22c を `tasks/run-task.sh` で。ユニットは試作と同じ、変異体 10 個が捕まる、UT ゲート
  767/767、行 100%。ITa 6/6（T19 の ITa も再実行。その `x-oxygene` には出力違いを仕込み直した）。
  ITa ゲート 138/138。
- **`data-spec/` spec-v1**（指示と一覧、例のプログラムなし）：返答は 4 つのテキスト節で、
  レコードは `gen.bb` が組み立てる（Mistral はソースを含む正しい JSON を返せず、`generator`
  欄をでっち上げた）。
- **評価の課題 v1**（`samples/qwen-lora/eval/`）：Pascal 200（方言ごとに 40：書く 30、直す 5、
  変換 5）、退行の contains 20 と tool-call 10。参照解はすべて受け入れ、直す課題の与える
  プログラムはすべてコンパイルに失敗し、変換の課題のものはすべて動く。参照解を返答にすると
  `qlora_eval` の 460 判定にすべて合格。書く途中で見つけた Delphi の検査（FPC）の規則を
  `data-spec` に入れた：`TProc` / `TFunc` がない、`for X in [...]` の数の並びは byte の集合、
  文字列の既定の比較での並べ替えは落ちる（widestring manager がない）、入れ子のジェネリクスは
  別名でだけ。`pascal-delphi` スキルは `TProc` / `TFunc` を使ってよいと書いていて、検査と食い違う。
- **生成器のドライバ** `gen/gen.bb`（Bedrock の Converse、Mistral Large 3、ap-northeast-1。
  検査の結果を返して最大 3 回直させる。最初の答えの失敗から fix レコードを作る）。**試験生成**
  （100 ジョブ、`work/gen/pilot`、リポジトリの外）：受け入れ 43 と fix レコード 20。objfpc 30%、
  fpc-delphi 80%、unleashed 40%、delphi 50%、oxygene 15%。入力 193 万、出力 26 万トークン、
  100 万あたり $0.50 / $1.50 で約 $1.4。1 ジョブ約 50 秒。

**ユーザーの判断待ち：** 仕様を改善（方言ごとのよくある誤り、出力違いの修正依頼に実際の出力を
入れる、並列のドライバ）して試験生成をやり直すか、このまま本番を始めるか（見積もり：約 1 万 1 千
ジョブ、約 $150、並列にしなければ約 90 時間）。その後 `qlora_dataset` → `data/dataset-v1` とカード
（H48）、基準の評価（`eval/ask.bb` を `qwen3.8-27b-128k` に、GPU）。

**次：** 上のユーザーの判断。未決のまま：ローカルセッション13 の M4 の問い。
T17b2 の出来事の 2 つの宿題（トランスクリプトをプロジェクトの外に書く、拒否された delegate を
フックが review pending のまま残す件）。済み：fpcunit のテストの素の `Assert` は
`.sdlc/ut-coverage.sh` が拒み（ゲートが落ちる）、AGENTS.md でも禁じた。

**T12（`Lora`）完了**（T12a、T12b1〜T12b4、T12c を `tasks/run-task.sh` で。約 4 時間）。
各段階の後に確認：`-Cr` でビルドし直し、`src/Lora.pas`、`PackedLinear.pas`、`QwenBlocks.pas`、
`QwenModel.pas` の実装部は `work/proto/T12/` の試作と一致（空白以外の差なし）。新しい UT 行を
壊した版（Delta や MergedDelta のスケール抜け、A の範囲 2 倍、B を読み込まない、重複検査なし、
`Forward` で LoRA を足さない、`Target('attn_v')` が K を返す、幹の最後のブロックを飛ばす）で実行し、
すべて検出。UT ゲート 611/611、行カバレッジ 100%（2778/2778）。ハーネス所有者が ITa を再実行：
ITa-T12-001 0、002 0、003 4.8e-5、004 0、005 0（上限 0、0、1e-3、1e-4、0）で試作と同じ値。
ITa ゲート 94/94。

途中で起きたこと：
- T12a は範囲内に収まった。T11a を受けて各委譲の goal に入れた「ソースは書かない……止まる」が効いた。
- T12b1 の 1 回目は `aws login` のセッション切れで起動を拒否（exit 4、変更なし）。`aws login` 後に再実行。
- T12b3 は `test-results/ut.md` の説明欄に行と合わない説明を書いた（メインエージェントが報告）。
  テストと判定は正しく、15 行の説明を手でケース表の題名に置き換えた。
- T12c の 1 回目は起動を拒否（exit 3）。T12b4 が自動起動した gateway の `QLORA_MODEL` が空だったため。
  `hermes gateway stop` の後に再実行。`QLORA_MODEL` を使う実行の前には毎回 gateway を止めること。

**T16（`Checkpoint`）を準備**（T17 への道筋で次に当たる。DESIGN 8.14「T16 で書いた形」）。
試作は `samples/qwen-lora/work/proto/T16/`（git 対象外。参照テストは `ref/`、壊した版は `mut2/`）。
途中で決めたこと：モーメントは CPU のストアを通して変数名で保存する（`<変数>.adam_m`、`.adam_v`）。
T14 のモーメントのストアは位置で番号が付いており、ストアごとのファイルを別のデバイス分割で再開すると
別の行列のモーメントを読み込み、形が同じところでは黙って誤るため。`state.json` の文字列は表示可能な
ASCII に限る（fpjson は UTF-8 を二重に符号化して書く）。有限でない検証損失は `null`。測ったこと：
fpjson は Double を正確に往復させる（`0.1` で一致しないように見えたのは Extended の定数のせい）。
コミットしたもの：
- `src/Checkpoint.pas` のスケルトン（インターフェースは確定）。`tests/ut/Checkpoint_test.pas` の
  スケルトンと補助関数（モデルなし、小さなセットとその AdamW）。
- `tasks/T16-facts.md`（UT 32 行：001〜012 が実行状態と `state.json`、101〜120 が `TCheckpoints`。
  どれも試作で実行済み。行カバレッジ 100%。壊した版 7 通りをすべて検出）。
- ITa `tests/ita/T16-run.sh`、ドライバ `tests/ita/T16/ckpt_check.pas`。4 プロセス（`full`、`part1`、
  別のシードで再開する `part2`、`compare`）：001 続けた実行と再開した実行の A・B・モーメントすべて 0、
  002 `state.json` の各欄 0、003 残すもの（直近 3 つと最良）0、004 各更新の損失 0。約 2 分。
  スケルトンではすべて NG、壊した版 3 通りは想定どおりの箇所で NG。
- タスク `T16a`（文書、委譲 2 回。各 goal に「ソースは書かない……止まる」を入れた）、`T16b1`
  （実行状態）、`T16b2`（チェックポイント）、`T16c`。
スケルトンを入れた状態のゲート：既存 611/611 が OK。未通過はスケルトンの行だけ。

**T16 完了**（T16a、T16b1、T16b2、T16c を `tasks/run-task.sh` で。約 3 時間、手戻りなし）。
各段階の後に確認：`-Cr` でビルドし直し、`src/Checkpoint.pas` の実装部は試作と一致。エージェントの
UT を壊した版 6 通りで実行し、試作の参照テストと同じ行ですべて検出。結果表の説明欄もケース表の
題名と一致。UT ゲート 643/643、行カバレッジ 100%（3024/3024）。ハーネス所有者が ITa を再実行：
0 / 0 / 0 / 0 で試作と同じ値（更新 10 回を続けた結果と、5 回 + 保存 + 新しいプロセスでの再開 + 5 回の
結果が 14,745,600 個の値でビット単位で一致。損失は 245.9 から 92.7）。ITa ゲート 98/98。
毎回の実行前に gateway を止めたので、今回は起動の拒否なし。

**T15（`TrainData`）を準備**（T17 が必要とする最後のユニット。DESIGN 8.14「T15 で書いた形」）。
試作は `samples/qwen-lora/work/proto/T15/`（git 対象外。参照テストは `ref/`、壊した版は `mut/`）。
途中で決めたこと・測ったこと：レコードは `id`、`dialect`、`prompt`、`answer`、`class` を持つ JSONL
（T19 は区分を各レコードに書き、生の UTF-8 で書くこと。fpjson は非 ASCII の文字の `\u` エスケープを
`?` に変えるので、`TrainData` はそのエスケープを拒否する）。**トークンのキャッシュは作らない**
（2000 トークンのサンプルの `EncodeTraining` は 4 ms）。シード付きの SplitMix64 の順、長さ順に
並べたプール、予算内に貪欲に詰めるバッチ、バッチを飛ばして再開できる形。コミットしたもの：
- `src/TrainData.pas` のスケルトン（インターフェースは確定）。`tests/ut/TrainData_test.pas` の
  スケルトンと補助関数（T05 の小さな語彙のトークナイザ）。
- `tasks/T15-facts.md`（UT 24 行：001〜014 がサンプルとデータファイル、101〜110 が順・バッチ・
  テンソル。どれも試作で実行済み。行カバレッジ 100%。壊した版 9 通りをすべて検出）。
- ITa `tests/ita/T15-run.sh`、ドライバ `tests/ita/T15/data_check.pas`、入力
  `tests/ita/T15/records.jsonl`（このサンプルのソースを `make-records.bb` で切った 42 レコード。
  コミット済み）：001 ドライバ自身がレンダリングした文とトークン・損失の範囲 0、002 件数 0、
  003 3 エポックで予算内・各サンプル 1 回 0、004 2 プロセスで同じバッチ 0、005 バッチのテンソルの
  マスク下のターゲット 0。22 秒。スケルトンではすべて NG、壊した版 3 通りは想定どおりの箇所で NG。
- タスク `T15a`、`T15b1`（サンプル）、`T15b2`（バッチ）、`T15c`。
スケルトンを入れた状態のゲート：既存 643/643 が OK。

**T17 への未決事項（T15 の準備中に判明）：** `QwenModel`（T11）は 1 本の系列 `[T, H]` しか扱わない。
DESIGN 8.14 は短いサンプルをバッチにして、1 回の順伝播で逆量子化（27B で約 1 秒）の費用を分け合う
つもりだったが、いまのモデルではバッチは B 回の順伝播になる。T17 がバッチのサンプルを 1 件ずつ流す
（簡単。27B では逆量子化がおよそバッチの件数倍かかる。ITa のレコードで 1 バッチ平均 3.4 件）か、
ブロックにバッチ次元を足す（DeltaRule、注意機構、RoPE。T08〜T11 とそのテストの変更）か。
**ユーザーが決定（2026-11-24）：** T17 は 1 件ずつ流す。27B の速度が問題になれば、M4 の前に
バッチ次元を足す。

**T15 完了**（T15a、T15b1、T15b2、T15c を `tasks/run-task.sh` で。約 2.5 時間、手戻りなし）。
各段階の後に確認：`-Cr` でビルドし直し、`src/TrainData.pas` の実装部は試作と一致。エージェントの
UT を壊した版 9 通りで実行し、試作の参照テストと同じ行ですべて検出。テストにタグを文字どおり
書いた箇所なし。結果表の説明欄もケース表の題名と一致。UT ゲート 667/667、行カバレッジ 100%
（3227/3227）。ハーネス所有者が ITa を再実行：0 / 0 / 0 / 0 / 0 で試作と同じ値。ITa ゲート 103/103。

**T17（`qlora_train`）を準備**（DESIGN 8.14「T17 で書いた形」。決定どおり 1 回の順伝播で
1 サンプル）。試作は `samples/qwen-lora/work/proto/T17/`（git 対象外。参照テストは `ref/`、壊した版は
`mut/`）。途中で見つけたこと：最初のループはエポックをバッチのループの内側で進めていたため、
エポックの終わりで位置を誤るとその次のエポックが空になり、実行が終わらなかった。エポックは
バッチのループのあとで進め、保存する状態を次のエポックの始まりにした。測ったこと：CPU で 1 サンプル
約 2 秒 + 1 トークンあたり 6.4 ms（逆量子化を 2 回）。短い 8 サンプルは 8 回の更新で最初の損失の 9% に
下がる。コミットしたもの：
- `src/TrainStep.pas`、`src/TrainCli.pas` のスケルトン（インターフェースは確定）、
  `src/qlora_train.pas`（完成品。`qlora_logprobs` と同じ薄い入口）。`tests/ut/TrainStep_test.pas`、
  `TrainCli_test.pas` のスケルトンと補助関数（小さなモデル）。
- `tasks/T17-facts.md`（UT 29 行：TrainStep 001〜009、TrainCli 101〜108 が補助関数、201〜212 が実行。
  どれも試作で実行済み。行カバレッジ 100%。壊した版 10 通りをすべて検出）。
- ITa `tests/ita/T17-run.sh`、ドライバ `tests/ita/T17/train_check.pas`、`make-data.bb` で作った入力
  `train.jsonl`（8 件）と `valid.jsonl`（4 件）：001 過学習 0.0896（上限 0.1）、002 更新 1 回目と
  グラフ全体 3.2e-9、003 最良の検証損失 / 土台 0.745（上限 0.99）、004 記録された検証損失 4.7e-9、
  005 1 プロセスと「3 回 + エポックの途中で再開 + 残り」0、006 学習率 1e30 で終了コード 3 0。約 6.5 分。
- タスク `T17a`、`T17b1`（TrainStep）、`T17b2`（コマンドライン）、`T17b3`（実行）、`T17c`
  （ターミナルの時間制限 900）。

**次：** `tasks/run-task.sh T17a`、続いて `T17b1`〜`T17b3`（各段階の後に `-Cr` でビルドし直し、
`work/proto/T17/` と照合し、ゲートを実行。毎回の実行前に gateway を止める）、その後
`QLORA_MODEL=<リハーサル用 GGUF> tasks/run-task.sh T17c`。それからハーネス所有者による M2 の終了条件の
実行（固定の 32 サンプルで損失が最初の 10% 未満。CPU で約 30 分）と M2 の残り：T18（`GgufMerge`、
H47）、T19（`qlora_dataset`）、T20（`qlora_eval`）。ほかにローカルセッション13 の M4 の問題。

## ローカルセッション14（2026-11-23）：T11 完了、エージェントのコードで H43 が成り立つ、M1 完了、T12 を準備

**T11 完了**（T11a、T11b1〜T11b3、T11c を `tasks/run-task.sh` で。下の中断を含めて約 4 時間）。
各段階の後に確認：`-Cr` でビルドし直し、`src/QwenModel.pas` と `src/LogprobsCli.pas` の実装部は
`work/proto/T11/` の試作と一致、UT 26 + 17 行が OK、ゲート 559/559、行カバレッジ 100%
（2600/2600）。ハーネス担当者が ITa を再実行：ITa-T11-001 0、002 1.3e-3、003 1.4e-3、004 0（上限
0、0.02、0.02、0）。`T11-run.sh gpu`（ITa-T11-101、`--split 12` で cuda:0 / cuda:1、CPU と比較）
1.1e-4（上限 1e-3）。**エージェントのコードでもリハーサル用モデルで H43 が成り立つ。**

**T11a が範囲を越えた。** 2 回目の委譲（UT ケース表、コードなし）でローカルの Qwen サブエージェントが
両ユニットとテストの実装（T11b1〜T11b3 の作業）まで進め、自分で書いた `LogprobsCli_test` のハングを
`work/` の試験プログラムで約 1 時間追っていた。2.5 時間で停止し、コード・テスト・`test-results/ut.md`
を巻き戻し、資料とケース表は残した（facts と照合済み）。その後 T11b1〜T11b3 を予定どおり実行し、
ハングは再発しなかった（エージェントの LogprobsCli UT は 5 秒）。ほかに 1 回目の委譲で出力契約の
検証による差し戻しが 1 回、停止した実行が残した常駐ゲートウェイを T11c の前に止める必要があった。
今後のタスクファイルへの提案：スキル `sdlc-ut-tdd` でコードを書かせない委譲は、タスクだけでなく委譲文
そのものに「ソースコードは書かない。表を書いたら止める」と書く。

**M2 を開始：T12（`Lora`）を準備**（T08〜T11 と同じ方法。DESIGN 8.13「T12 で書いた形」）。
試作は `samples/qwen-lora/work/proto/T12/`（git 対象外。参照テストは `ref/`、ミュータントは
`mut/`）。コミットしたもの：
- `src/Lora.pas` のスケルトン（インターフェースは確定）。`PackedLinear`（`Lora`、`SetLora`）、
  `QwenBlocks`（`Target`、`LoraTargets`、`Index`）、`QwenModel`（`AttachLora`）にインター
  フェースの追加と「未実装」の本体；
- `tests/ut/Lora_test.pas` のスケルトンと、ほかの 3 つのテストプログラムへの補助関数（T12 の
  テストメソッドはまだない）；
- `tasks/T12-facts.md`（UT 52 行：Lora 001〜016 と 101〜114、PackedLinear 101〜107、
  QwenBlocks 301〜308、QwenModel 201〜207。すべて試作で実行済み。行カバレッジ 100%。
  ミュータント 4 種を検出）；
- ITa `tests/ita/T12-run.sh`、ドライバ `tests/ita/T12/lora_check.pas`（001 ペアとパラメータ数を
  テンソル一覧と比較：ランク 16 でペア 78、パラメータ 4 915 200。002 B = 0 で完全一致。003
  アダプタ付きの順方向を、Double で計算した W + s·B·A を入れた GGUF での素の順方向と比較：
  4.8e-5、上限 1e-3。004 ブロック単位とグラフ全体の勾配：0。005 保存と読み込み：0）。
  スケルトンではすべて NG、試作ではすべて OK、ミュータントを検出。
- タスク `T12a`（資料、委譲 2 回。T11a を受けて、各委譲の goal 自体に「ソースコードは書かない
  ……止める」を入れた）、`T12b1`（ペア）、`T12b2`（集合）、`T12b3`（行列とブロック）、
  `T12b4`（モデル）、`T12c`。
スケルトンを入れた状態のゲート：既存 559/559 が OK。未通過は新しいルーチンと空の `Lora_test`
だけ。

**次：** `tasks/run-task.sh T12a`、続けて `T12b1`〜`T12b4`（各段階の後に確認：`-Cr` で
ビルドし直し、`work/proto/T12/` と比べ、ゲートを実行）、次に `QLORA_MODEL=<リハーサル用
GGUF> tasks/run-task.sh T12c`（常駐ゲートウェイがあれば先に止める）。その後の M2：T15
（`TrainData`）、T19（`qlora_dataset`）、T20（`qlora_eval`）は未完了の依存がない。T16
（`Checkpoint`）と T18（`GgufMerge`、H47）は T12 が要る。T17（`qlora_train`）は最後。
ほかにローカルセッション13の M4 の質問。

## ローカルセッション13（2026-11-23）：T11 を準備、試作で H43 を測定

**H43 を測定**（DESIGN 8.11「H43 の詳細」。`QwenModel` の試作は
`samples/qwen-lora/work/proto/T11/`、git 対象外）。参照：同梱の `llama-server` を CPU で手動起動
（GPU は隠す）、`/completion` に `n_predict` 1、`n_probs` 20、プロンプトはトークン ID で渡し、
プロンプトキャッシュなし。24 プロンプト（Pascal のソース、日本語の文章、特殊トークン入りのチャット
描画を、それぞれ 1、2、5、63、64、65、130、600 トークンで切る）とテキストのプロンプト 3 件。
`work/oracle/T11/make-oracle.bb`。`top_logprobs` はサンプラー前の語彙全体の log-softmax
（`post_sampling_probs` は false）。

| 参照 | 参照の上位 10 での \|Δ logprob\| の最大 | top-1 一致 |
|---|---|---|
| Q4_K_M ファイルそのままの `llama-server` | 最大 **1.8**（全プロンプトで 0.1〜1.8、T = 1 ですでに 0.76） | 22/24（外れはマージン 0.36 と 0.16） |
| その全 F32 コピー、KV キャッシュ fp16（既定） | 2.4e-2 | 24/24 |
| F32 コピー、`-ctk f32 -ctv f32 -fa off` | **1.3e-3**（テキストのプロンプトは 1.4e-3） | **24/24** |

Pascal の forward はどの行でも Q4_K_M ファイルを読む（逆量子化は厳密、T03）ので、1 行目の差は
`llama-server` 側のもの：CPU では K 量子化の積のたびに活性化を Q8_K に量子化し、KV キャッシュを
fp16 で持つ。F32 コピーは `work/proto/T11/tof32.pas` で作る（テンソルごとに T02 の
`DequantizeBytes`、T04 の書き出し。`build/models/Qwen3.5-0.8B-F32.gguf`、3.0 GB）。GGUF の正規化
の重みはすでに `+1` 済み（平均 0.95〜4.3）なので `(1 + w)` の問題はない。**H43 はリハーサル用
モデルで成り立つ**（F32 参照に対し、DESIGN のしきい値 0.02・top-1 一致）。エージェントのコードでは
`T11c` で確かめる。ほかに測ったこと：幹を `Recompute` のステージとして流すと `Trunk` とビット単位で
同じ。`--split 12`（cuda:0 / cuda:1）は CPU との差 1.1e-4。CPU で 1 プロンプト約 2 秒、大半はヘッド
（248 320 × 1024、Q6_K）の逆量子化。

**ユーザーまたは設計セッションへの質問（M4。T11 は止めない）：** 8.11 の 27B の基準（bf16 で
0.15）は動いているモデルに対するものだが、量子化ファイルの `llama-server` 自体が 0.8B で最大 1.8
ずれる。27B の F32（約 108 GB）や F16（約 54 GB）のコピーは RAM 30 GB に載らない。案：27B を GPU の
bf16 で動かし、CPU の fp32 の Pascal forward と比べる（ホストメモリ 30 GB：ブロックを 1 つずつ）、
Q4_K_M の `llama-server` は粗い確認（マージンの大きい所の top-1）だけにする。または Q8_0 コピー
（約 29 GB、活性化はやはり量子化される）を参照にする。ここでは決めていない。

**T11 を準備**（T08〜T10 と同じ方法）：
- ユニット `QwenModel`（`TQwenModel.Load(G, Device0, Device1, Split)`：Split 未満のブロックは
  Device0、残りとヘッドは Device1。`Embed` は ID の行だけ逆量子化。`Recompute` 用の `Stages`。
  `Trunk`。`Logits` はヘッドを `HeadChunk` 行（8192）ずつ逆量子化。`LastLogProbs`。
  `TrunkBlockCount` は `qwen35.nextn_predict_layers` で MTP ブロックを除く。ヘッドは
  `output.weight`、なければ `token_embd`（リハーサル用モデルと同じく共有））；
- ユニット `LogprobsCli` と完成済みのプログラム `src/qlora_logprobs.pas`
  （`[--top N] [--split S] MODEL FILE`。JSONL の `{"id", "tokens"}` か `{"id", "text"}` を
  読み、上位 N を JSON で 1 行ずつ出す）；
- `tasks/T11-facts.md`（両ユニットのコードは試作から。UT 43 行はすべて試作で実行済み、行
  カバレッジ 100 %）、スケルトン `src/QwenModel.pas`・`src/LogprobsCli.pas`、ヘルパー入りの
  テストスケルトン；
- fixture：`tests/ut/QwenBlocksFixture.pas` に `WriteTinyQwenModel` を追加（T10 の tiny モデル
  に `token_embd`（274 × 64、Q8_0）、`output_norm`、必要に応じて `output.weight`、不正な埋め込み
  やヘッド、MTP のキー、T05 の UT 用トークナイザ）。`WriteTinyQwen` の出力は以前と同じバイト列
  （sha256 で確認）。`tests/ut/QwenRefScalar.pas` に `RefLogits` を追加；
- ITa `tests/ita/T11-run.sh`（ドライバ `tests/ita/T11/logprobs_check.pas`、4 ケース：top-1、
  上位 10 の差、テキストのプロンプト、`Recompute`。試作で 4/4、スケルトンではすべて NG。
  `output_norm` なし、埋め込みを √Hidden 倍、最後のブロックを飛ばす、の変異は検出される。
  GPU のケース 101 はハーネス担当のみ）；
- タスク `T11a`（文書、委任 2 回）、`T11b1`（`QwenModel` の段階 1：読み込み・埋め込み・ステージ、
  16 行）、`T11b2`（幹・ロジット、10 行）、`T11b3`（`LogprobsCli`、17 行）、`T11c`（ITa）。
スケルトンを置いた状態のゲート：既存 516/516 ケースは OK。未了は新しい 2 ユニットと空のテスト
クラスだけで、T10b1 前の T10 と同じ状態。

**次（完了、上のローカルセッション14）：** `tasks/run-task.sh T11a`、続けて `T11b1`、`T11b2`、`T11b3`（各段階の後に確認：`-Cr` で
ビルドし直し、コードを `work/proto/T11/` と比べ、ゲートを実行）、次に `QLORA_MODEL=<リハーサル用
GGUF> tasks/run-task.sh T11c`（`QLORA_MODEL` なしで起動した常駐の Hermes ゲートウェイがあれば先に
止める）と `tests/ita/T11-run.sh gpu`。これで M1 が終わる。その後は M2（T12、T15〜T20）と上の M4 の
質問。

## ローカルセッション12（2026-11-22）：ローカルモデルの比較、Oxygene コンパイラでの検証、T07〜T10・T13・T14 完了

**H39 の課題でのローカルモデル**（`tests/skill/tasks/` の検査付き 10 課題。課題とモードごとに1回、
GPU のログを取りながら）。

Hermes 経由（`tests/skill/run-h39.sh`、40 ターン、`build/h39/run2-20261122-0553/`）：

| モデル | スキルあり | スキルなし |
|---|---|---|
| magistral small 24B（64k） | 0/10 | 0/10 |
| devstral-small-2 24B（64k） | 2/10（04、06） | 0/10 |

どちらも主に Pascal ではなくツール呼び出しで失敗した。magistral は Ollama が解釈しない形でツール
呼び出しを返し（ツール1つの試験で `tool_calls` ではなく本文になった）、文脈は 40 000 トークンが
上限。devstral はツールを呼ばずにターンを終えることが多い。Hermes ではエージェントの動きを
測ってしまうので、エージェントを使わない2つ目のハーネスを書いた。

**直接ハーネス** `tests/skill/run-direct.bb`（Babashka。使い方は先頭のコメント）：モデルに
プログラム全体を求め、課題の検査スクリプトでビルドと実行をし、コンパイラのメッセージか出力の
違いを返す。答えは課題ごとに最大6回。「あり」は tch-fpc スキルの SKILL.md と reference の
ファイルをシステムプロンプトに入れる。「なし」は課題だけを渡す（Hermes と違いソースも読めない）。
`build/h39/direct-20261122-0640/summary.tsv`：

| モデル | スキルあり | スキルなし |
|---|---|---|
| magistral small 24B | 0/10（1,036 秒） | 2/10：04、05（855 秒） |
| devstral-small-2 24B | 2/10：07、09（725 秒） | 1/10：05（692 秒） |
| Qwen3.8 27B（128k） | **9/10**（2,858 秒。9 のうち 6 が2回目、2 が1回目の答えで合格。05 は `TTensor` に `Single` を渡して失敗） | 1/10：05（7,017 秒） |

読み方：スキルもソースもないと、どのモデルも API をでっち上げる（`tch_tensor_zeros_2d`、
`JitLoad`、`T_ReLu`）。スキルがあってそれを動くプログラムにできるのは Qwen だけ。24B の2モデルは
スキルがあっても6回の答えで正しくコンパイルできるプログラムにたどり着かない。**結論：どちらの
24B モデルも tch-fpc のコーダーやサブエージェントとして Qwen の代わりにならない。R4 のローカルの
代替（devstral）は弱い。** LoRA の土台にどれを選ぶか（magistral は素の `llama` の
トランスフォーマーで、このサンプルの forward は `qwen35` 向け）はユーザーが決めることで、この
数値では決まらない。

**GPU の温度**（`samples/qwen-lora/work/gpulog.tsv`、03:16〜10:20、ロガーは停止済み）：card0
（RX 9070）のジャンクションが**最高 107 °C**（06:11。06:07〜10:17 に 100 °C 以上が 30 サンプル）。
以前の最高は 97 °C。card1（RX 9070 XT）は最高 91 °C。今回はリセットなし。電力上限やファンの
変更はユーザーが行う。

**Oxygene コンパイラ（セッション11 の次の作業 2、完了）。** RemObjects Elements 14.0.0.3157 は
Earth の flatpak の中の EBuild でコマンドラインからビルドできる（`flatpak run
--command=/app/dotnet/dotnet com.remobjects.earth /app/earth/EBuild.dll X.elements`、実行も同じ
`dotnet Bin/X.dll`。.NET Core（Echoes）の `.elements` プロジェクトで、`Echoes` への参照は
付けない）。`pascal-oxygene` スキルの例 6 個はビルドでき、`*.expected` のとおりに出力する
（6/6）。`tests/check-examples.sh` がそれらをビルドして実行するようになった（`flatpak info
com.remobjects.earth` が失敗すれば SKIP、作業ファイルは `${XDG_CACHE_HOME:-~/.cache}` の下）。
コンパイラで見つかった罠3つを SKILL.md（版 1.1.0）に書いた：ジェネリックの `T` に `=` は使えない
（`Equals` / `EqualityComparer` を使う）、`{ }` のコメントは最初の `}` で終わる（波かっこを含む
コードは `(* *)` で囲む）、`loop` は予約語（名前を変えるか `&Loop`）。例 02、04、06 を直した。
変更は `~/.claude/skills/polyglot-scripting`（リポジトリ tankoha/polyglot-scripting）にあり、コミット c45962e。
**DESIGN 8.16 / M6、質問 2：** データセットを凍結する前（M3 は未着手）にコンパイラが来たので、
8.16 の決定により Oxygene もほかの方言と同じくコンパイルして実行し、1回目の学習に入れる。
Oxygene のフィルタの行（EBuild でビルドして実行）は M3 で加える。ユーザーが別の考えでなければ
質問 2 は閉じる。

**モデル名の記述を修正（セッション11 の次の作業 4、完了。hermes-agent-setup 4cd71d0）：** hermes-agent-setup の
`sdlc/README.md` と `sdlc/project-template/AGENTS.md` はサブエージェントを GLM 5 とした。
`samples/qwen-lora/AGENTS.md`（と `_jp`）はタスクの範囲ごとのモデルを書く（メイン：T02 まで
Mistral Large 3、T03 から GLM 5。サブ：T02 までローカルの Qwen3.8、その間はほかのモデル、
T05b3 から GLM 5）。

**ハーネス担当が T08 を準備**（セッション11 のやり方）：
- gated delta rule の試作（ヘッドごとに `M := exp(g)·M`、`d := β(v − M k)`、`M := M + d kᵀ`、
  `o := M q`）。手計算の例と一致し、27B の大きさ（H = 48、128 × 128、T = 200、約 50 ms）で
  Double のスカラー参照と 4.8e-7 以内で一致；
- `tasks/T08-facts.md`（インタフェース、実装の5行、検査とメッセージの順序、UT の 33 行。
  すべて試作で実行済み）、スケルトン `src/DeltaRule.pas`、`tests/ut/DeltaRule_test.pas`、
  フィクスチャ `tests/ut/DeltaRuleFixture.pas`（乱数の入力、スカラー参照）；
- ITa `tests/ita/T08-run.sh` とドライバ `tests/ita/T08/deltarule_check.pas`、7 ケース：試作で
  7/7 OK、スケルトンではすべて NG、減衰を抜いた変異体で 5 つ NG；
- タスク `T08a`（文書）、`T08b1`（`DeltaStep`）、`T08b2`（`DeltaRuleTokens`）、`T08c`（ITa）。

**次の作業：**
1. ~~`tasks/run-task.sh`（メイン・サブとも GLM 5）で T08a → T08b1 → T08b2 → T08c~~ **完了、下記**。各段階の後に
   ハーネス担当が確認する（終わったらこの一覧の下に経過を書く）。
2. M1 の残り：~~T13、T14、T07、T09~~（完了、下記）、次に T10、T11（H43）。
3. ~~コミット~~ **2026-11-22 にコミット済み**（tch-fpc、hermes-agent-setup 4cd71d0、
   polyglot-scripting c45962e）。

**T08 完了（2026-11-22 10:22〜10:50、`run-task.sh` を4回、メイン・サブとも GLM 5）。**
各段階の後のハーネス担当の確認：
- T08a（委任2回）：ケース表は facts の 33 行で、入力も期待値も同じ。詳細設計は実装の5行と
  メッセージを順序どおりに書く。ITa のケースファイルも指定どおり。
- T08b1：ビルドし直して実行し 16/16。`DeltaStep` は facts のコードそのもの。
- T08b2：テスト 40、UT ゲート 377/377、行カバレッジ 100 %。サブエージェントが facts に
  抜けていてカバレッジに要る7行（017〜020、118〜120：Q、K、V、Beta の型のエラー）を足した。
  正しく、ケース表にも記録されている。**ハーネス担当の修正：** `DeltaRuleTokens` が V の次元を
  確かめる前に `V.Shape[2]` を読んでいた（2次元の V では範囲外、どの行も通らない）。その行を
  V の検査の後ろへ移し、`-Cr` で再実行：40/40、ゲート OK。
- T08c：ITa 7/7 OK、値は試作と同じ（0、0、0、4.77e-7、2.38e-7、4.17e-7、2.38e-7）。
  ハーネス担当の再実行でも同じ。`ita.md` の行は `summary.tsv` と一致。不具合なし。
- facts への教訓：raise ごとにエラーの行を1つ置く（型の検査それぞれ）。UT のビルドコマンドには
  `-Fu../../src -Fl<libtch> -k-rpath=<libtch>` を書く（Hermes のシェルにはライブラリの場所が
  あったが、素のシェルにはない）。

**T13 完了（2026-11-22 12:18〜12:41、`run-task.sh` を4回、メイン・サブとも GLM 5）。** ユニット
`Recompute`（DESIGN 8.14）：`TStage`、`TSavedInputs`、`RecomputeForward`、`RecomputeBackward`。
設計からの変更は1点：`RecomputeBackward` は dL/dX0 を返す関数にした（入力の勾配も確かめるため）。
ハーネス担当が T08 と同じく準備した（試作、21 行の UT をすべて試作で実行した
`tasks/T13-facts.md`、スケルトン、手計算できるスケールのステージ・アフィンのステージ・オラクル
`WholeGraphBackward` を持つフィクスチャ `tests/ut/RecomputeFixture.pas`、ITa
`tests/ita/T13-run.sh`）。各段階の後の確認：
- T13a：ケース表は facts の 21 行と同じ。文書は指定どおり。
- T13b1：`-Cr` でビルドし直して 13/13。コードは facts どおり。
- T13b2：21/21、UT ゲート 398/398、行カバレッジ 100 %。コードは facts どおり。今回はハーネス
  担当の修正は不要。
- T13c：ITa 5/5 OK、値はすべて 0（fp64 の 8 段と 64 段で、グラフ全体の逆伝播とビット単位で
  一致）。ハーネス担当の再実行でも同じ。`ita.md` は `summary.tsv` と一致。変異体（勾配を
  つながない、`NoGradGuard` なしの順伝播、ステージの順序の誤り）は検出される。
- GPU 2枚（`tests/ita/T13-run.sh gpu`、ハーネス担当のみ。エージェントは GPU を隠して動く）：
  ステージを cuda:0 と cuda:1 に分け fp32 で、CPU の fp64 と比べて 2.8e-6（8 段、入力は
  ホスト）と 3.8e-5（64 段、幅 512）。保存した入力は正しいデバイスにある。3/3 OK。

**T14 完了（2026-11-22 13:00〜14:30、`run-task.sh` を5回。メインは GLM 5、サブはユーザーの判断で
再びローカルの `qwen3.8-27b-128k:latest`）。** ユニット `LoraOptim`（DESIGN 8.14）：`TLoraAdamW`
（パラメータのストアごとに1つの `TVarStore` に置くモーメント `m.<j>`、`v.<j>`、`Step(LR)`、
`ClipGlobalNorm`、`ZeroGrad`、`Moments(I)`、`StepCount`）、`DefaultAdamWConfig`、`ScheduleLR`。
T08/T13 と同じく準備した（試作、28 行の UT をすべて試作で実行した `tasks/T14-facts.md`、
スケルトン、トイ問題とオラクル `ReferenceRun` = `TOptimizer.AdamW` を持つフィクスチャ
`tests/ut/LoraOptimFixture.pas`、ITa `tests/ita/T14-run.sh`）。ローカルのサブ向けにコードは3段階
（b1 設定とスケジュール、b2 生成とモーメントのストア、b3 クリッピングと更新）。各段階の後の確認：
- T14a：ケース表は facts の 28 行と同じ。
- T14b1（17 分）、T14b2（30 分）、T14b3（23 分）：`-Cr` でビルドし直して 10、16、28 のテストが
  通る。コードは試作と同じ。UT ゲート 426/426、行カバレッジ 100 %。**Qwen にハーネス担当の
  修正は不要だった。**
- T14c：ITa 7/7 OK、値は試作と同じ（1.2e-7、1.1e-16、2.4e-7、0、6.0e-8、0、0）。ハーネス担当の
  再実行でも同じ。`ita.md` は `summary.tsv` と一致。変異体（バイアス補正なし、重み減衰を勾配に
  足す、クリッピングのノルムの誤り）は検出される。最後のものは、切り詰めた勾配を直接比べる
  ITa-T14-007 だけが検出する（Adam は勾配の大きさにほぼ依らないので、誤ったクリッピングでも
  パラメータはほとんど動かない）。
- GPU（`tests/ita/T14-run.sh gpu`、ハーネス担当のみ）：cuda:0 の fp32 と CPU の参照の差 1.5e-7。
  w を cuda:0、b を cuda:1 に置き両方まとめてクリッピングしたものと CPU の1ストアの差 6.6e-7。
  2/2 OK。
- Qwen が動いている間の温度（13:30〜14:26。`gpulog.sh` は CPU の Tctl も列 `cpuC` に記録する
  ようになった）：card0 のジャンクションは約 100 W しか使っていなくても最高 106 °C（1622
  サンプル中 84 が 95 °C 以上）、card1 は最高 91 °C、CPU の Tctl は最高 91 °C（平均 79 °C。
  Ollama は 128k のモデルを 5 % CPU で動かす）。ユーザーが PC のまわりの環境を変えたが、まだ
  はっきりした低下はない。

**T07 完了（2026-11-22 14:45〜16:41、メイン GLM 5、サブはローカルの Qwen）。** ユニット
`QwenChat`：`RenderChat`（system・user・assistant のテキストのターン、思考のオン・オフ、
推論の度合い xhigh/medium/low、`reasoning_content`、`PreserveThinking`、生成プロンプト）、
`RenderTraining`（回答のバイト範囲）、`EncodeTraining`（トークンの範囲 `[LossFrom, LossTo)` =
最後の回答とその終端トークン）、`TrimChat`、`ReasoningInstruction`。準備で実測したこと：
- **リハーサル用 0.8B の GGUF のチャットテンプレートは 27B のものと違う**（7,816 バイトと
  8,952 バイト。推論の度合いの一文は 27B にしかない）。そこでオラクルは、同梱の `llama-server`
  を 0.8B で起動し、`qwen3.8:27b` の blob から取り出したテンプレートを `--chat-template-file`
  で与えたもの（`work/oracle/T07/tpl27.jinja`、`make-oracle.bb`）：14 会話、`/tokenize` の ID
  付きの学習サンプル 5 件、拒否される会話 4 件。
- `llama-server` は最後が assistant の会話を続きの生成（prefill）とみなし、その `<|im_end|>\n`
  を落とす。学習サンプルはユーザーのターンを1つ足して描画し、切り取った。
- 前後の空白の除去は ASCII の空白だけ（空白、\t、\n、\v、\f、\r）。U+3000 と U+00A0 は残る
  （Ollama 自身のレンダラーは違うかもしれない。M3 で取得するプロンプトで決着する）。
- FPC 3.2.2 の fpjson の `GetJSON(..., UseUTF8 = True)` は非 ASCII を壊す（T05 でも既出）。
  ITa のドライバは `False` で読む。
- **タグは facts・タスク・スケルトン・テストのどこにもそのまま書かない**（GLM 5 と Qwen は
  自分の特殊トークンとして読む）。facts は置き換え記号（`<s>`、`<e>`、`{think}` など）、
  Pascal は文字列を分けて組み立てた定数を使う。ローカルの Qwen はケース表で置き換え記号を
  自分で定数の式に直した。タグのせいで止まった実行はない。
- 試作の `EncodeTraining` にあった2つの検査（トークン境界）は決して発動しないので、
  カバレッジ 100 % のために外した。範囲は ITa-T07-003 が確かめる。
各段階の後の確認：T07a のケース表は facts の 34 行と同じ。T07b1 10、T07b2 27、T07b3 34 の
テストが `-Cr` で通る。コードは試作と同じ（b1 と `IsToolResponse` は書き方が少し違うが同等）。
UT ゲート 460/460、カバレッジ 100 %（ハーネス担当が実行）。T07c の ITa 4/4（値はすべて 0）、
ハーネス担当の再実行でも同じ。変異体（狭い空白除去、PreserveThinking のときだけの think
ブロック、範囲の終わりの誤り）は検出される。中断：T07b3 の最初の実行は `aws login` の
セッション切れ（ユーザーが再ログイン）、T07c の最初の実行は `run-task.sh` のゲートウェイの
検査で止まった（終了コード 3：常駐ゲートウェイに `QLORA_MODEL` がなかった。`hermes gateway
stop` してやり直し）。

**T09 完了（2026-11-22 17:11〜18:12、`run-task.sh` を4回、メイン GLM 5、サブはローカルの
Qwen）。** `DeltaRule` に `DeltaRuleChunked` を追加（既定のチャンクは 64、系列を 0 のトークンで
埋め、チャンクごとに `linalg_solve_triangular` を1回。T08 の約束に合わせた：状態 [H, Dv, Dk]、
q はそのまま、最後の状態を返す）。ゲート測定の `ChunkGDR`（`build/gate-2026-11-16/h42.pas`）
から準備した。27B の大きさで `DeltaRuleTokens` と比べて：T = 1、63、64、65、200、2048 で最大
7.2e-7、1 トークンあたり g が −5 までの強い減衰で 4.4e-6、5 つの入力すべての勾配で 2.1e-6、
T08 の手計算は完全一致。T = 2048 で CPU 100〜116 ms（トークン単位は 379 ms）、RX 9070 で
13〜17 ms。**G は有限でなければならない**（トークン単位では許される g = −inf は、チャンク形式
では NaN になる。実際のゲートは有限）。各段階の後の確認：T09a は facts どおりに行 201〜224 を
`DeltaRule.cases.md` に追加。T09b1 52、T09b2 64 のテストが `-Cr` で通る。関数は試作と同じ
（K の検査は T08 と同じ書き方）。UT ゲート 484/484、カバレッジ 100 %（ハーネス担当が実行）。
T09c の ITa 6/6 は試作の値と同じで、再実行でも同じ。GPU のケース 101 は 8.3e-7。変異体（State
を転置しない、出力から減衰の係数を落とす、L に対角を残す、埋めた g が 0 でない）は検出される。
埋めた β を 1 にするのは同等な変異（そこでは k と v が 0）。ハーネス担当の修正はなし。
14:45〜18:13 の温度：card0 のジャンクション最高 106 °C、card1 93 °C、CPU の Tctl 最高 93 °C
（平均 73 °C）。

**T10 の準備と T10a が完了（2026-11-22 夜。新しいセッションで T10b1 から再開）。** ハーネス担当の試作は
`samples/qwen-lora/work/proto/T10/`（git の対象外）：`PackedLinear.pas`（GGUF のバイトのまま
デバイスに置き、呼び出しごとに T03 の `DequantizeT` で逆量子化。`LoadPacked`、`LoadDense`）と
`QwenBlocks.pas`（メタデータからの `ReadQwenDims`、`RmsNorm`、`RopeText`、FFN を持つ `TStage`
としての `TQwenBlock`、`TLinearBlock`、`TFullBlock`、`LoadBlock`。fp32。LoRA は T12）。オラクル
（次のコミットに含める）：`tests/ut/QwenRefScalar.pas`（DESIGN 8.10 から書いた、両ブロックの
遅いスカラー版。Double、T02 のスカラー逆量子化と素朴なループ）と `tests/ut/QwenBlocksFixture.pas`
（小さな `qwen35` の GGUF を書く。blk.0 linear、blk.1 full。SSM のキー 2・値 4 ヘッド、クエリ 4・
KV 2 ヘッド。Q8_0、F16、F32）。実測：リハーサル用モデルのブロック 0（linear）と 3（full）は
T 8 と 70 でスカラー版と 4.0e-7 / 5.6e-7（出力は約 4）、小さなモデルで 3.4e-6。変異体（キーの
タイルを繰り返しでなくインターリーブ、畳み込みのタップの逆順、隣り合う組の RoPE）は検出される。
リハーサル用モデルはキーと値のヘッド数が同じなので、タイルを試せるのは小さなモデルだけ。次：
UT の行を含む facts（PackedLinear、補助関数、ブロック）、スケルトン、ITa（リハーサル用モデルの
24 ブロックすべてをスカラー版と比較）、タスク T10a、b1〜b4、c。**その後に完了：**
`tasks/T10-facts.md`（両ユニットのコードを試作から。UT 31 行はすべて試作で実行済み）、スケルトン
`src/PackedLinear.pas`、`src/QwenBlocks.pas`、テストのスケルトン、ITa `tests/ita/T10-run.sh`
（`QLORA_MODEL` が要る。ドライバ `tests/ita/T10/blocks_check.pas`：リハーサル用モデルの全ブロックを
スカラー版と比較、小さなモデル、4 ブロックの連結、`Recompute` の段としてのブロック。試作で 5/5、
スケルトンではすべて NG。GPU のケース 101 は 4.0e-6）。T10a は 18:27〜18:58（サブはローカルの Qwen）：
文書とケース表 `PackedLinear.cases.md`（15 行）・`QwenBlocks.cases.md`（16 行）は facts と同じ。
**次：`tasks/run-task.sh T10b1`、続けて b2、b3、b4（これまでどおり各段階の後に確認：`-Cr` で
ビルドし直し、コードを `work/proto/T10/` と比べ、ゲートを実行）、次に `QLORA_MODEL=<リハーサル用
GGUF> tasks/run-task.sh T10c`（`QLORA_MODEL` なしで起動した常駐の Hermes ゲートウェイがあれば先に
止める）、そして T11（H43）。**

**T10 完了（2026-11-22 20:48〜23:04、`run-task.sh` を 5 回。主担当 GLM 5、サブはローカルの
Qwen）。** ユニット `PackedLinear` と `QwenBlocks`。各段階の後の確認（`-Cr` でビルドし直し、
実装を `work/proto/T10/` と比較）：
- T10b1（28 分）：15/15。`PackedLinear` は試作と同じ。
- T10b2（34 分）：7/7。ヘルパーは試作と同じ。
- T10b3（22 分）：11/11。`TQwenBlock` と `TFullBlock` は同じ。
- T10b4（40 分）：QwenBlocks 17、PackedLinear 15 テスト。両ユニットとも試作と同じ（違いは
  区切りコメントだけ）。ゲート UT 516/516、行カバレッジ 100 %（2412/2412、ハーネス担当が実行）。
  サブが行 UT-QwenBlocks-216（`KeyFloat` のキー欠落時の例外。102 の浮動小数版で、T08 と同じく
  facts の漏れ）を、専用の fixture `tests/ut/QwenBlocksMetaFixture.pas`（tiny モデルの
  メタデータから `qwen35.rope.freq_base` を除いたもの）とともに追加。正しく、ケース表に記録済み。
- T10c（6 分。先に常駐ゲートウェイを停止、`QLORA_MODEL` はリハーサル用 GGUF）：ITa 5/5 OK、
  値は試作と同じ（8.1e-7、5.4e-7、2.4e-6、8.9e-7、0）。ハーネス担当の再実行でも同じ
  `summary.tsv`、`ita.md` も一致。GPU のケース 101（全ブロックを cuda:0 で CPU と比較、T 256）：
  4.0e-6、OK。
ハーネス担当の修正なし。

**次（済み、上のローカルセッション13）：** T10 をコミット。続いて T11（H43：Pascal の forward を、動いているリハーサル用モデルの
対数確率と比較）を、これまでどおり準備（facts、試作、スケルトン、ITa）してから。

## ローカルセッション11（2026-11-19〜22）：M1 の T01〜T05 が完了、H46 が成り立つ

**完了**（Hermes SDLC。どれもハーネス担当がオラクルと照合した）：

| タスク | ユニット / プログラム | オラクルとの照合 | コミット |
|---|---|---|---|
| T01 | `GgufFile` の読み込み、`qlora_inspect` | UT 166/166、ITa 12/12 | 0d12114 |
| T02 | `GgufQuant`（スカラーの逆量子化、Q8_0 への量子化） | 320 テンソルすべてで上流の C とビット単位で一致 | 38d9f3b |
| T03 | `GgufQuantT`（同じ処理を libtorch の演算で） | 全テンソルでビット単位で一致、ITa 7/7 | 13fd344 |
| T04 | `GgufWriter` | そのまま写したファイルの sha256 が一致。78 テンソルを Q8_0 にしたファイルが、上流 ggml 自身の書き出しとバイト単位で一致 | d40d23b |
| T05 | `QwenTokenizer`、`TokenizeCli`、`qlora_tokenize` | **H46 が成り立つ**：2978/2978 レコード（5 方言の Pascal、英語と日本語の段落、特殊トークン、境界の行、乱数の文字列 2000、計 260,253 トークン）が `llama-server /tokenize` と一致。デコードで全テキストが元に戻る。ITa 8/8 | このセッション |

**うまくいく進め方**（T08 以降も続ける）：
- ハーネス担当が先に測り、オラクルと一致する試作から `tasks/Txx-facts.md` を書く。事実ファイルには、UT の全行を期待値付きで並べる。
- オラクルは、試験対象のコードの外から持ってくる（上流の C、Ollama の `libggml-base.so` 経由の上流 ggml の `gguf_*`、CPU で動かす `llama-server`）。置き場所は `work/oracle/Txx`（git の対象外）。ITa のスクリプトとドライバはハーネス担当が書き、エージェントはそれを実行して `summary.tsv` を写す。
- 骨組み（インターフェース、仮の本体、テストプログラム、フィクスチャ）はハーネス担当が置く。タスクは小さくする：段階ごとに委任 1 回、1 回の実行で最大 4 回。タスクのたびにハーネス担当がビルドとテストをやり直し、試作かオラクルと比べる。報告は事実として扱わない。

**モデル**（`run-task.sh` は主担当の既定を `zai.glm-5` にした。サブは `~/.hermes/config.yaml` の `delegation.model` で、今は Bedrock の `zai.glm-5`）：

| モデル | 役割 | 観察 |
|---|---|---|
| Mistral Large 3（Bedrock） | 主担当 | T01/T02 で結果を作り話した |
| GPT-OSS-120B（Bedrock） | 主担当 | ツール呼び出しを本文に書いた（run-task.sh が exit 5 で止める） |
| GLM 5（Bedrock） | 主担当 | T03 から報告が正確。一度だけ、ハーネス担当の骨組みをサブの作と取り違えた |
| Qwen3 Coder 480B（Bedrock） | サブ | 速いが、仮の本体を残して「完了」と言った |
| GPT-OSS-120B（Bedrock） | サブ | コードはおおむね正しい。fpcunit の形を 2 回崩した。**存在しないテスト 19 件分の OK を記録した**（T05b2） |
| devstral-small-2 24B（ローカル） | サブ | どの委任もツールを呼ばずに終えた |
| GPT-OSS 20B（ローカル、128k） | サブ | 文書とケース表は書けた。コードは書けなかった |
| magistral small 24B（ローカル） | サブ | `patch` を一度も呼ばず、していない編集を報告したことがある |
| GLM 5（Bedrock） | サブ | コードもテストも正しかった（T05b3b、T05b3c） |

**GLM 5 と Qwen の特殊トークン。** GLM 5 自身も `<think>` と `<tool_call>` を使う。GLM 5 が自分の出力にこれらの文字列を書くと、Bedrock がそれをツール呼び出しとして解析し、リクエストを拒否する（`ValidationException ... toolUse.name`）。テストに `<think>` を書くこともできなかった。そこで、タスクにはタグを文字どおりに書かず、テストでは部品から組み立てる（`'<' + 'think>x'`）。T07（チャットテンプレート）と T15 でもこの規則を守る。

**ハーネスの変更**（hermes-agent-setup 4881659 と、このセッションの未コミットの変更。プロジェクトの `.sdlc/`）：
- guard：作業ツリー・インデックス・履歴を変える git のサブコマンドを、すべてのエージェントに禁止した。`git -C dir ...` の形でも止まる（主担当が `git -C <proj> checkout HEAD -- src/...` でコミット済みの答えを戻したため）。テストは `sdlc/tests/guard-git.sh`。
- delegate フック：goal にフックの文が全部含まれているとき以外は、文全体を足す（主担当が自分で書いた「First read <task>」のせいで、スキルと「この段階だけ」の文が抜けていた）。テストは `sdlc/tests/delegate-sentence.sh`。
- gate ut：OK と記録されたケースは、**直近の実行で** `Test{id_}` の名前で通過していなければならない（`.sdlc/config.edn` の `:run-logs`、`:passed-re`、`:test-name`）。カバレッジの計測は、ログを読む前に行う。
- `.sdlc/ut-coverage.sh`：`kcov --skip-solibs`（kcov のライブラリ差し込みのせいで libtorch を使うテストがすべて exit 1 になり、`GgufQuantT` が測れていなかった）と `fpc -B`（`src/` に残った行情報なしの `GgufFile.ppu` のせいで、`GgufFile` がカバレッジから外れていた）。
- `.sdlc/cobertura2lcov.bb`：コメントだけの行を除く（FPC は `specialize TDictionary<...>` のコードを 1 行目に結び付ける）。

**出来事。** 2026-11-22 02:33、ローカルの devstral が GPU 2 枚で動いている最中に、PC がシャットダウンの記録なしにリセットした（電力は上限の 175 W と 215 W）。再現はしていない。card0 は RX 9070（rev c3、負荷時の junction は最大 97 °C）、card1 は RX 9070 XT（rev c0）。`samples/qwen-lora/work/gpulog.sh` が、電力と温度を 2 秒おきにディスクへ記録する。

**次に行うこと：**
1. magistral small 24B と devstral-small-2 24B を、`tests/skill/tasks/` の検査付き課題 10 個（H39 の仕組み）で、**単独で**（Hermes なしで）比べる。GPU の記録も取る。ユーザーは、LoRA/QLoRA の土台に devstral ではなく magistral を考えている。このサンプルの順伝播は `qwen35` 用に書いてあり、magistral は普通の `llama` 構造であることに注意。
2. RemObjects Elements 14.0.0.3157 のライセンスを取得した。Earth IDE の flatpak を入れた（`flatpak install --user`。`flatpak run com.remobjects.earth` で動く）。コマンドラインのコンパイラ（EBuild。スクリプトからなら「Mac & Linux Zip Distro」のほうが向くかもしれない）を見つけ、`pascal-oxygene` スキルの例を検証し、DESIGN の M6 と Oxygene の質問 2 を決める。
3. M1 の残り：T08、T13、T14、続いて T07、T09、T10、T11（H43）。進め方は同じ。サブは GLM 5。
4. hermes-agent-setup：README と `config.yaml` の雛形が、まだサブをローカルの GPT-OSS 20B としている。GLM 5 に直す。

## ローカルセッション10 の続き（2026-11-18）：M1 の T06 が完了、教訓

**T06 が完了**（`qlora_verify`。M3 が最初に必要とする方言の検証器）：ユニット `DialectVerify` と
プログラム `src/qlora_verify.pas` を、ローカルの Qwen が Hermes SDLC で書いた（メインエージェントは
Mistral Large 3）。gate ut は OK 104/104、行カバレッジ 100%（516/516）。gate ita は OK 11/11 で NG なし。
エージェントとは別に Claude が確かめた：`QLORA_FPC*` を設定せずに、`pascal-dialects` の各スキルの
ディレクトリへ `qlora_verify --dialect D` を実行すると、プラグインのオラクル（`tests/check-examples.sh`）が
OK とするファイル（44。Oxygene は静的検査のみ）をすべて受け入れる。行カバレッジ 100% では見えなかった
不具合 3 件が ITa で見つかった（BUG-001 expect-error の文言を小文字にしてから比べていた。BUG-002 裸の
コンパイラ名を `PATH` から探していなかった。BUG-003 裸の名前を `<cwd>/fpc` にしていた）。いずれも
テストを先に書いて直した。7 回の実行に分け、実時間で約 20 時間かかった（`samples/qwen-lora/tasks/T06*.md`）。

教訓（M1・M2 の残りのタスクすべてに適用する）：

- **タスクを小さくする。** タスクを 1 回の実行に丸ごと渡すと、Qwen がツール呼び出しの上限（250 回）に
  達し、文脈の圧縮と Bedrock のエラーで止まった。事実ファイル（`tasks/Txx-facts.md`）と、1 つ 60 ターン
  ほどまでの段階（a、b1…、c…）に分けて書く。T10/T11 はいちばん細かく分ける。
- **日程。** Qwen は 1 回の応答に 20〜30 分考える。検証器 1 本で約 20 時間かかった。M1 の残り 12 タスクは
  1〜数週間かかりうる。T05 のあとで実績を測り、M4 に間に合わなければ、品質だけでなく日程の理由でも、
  一部を R4 の代わりの書き手（devstral、GPT-OSS-120B、Mistral Large 3）に回す。
- **カバレッジだけでは足りない。** UT の観点を必須にした（AGENTS.md）：大文字と小文字、変数が未設定の
  ときの既定値、裸の名前と相対パス。ITa は利用者と同じ条件で実行する：`QLORA_*` は未設定、プロジェクトの
  外から起動、オラクルと比べる。
- **信じずに確かめる。** gate ita は、NG の行に不具合 ID があれば OK と表示する。Qwen は NG が 7 件ある
  のに「pass」と報告した。各タスクの終わりに Claude がオラクルを自分で（scratchpad で）実行し、Qwen の
  出力と差分を取る。判定文ではなく NG の行を数える。
- **委任の仕組み**（`hermes-agent-setup` の `sdlc.bb`）：Mistral は Qwen への指示を短くして規則を落とす。
  `delegate` フック（`delegate_task` の pre_tool_call）が、各 goal の先頭に「まず <タスクファイル> を
  読む」を足す。タスクファイルは `tasks/run-task.sh` が書く `~/.hermes/sdlc/current-task` から読む
  （実行は一度に 1 つ）。Hermes の常駐 gateway は起動した実行の環境を持ち続けるので、フックは環境変数を
  使わない。`run-task.sh` は、gateway の GPU を隠す設定や `QLORA_*` が違えば起動しない（exit 3）。
  実行のたびに `~/.hermes/sdlc/delegations.log` を確かめる。
- **規則は AGENTS.md に置き**、タスクごとに繰り返さない：文字どおりの `[廃止]`（ゲートは `[廃止: ...]` を
  未実施と数える）、Python と Node.js の禁止（`.sdlc/config.edn` の `:forbidden-commands` で `terminal`
  から止めるようにした。Qwen はスクリプトファイル経由で python3 を使っていた）、ITa の条件、報告の決まり。

- **長考のきっかけを減らす。** T06 の Hermes のログ：ツールの拒否と失敗が約 100 回（execute_code 21、
  危険なコマンドの確認 約 40、Pascal ガード 約 30、patch の不一致 14）、文脈の圧縮が 68 回。長い沈黙
  （8〜28 分）は大きいファイルを丸ごと読んだ直後だった。対策：`run-task.sh` は
  `-t terminal,file,skills,todo,delegation` で起動する（`execute_code` なし。子は親にないツールを
  得られない）。delegate フックは、`.sdlc/config.edn` の `:delegate-skills` を先に読むようにも子へ
  伝える。AGENTS.md の「ツールの使い方」（スクリプトはファイルに書いて `bash` で実行、`rm -r` ではなく
  `mktemp -d`、試しのファイルにも `{$mode}`、行の範囲を指定して読む、`patch` の前に読む、フックの
  ソースは読まない）。タスクの設計：テストのプログラムを段階か関数のまとまりごとに分ける。分かって
  いないこと：思考がループしているか（ログには冒頭しか残らない）、サンプリングの設定（temperature 1、
  presence_penalty 0、思考の上限なし）が効いているか。Ollama での実験はユーザーの了承を得てから。

次：M1 の T01、T02、T03、T04、T05（H46）、T08、T13、T14、続いて T07、T09、T10、T11（H43）。
それぞれ事実ファイルと小さな段階に分け、`tasks/run-task.sh` で流す。

## ローカルセッション10（2026-11-17）：テーマ A を実装、M0 を準備

計画：C4 → M0 → M1 → M2 → M2g（M3 は別）。このセッションではまだ何もコミットしていない。
ここまで、すべて CPU で行った（GPU は Qwen のベンチマークが使っていた）：

- **テーマ A を実装**（DESIGN 7）：`plugin/` にスキル `plugin/skills/tch-fpc/`（`SKILL.md` 160 行、
  `reference/*.md` 8 つ、例 12、落とし穴 6、罠 6、`scripts/build-example.sh`）、
  `.claude-plugin/marketplace.json`、`tests/skill/check-examples.sh`（GPU を隠して
  `build/libtch-rocm` に対して 24 件 OK）、`tests/skill/check-index.sh`（索引 20 行 OK）。
  どちらも CI に入れ、README に節を足した。期待する出力では浮動小数をそのまま印字しない。
- **H38 は成り立つ**：どの落とし穴も安定したメッセージで失敗する。そのメッセージを `SKILL.md`
  と各ファイルの `expect-error:` に正確に引いた。
- **H37 は Hermes 側で成り立つ**：ローカルの Hermes の設定の `skills.external_dirs` に
  `<checkout>/plugin/skills` を足し、`hermes skills list` で `tch-fpc` が有効と表示される。
  Claude Code 側は push 済みのリポジトリが要る（`/plugin marketplace add tankoha/tch-fpc`）。
  ユーザーが行う。
- **H39 を準備**：`tests/skill/tasks/NN_*/` に課題 10 個（指示と期待する出力。Claude が書いた
  もので、学習データには決してしない）、`tests/skill/check-task.sh`（検査。リポジトリの外に
  置いた参照解で自己試験済み）、`tests/skill/run-h39.sh <with|without>`（ローカルの Qwen を
  メインのモデルにした Hermes。ツールは terminal/file/skills。with は `tch-fpc` を先に読み込む）。
  まだ走らせていない：GPU が空くのを待つ。
- **M0**：SDLC の雛形から `samples/qwen-lora/` を作り、英語にした（`AGENTS.md` が正で、
  プロジェクトの Pascal の規則を含む。`AGENTS_jp.md`）。`.sdlc/config.edn` は
  `:coverage-kind :c0`、`.sdlc/ut-coverage.sh`（fpcunit のテストを `-gl` でビルドし、kcov の下で
  動かしてまとめる）と `.sdlc/cobertura2lcov.bb`。**H50 は成り立つ**：使い捨ての試験用
  ユニットで、`sdlc.bb gate ut . --run` はテストしていない 1 行を NG と報告し、それを覆う
  ケースを足すと 100 % で OK になった。試験用ユニットは削除した。`samples/qwen-lora/work/` と
  `coverage/` は git 管理外。
- **リハーサル用モデルでの llama-server、CPU（M0）**：同梱のビルド（`39febd2ad`）は、GPU を
  隠した状態で 0.8B の GGUF を動かせる。`/tokenize`（`with_pieces` 付き）、`/apply-template`、
  `n_probs` 付きの `/completion` が応答する。`/completion` は
  `completion_probabilities[].top_logprobs[]` に `id`、`token`、`bytes`、`logprob`（自然対数）を
  返す。`/apply-template` は生成のプロンプトを `<think>\n` で終える（思考あり）。これで
  DESIGN 8.10 の最後の表のエンドポイントの行が決着した。

- **H39 を実施**（DESIGN 7.5「H39 の結果」）：スキルありで 10/10、なしで 10/10。合計時間は
  29 分と 55 分。結果は git 管理外の `build/h39/run1/`。C4：ローカルの Qwen は小さな tch-fpc の
  プログラムを書ける。関門の判断はユーザーが行う。

次：Hermes の Pascal 検証フック（`hermes-agent-setup` の `pascal/agent-hooks/pascal.bb`）は、
書いた `.pas` をそのファイルのディレクトリだけをユニットのパスにしてコンパイルする。このままでは
`Tch` を使う M1 のユニットがすべて「Can't find unit Tch」で差し戻される。M1 の前に、フックに
tch-fpc のパスを渡せるようにする（例えば fpc の追加オプションを入れる環境変数）。その後、
DESIGN 8.18 の順に Hermes で M1 を進める。

## 設計セッション10（2026-11-17）：テーマ B の詳細設計

ローカルセッションから Fable のサブエージェントとして実行した。成果は DESIGN 8.9〜8.19 と
UML 10。実装はしておらず、コミットもしていない。GPU にも Ollama にも触れていない。
計画が実現不可能だとは**分からなかった**。ユーザーの判断が要る点が8つある（下記）。

**このセッションで決めたこと**（理由は DESIGN）：
- マイルストーン M0〜M6（8.11）：27B の実行（M4）より前に、すべてを小さな `qwen35` の
  モデルで CPU 上で書いて動かし（M1、M2）、その小さなモデルで GPU 2枚の試運転もする
  （M2g）。27B の学習中は Qwen が止まるからである。H43 と H46 で M1 を締める。
- サンプルは `samples/qwen-lora/` に置く独立した SDLC のプロジェクトで、すべて Pascal、
  ユニット 17 個とプログラム 8 本（8.12）。
- LoRA：ランク 16、alpha 32。幹の 64 ブロックすべての、注意側の射影7種類に付ける
  （テンソル 208 個、パラメータ 39.58 M）。`TVarStore` はデバイスごとに1つ。
  ドロップアウトなし。`blk.64` には触れない（8.13）。
- ブロック単位の逆伝播は、Qwen に依存しないユニット `Recompute` にする。`TOptimizer` は
  状態を保存できないので、サンプルは自前の AdamW を持つ。チェックポイントは更新 50 回
  ごとで、再開は厳密に一致させる（8.14）。
- 最初の実行の学習の文は、思考なしの形式にする。損失は回答にだけ掛ける（8.14）。
- D3 の書き出し：メタデータはバイト列のまま写し、アダプタを足したテンソルは Q8_0。
  ファイルは 20.08 GB、Ollama では約 24.3 GB。確認の順は、恒等な写し、往復、忠実さ、
  H47、H45（8.15）。
- **H44 は計画から外す**。途中の確認は新しい H47（同梱の `llama-server` がリハーサル用の
  マージ済みファイルを読む）にする。
- データ：仕様に書くこと、レコードのスキーマ、割り当て（方言ごとに 1000 件）、方言ごとの
  フィルタ、重複の除去と漏れの検査、来歴（8.16）。**Oxygene のレコードは生成して
  `static-only` として保管し、コンパイラが来るまで学習から外す**。FPC で近似する
  Delphi は区分 `fpc-approx` で、学習には使い、報告は別枠にする。
- 評価：取り分けた課題 200 個、シード2つ、思考ありとなし、前と後。見出しは検証済みの
  3 方言の合計。Delphi と Oxygene は別の列。退行とツール呼び出しの確認。MTP の速さ
  （8.17）。
- Hermes のタスク 20 個（T01〜T20）と、それぞれの基準（8.18）。リスクと中止の基準
  R1〜R18（8.19）。

**上流のソースで確かめたこと**（llama.cpp の `39febd2ad`。同梱の `llama-server` が名乗る
コミット）と、GGUF そのものから確かめたこと：ブロックのグラフ、ゲート付きデルタ則
（トークンごとの形式と、チャンクの大きさ 64）、L2 正規化、畳み込み、RoPE（IMROPE。
テキストでは、ヘッドの 256 次元のうち 64 次元を、普通の回転位置埋め込みと同じに回す）、
Q と K の正規化、GQA、MTP のブロック、Q8_0 の量子化、前処理の正規表現、チャットの
テンプレート。罠を2つ見つけた：キーのヘッドは、線形ブロックでは**タイル状に繰り返す**
（`j mod 16`）が、全注意ブロックでは**割る**（`h div 6`）。そして、**Ollama は GGUF の
チャットのテンプレートを使わない**（Modelfile は `RENDERER qwen3.8`）ので、
レンダリング済みのプロンプトを1つ採取する必要がある。まだ記憶に頼っているものは、
DESIGN 8.10 の最後の表にまとめた。

**ユーザーへの質問**（2026-11-17 に回答。2 を除く）：
1. ~~リハーサル用モデル~~ **0.8B をダウンロード済み**（Unsloth の Q4_K_M と mmproj BF16 を
   `build/models/` に。sha256 を確認。Q5_K と Q8_0 のテンソルがあり、出力層は共有、MTP の
   ブロックは無い。DESIGN 8.11）。
2. **未決：** Oxygene を最初の実行から外すか（8.16。データセットを凍結する前にコンパイラが
   届けば別）。それとも未検証の区分を承知のうえで学習に入れるか。（設計は引き続き
   「外す」を仮定。）
3. ~~推論の文~~ **最初の実行では入れない（設計どおり）**（8.14）。ユーザーから懸念点の
   質問があり、8.14「推論の文：懸念点」に記録した。2回目の実行では、Qwen 自身の推論のうち、
   最終的なコードがふるいを通ったものだけを入れる（決定）。
4. ~~プロンプトの言語~~ **英語 90 % / 日本語 10 %**（8.16）。
5. ~~データセット~~ **公開する**。取り分けた評価の課題と、Opus/Sonnet が書くその参照解は、
   この公開リポジトリに置いてよい（学習データには決してしない）。データセットは
   `samples/qwen-lora/data/dataset-v1/` に置く（決定。DESIGN 8.16「公開」）。
6. ~~カバレッジ~~ **kcov 43 を導入済み。FPC のバイナリで動き、lcov は Babashka の変換器で作る（DESIGN 8.9 H50）。ゲートそのものは M0 で。** FPC には gcov のような計測の仕組みが
   無い。kcov はネイティブのバイナリの DWARF の行表を読む（`-gl` でビルド）。Ubuntu の
   アーカイブにある。行しか測れないので、このプロジェクトの `.sdlc/config.edn` は
   `:coverage-kind :c0` とし、kcov が lcov を直接書けなければ、出力を Babashka で lcov に
   変換する。
7. ~~代わりの書き手（R4）~~ **この順：ローカルの
   `devstral-small-2:24b-instruct-2512-q4_K_M`、GPT-OSS-120B（Bedrock）、Mistral Large 3
   （Bedrock）。3つとも書けなければ止まってユーザーに判断を仰ぐ**（R4）。
8. ~~SDLC の文書の言語~~ **英語が正、日本語訳は末尾に `_jp`**（リポジトリの他の部分と同じ）。

**次のローカルの手順。この順に：**
1. 上の質問に答える。リハーサル用モデルをダウンロードする（1）。
2. C4 はこれまでどおり：テーマ A、下のローカルの手順を H39 まで。
3. M0（DESIGN 8.11）：SDLC のプロジェクトの雛形から `samples/qwen-lora/` を作る。H50 を
   決着させる。同梱の `llama-server` が、GPU を隠した状態
   （`HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1`）でリハーサル用モデルを CPU で
   動かせること、`/tokenize`、`n_probs` 付きの `/completion`、`/apply-template` が
   DESIGN 8.10 の最後の表の仮定どおりに答えることを確かめる。`samples/qwen-lora/work/`
   を `.gitignore` に足す。
4. T01〜T06、T08、T13、T14 を Hermes に渡す（DESIGN 8.18）。残りは、そこに書いた順に。
   リハーサル用モデルでの H46 と H43 の結果を、ここに記録する。
5. 並行して（M3）：Opus/Sonnet が `data-spec/` と評価の課題を書く。Mistral が生成する。
   `qlora_verify` と `qlora_dataset` でデータセット v1 を凍結する。ユーザーが基準の
   評価を実行し、Ollama からレンダリング済みのプロンプトを1つ採取する。
6. M2g、M4、M5 はユーザーが実行する。内容は DESIGN 8.18 の最後に挙げた。中止の基準は
   DESIGN 8.19。

新しい仮説：H47（`llama-server` でのマージ済みファイル）、H48（生成器の歩留まり）、
H49（マージ後の MTP の速さ）、H50（カバレッジの道具）。このセッションの使い捨ての
道具：`build/design10/`（Git 管理外）。

## ローカルセッション9（2026-11-16）：ROCm 版 libtorch を戻し、GPU の関門を実行

**現状。** 何もコミットしていない。作業ツリーには設計セッション9の文書（DESIGN 7 と 8、
UML 9、このファイル、`_jp` の訳）と、下記の関門の結果がある。テーマ A も B も未実装。

このセッションでしたこと：
- ROCm 版 libtorch を `libtorch-rocm/` に戻した（`build-version` 2.13.0+rocm7.1。zip は
  `~/Downloads` に残す）。DESIGN 4.8 のシンボリックリンク8つ、`build/libtch-rocm` を
  ビルド（警告は同じ4つ）。このホストに CPU 版 libtorch はない：CI は自分でダウンロード
  する。ROCm 版も CPU で動く。
- `build/libtch-rocm` にリンクした CI の6試験（abi、api、nn、jit、generated、ownership）が
  `HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1` で CPU 上ですべて通る。
- `rocm-smi` と `libdrm-dev` を導入（ユーザーが実施）。2枚は RX 9070 XT（PCI 03:00.0、
  HIP デバイス 0、モニター2台を表示）と RX 9070（PCI 09:00.0、HIP デバイス 1）。
  Raphael の iGPU（10:00.0）は有効で、DP と HDMI の出力がある。
- **GPU の関門（C2）を実行：T = 1024 で通過、新しい条件付き。** 数値は DESIGN 8.8 の
  「関門の計測結果」、プログラムは `build/gate-2026-11-16/`（git 管理外）。T = 2048 の
  2回目の実行で、labwc の下の XT の gfx リングがハングし、デスクトップのセッションが
  再起動した。

次にすること（順に）：
1. ~~**ユーザー：** モニターを iGPU に移す~~ **2026-11-17 完了**：`boot_vga` は
   10:00.0、RX 9070 は2枚とも待機時 0.08 GiB。その時点で接続を検出できたのは DP の
   モニター（`card2-DP-7`）だけだった。HDMI のほうを確かめる。
2. ~~振り分けを調整して H42 を再実行~~ **2026-11-17 完了**（DESIGN 8.8「関門の再実行」）：
   36/28 で T = 1024 は毎秒 167 トークン（13.06 / 13.88 GiB）、保存する入力をホストに
   置いて T = 2048 は毎秒 172 トークン（14.03 / 14.74 GiB）。リングのタイムアウトなし。
   関門は通過。
3. **ユーザー：** ~~C1~~ **2026-11-17 に D3 に決定**。C3：~~Mistral の出力の規約~~
   **2026-11-17 に決着（Apache-2.0）**。~~GGUF を土台にすること~~ **最初の実行は
   GGUF、原本はその後**。~~Oxygene の除外~~ **Oxygene は範囲に入れる**（RemObjects に
   ライセンスを打診中）。~~blob の読み取り権限~~ **ACL を設定し、blob 2つとも読める**
   （下記と DESIGN 8.8「決定」）。C3 は完了。その後、次の設計セッションが DESIGN 8 を続ける
   （マイルストーン、モジュール構成、LoRA 層、データ仕様、評価、Hermes の工程への引き渡し）。
4. 並行して：テーマ A（下のローカルの手順、C4）。

## 設計セッション9（2026-11-16）：知識パッケージを設計。27B のファインチューニングは実現性の関門で停止

ローカルセッションから Fable サブエージェントとして実行した。テーマは2つ。決定と数値は
DESIGN 7 と 8 にある。実装はしておらず、設計セッションは何もコミットしていない。

**テーマ A — LLM 向けの知識パッケージ（DESIGN 7）：設計済み。ローカルで実装できる。**
`plugin/` 以下のプラグインに、スキルを1つ `plugin/skills/tch-fpc/`（`SKILL.md`、
`reference/`、`examples/`、`pitfalls/`、`traps/`、`scripts/build-example.sh`）。ルートに
`.claude-plugin/marketplace.json`、検証は `tests/skill/`、CI にステップを1つ追加。
英語のみ。ライセンスはリポジトリと同じ。

テーマ A のローカル作業：
1. `plugin/.claude-plugin/plugin.json` と、ルートの `.claude-plugin/marketplace.json`。
2. `scripts/build-example.sh` と `tests/skill/check-examples.sh`。残りを書く前に、例を
   1つ通す。
3. DESIGN 7.4 の例 12、落とし穴 6、罠 6。それぞれに期待出力か `expect-error:` の文言。
   **(H38)**：落とし穴ごとにコンパイラのメッセージを記録する。メッセージが安定しない
   ものは外すか書き直す。
4. DESIGN から `SKILL.md`（160 行以内）と `reference/*.md`、ドキュメント索引、
   `tests/skill/check-index.sh`。
5. CI：`libtorch-cpu` に `check-examples.sh`、`no-libtorch` に `check-index.sh`。
6. **(H37)**：Claude Code では marketplace 経由、Hermes では `skills.external_dirs` 経由で
   導入してみる。変更が要った点を書き残す。
7. **(H39)**：検査付きの課題 10 個を `tests/skill/tasks/` に置き、Hermes でローカルの
   Qwen に、スキルあり・なしの両方で解かせる。両方の合格率をここに記録する。下の条件
   C4 でもある。
8. README / README_jp に導入の短い節。プラグインのバージョンはリリースに合わせて上げる。

**テーマ B — Qwen3.8 27B のファインチューニングを tch-fpc のサンプルとして（DESIGN 8）：
判定は「条件付き GO」。設計は意図してここで止めている。** モジュール構成、LoRA の
クラス、データ仕様、マイルストーンはまだない。

判定の根拠：
- *実測したテンソル一覧からの計算：* 詰めたままの重みは2枚の GPU に 8.10 GB と
  8.43 GB。ブロック単位の再計算と、分割した損失計算で、2048 トークンのときのピークは
  16 GB 中およそ 13.4〜14.2 GB（活性化とランタイムの分は見積もり）。
- *実測（Ollama のログ）：* このモデルはこの GPU でプロンプト処理が 740〜1000
  トークン/秒。*見積もり：* 学習は 60〜250 トークン/秒。350 万トークンを 3 エポックで
  およそ 12〜49 時間。
- *実測（grep）：* モデルに要るテンソル演算は生成 API にすべてある。不足は小さい。
- *実測（導入済みの Ollama 0.40.13）：* Modelfile から新しい LoRA アダプタはもう
  作れない。同梱の `llama-server` には `--lora` が残っており、`llama-quantize` も同梱。
- *未実測：* GPU 上の libtorch に関することすべて（libtorch は未導入で、GPU には
  触れていない）。**その後ローカルセッション9（上記）で実測：** DESIGN 8.8 の
  「関門の計測結果」。

**条件 — どれもユーザーが決めるか、可能にする（得失は DESIGN 8.3、8.4、8.8）：**

- **C1、配備の経路。2026-11-17 に D3 に決定**（DESIGN 8.8「決定」）。
  - D2：GGUF の LoRA アダプタを、Ollama の外で `llama-server --lora` に読ませる。
    コードは最小で、学習したときと同じ構成になる。Hermes に2つ目のエンドポイントが
    要り、サーバを起動する仕組みも要る。(H44)
  - D3：アダプタを足したテンソルを Q8_0 で持つ、マージ済みの GGUF を `ollama create`
    で取り込む。Ollama のまま使える。VRAM がおよそ +3.3 GB。コードは増える（GGUF の
    書き出しとマージ）。(H45)
  - D4：元の bf16 の重みにマージし、上流のツールで量子化し直す。54 GB のダウンロードと
    Python の変換スクリプトが要る。
  - 設計セッションの考え：D3 を本線にし、最初の実験は D2（D2 の書き出しは D3 の一部）。
- **C2、GPU の関門。** ROCm 版 libtorch を戻す
  （`https://download.pytorch.org/libtorch/rocm7.1/` の
  `libtorch-shared-with-deps-2.13.0+rocm7.1.zip`。展開すると `libtorch-rocm/` に 12 GB。
  DESIGN 4.8 のシンボリックリンク8つ、続けて `build/libtch-rocm`）。Ollama のモデルを
  降ろして、使い捨ての計測を3つ走らせる：H40（モデルの大きさでの bf16 と fp16 の
  `matmul`、順方向と逆方向）、H41（Q4_K/Q6_K の逆量子化の速さ）、H42（合成した
  ブロック1つの VRAM ピーク、1024 と 2048 トークン、1プロセスから2デバイス）。
  1時間ほど。中止の基準：半精度の積が動かない、見込みが 30 トークン/秒未満、
  1024 トークンでピークが 15 GB 超。
  **その後の実施（2026-11-16、同日）：** ROCm 版 libtorch を戻した（`build-version`
  2.13.0+rocm7.1、シンボリックリンク8つ）。`build/libtch-rocm` はビルドでき（警告は同じ4つ）、
  これにリンクした CI の6試験（abi、api、nn、jit、generated、ownership）が
  `HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1`（GPU が見えないので `tests/api` の
  CPU 版向けの判定も成り立つ）で CPU 上ですべて通った。`rocm-smi` を導入済み。
  **H40/H42 のための新しい事実：** 2枚は同じではなく、GPU 0 が RX 9070 XT、GPU 1 が
  RX 9070（どちらも gfx1201、16 GB）。DESIGN 8.2 のブロック 32/32 の振り分けは同じ速さを
  前提にしているので、H40 で両方を測り、メモリだけでなく速さでも振り分けを決める。
  **関門の実行（2026-11-16）：T = 1024 で通過、新しい条件付き** — 詳細は DESIGN 8.8 の
  「関門の計測結果」。H40 と H41 は成り立つ（bf16 で 100 / 81 TFLOP/s、逆量子化は完全一致で
  モデルの順方向1回あたり約1秒）。合成した 64 ブロックの1ステップは T = 1024 で毎秒
  166 トークン、ピークは 12.79 / 14.89 GiB。T = 2048 は 9070 で（出力層の段階で）
  メモリ不足。T = 2048 の2回目の実行でデスクトップの GPU リング（labwc、XT）が
  ハングし、セッションが再起動した。次に GPU を回す前に：表示を iGPU に移す（または
  セッションなしで学習する）、振り分けを調整する（例 36/28）、T ≤ 1024 にするか
  保存する入力をホストのメモリに移す。
- **C3、入力。** `/usr/share/ollama/.ollama/models/blobs/` 以下のモデル blob
  （16.8 GB）を読めるようにする（コピーか、グループ/ACL の変更。root が要る。
  **2026-11-17 に読み取りだけの ACL で完了**。テキストの GGUF と `mmproj` の GGUF の
  どちらも読める）。~~54 GB の原本ではなく
  GGUF を土台にすることの確認~~ **2026-11-17：最初の実行は GGUF、原本は走りきった後に検討**。~~Mistral の出力を学習データに
  使うことについての規約の確認~~ **2026-11-17 に決着：Mistral Large 3 は Apache-2.0**。~~Oxygene を外すか~~ **2026-11-17：Oxygene は範囲に入れる**（RemObjects に
  ライセンスを打診中。コンパイラが来るまでのサンプルの扱いは次の設計セッションが決める）、Delphi の FPC による近似検証を、別枠で報告する区分として認めるか。
- **C4、準備の確認。** テーマ A を実装し、H39 を実施する。ローカルの Qwen がスキルを
  読んでも小さな tch-fpc プログラムを書けないなら、このサンプルは書けない。

C2 が通らなかった場合に相談する代案：(a) 同じ系列の小さいモデルをローカルで学習する
（コードは同じで、予行がそのまま成果になる）。(b) 学習のときだけ大きな GPU を1枚
借り、ほかはローカルのまま。(c) ファインチューニングをやめ、スキルに力を入れる。

ほかにユーザーに伝えること：
- 学習とローカル LLM は GPU を同時には使えない。27B の学習中は Qwen のサブ
  エージェントが止まる。1回の学習につき1〜2日。
- アダプタを入れると、MTP のドラフト用ヘッドが本体と合わなくなる。生成は遅くなる
  見込み（いまのドラフト採択率は 0.42〜0.89）。出力が誤るわけではない。
- DESIGN 8.1 のアーキテクチャの細部は、上流の `qwen35.cpp` をツールで要約したもの。
  デルタ則の本体、RoPE、チャットテンプレートは読んでいない。次の設計セッションで
  ソースを読むこと。

**次の設計セッション — 上の設計セッション10として実施済み。** 扱う予定だったもの（C1 は D3、C3 は回答済み。C4 は並行でよい）：段階的な
マイルストーン（小さい `qwen35` モデルで CPU 上の予行、次に 27B）、サンプルの
モジュールとユニットの構成、`TchNN` の言葉での LoRA レイヤー、再利用できる
ルーチンとしてのブロック単位の逆伝播、データのパイプラインとデータ仕様、評価
（取り置いた課題集での方言ごとのコンパイル/実行の合格率を、前後で）、Mistral の
外部設計が受け持つ範囲の境界。仮説 H43（稼働中のモデルとの対数確率の一致）と
H46（トークナイザの一致）は、その最初のマイルストーンに属する。

このセッションで立てた仮説：H37〜H39（テーマ A）、H40〜H46（テーマ B）。それぞれ
DESIGN 7 と 8 で最初に印を付けた箇所に定義がある。

## リリース v0.1.0（2026-10-14）

リポジトリは 2026-10-13 に公開した（事前に秘密情報・個人のパス・履歴・ライセンスの配置を
点検し、README の状況欄を更新）。最初のリリース **v0.1.0** は、タグ `v0.1.0`（コミット
b7933d8）の GitHub プレリリース：https://github.com/tankoha/tch-fpc/releases/tag/v0.1.0。
次：次のマイルストーンのテーマをユーザーと決め、設計セッション（Fable サブエージェント）へ。（済み：上の設計セッション9。）

## 全体レビュー（2026-10-12、ローカルセッション8の後）

独立した Opus のレビュアー3体（コードと設計、英日ドキュメント、テストの網羅。読み取り
専用で、各セッションの文脈は渡していない）がリポジトリ全体を見た。指摘はすべてコードで
確かめてから対応した。修正してコミットしたもの：
- DESIGN 4.8 の本文と 6 章の状況欄を実測の「結果」に合わせた（GpuBackend の規則、L2 一覧
  に `at_context_has_cudart`、CPU ビルドで例外になる呼び出し、GPU テストの項目 1b/2/6/7/8、
  モックの項目、フューザーフラグ）。4.6.10 の平坦化の項目は 4.8 を指す。4.6.9 のモックの
  数に注記。マイルストーン3のレイヤーの状況段落。ROCm アーカイブの実際の名前。autocast
  パッチはコンパイル済みと明記。
- HANDOFF：古い記述への前方参照（H32 修正、Fable による設計セッションの決定、未決事項の
  完了、ROCm の完了）。設計セッション6〜8の見出しから対応するローカルセッションを指す。
  「(below)」→「(above)」。
- UML の状況表と TchSys の箱、`CLAUDE.md` の作業の流れ、`Tch.pas`・`TchSys.pas`・
  `tests/jit`・`tests/gpu` のソースコメント。
- テスト：埋め込みの `PaddingIdx` を勾配で確認（旧チェックは失敗し得なかった）。GPU
  テストで `GpuBackend`、H33、H34 を判定（変種は `run.sh` が渡す）。GPU 上のスカラーへの
  `DoubleValue` は 6 を返すこと。`tests/api` で CPU ビルドの GPU API を判定。H26 の辞書の
  場合も新しい `Raw` を確認。モックの GPU スタブは本物が失敗する所で失敗し、
  `jit_mock_test` にフューザーフラグのテスト。

**追加対応（同日）：修正・コミット済み。**
- `TVarStore.AddEntry`：`<name>__<Count>` も既にあれば次の空いている番号。確認はすべて
  ストアを変える前（旧コードではテストが `EListError` で失敗する）。`TBatchNorm` は
  `Nd` が 1〜3 でなければ登録前に例外。
- コンパイラの仮説を判定に：`tests/compiler/h3`、`h10`、`h11` が結果を確認し、`run.sh`
  は 0 以外の終了を数える。`tests/ownership` が H1 の数を判定。`tests/fpu/run.sh` が
  全モードを判定（マスクありは +Inf が2回、nomask-small は EZeroDivide、nomask-large と
  pool-first は異常終了かハング）。
- テストのなかった API をテスト：メソッドのトレース（例外を出すものを含む）、
  `CreateFromStream(S, Device)`、`TTrainableJitModule` の `CreateFromStream`/
  `ForwardIV`/`Method`/`MethodIV`/`SetTrain`/`SetEval`/`Inner`、バッファ。
  `NonLinearityGain`、`KaimingNormal`、`TVarPath` の補助関数、`BackwardStepClipNorm`、
  転置畳み込みと layer norm の設定、`TRNN` のプロパティ。`SetCudnnUserEnabled`、
  `TchMaskFpuExceptions`。
- **新しいテストが見つけた不具合：** `NonLinearityGain(nlTanh)` が 1.6666666269 だった。
  FPC が `5.0 / 3.0` を Single で畳み込むため。`Double(5) / 3` に修正（DESIGN 4.6.1）。
- `tests/common/layers.inc`：`tests/nn` と `tests/gpu` が共有する、畳み込みの
  パディングと RNN の手計算の準備。

**B7、2026-10-13：ハンドル型を決めて実装。** DESIGN 3 は
`type PTorchTensor = type Pointer;`（区別されたポインタ型）としていたが、コードは
素の `Pointer` だった。*実測*（FPC 3.2.2）：`type Pointer` の別名は区別されず
（値引数・`var` 引数・代入のすべてでコンパイルが通る）、別々の空レコードへの
ポインタなら区別される（"Incompatible type"。`nil`、型なしの `Pointer`、
キャストは従来どおり通る）。`TchSys.pas` は `PTorchTensor`、`PTorchScalar`、
`PTorchOptimizer`、`PTorchModule`、`PTorchIValue` をその形で宣言するようにした。
`TchSysGenerated`（使用約 4,700 か所）を含むコード全体がエラーなく再コンパイル
でき、隠れた取り違えはなかった。わざと `at_free(<PTorchIValue>)` と書くと
コンパイルエラーになる。C 側と ABI は変更なし。`{$packrecords c}` は不要なので
付けていない（`torch_api.h` に struct はなく、レコードは C の境界を越えない）。
レコードを渡す最初の関数を宣言するときに足す。DESIGN 3 を更新。

**A2、2026-10-13：ストアの巻き戻し。** ユーザーは事前チェックより巻き戻しを選んだ。
`TVarStore.RollbackTo(ACount)` は、ストアの変数が `ACount` 個だった時点より後に登録
された変数を取り除く。変数を登録するすべてのコンストラクタ（と
`TTrainableJitModule.RegisterInto`）は、例外が出たらこれを呼んで再送出する。
テスト：`TestRollback`。DESIGN 4.6.2 と 4.6.5 を更新。

レビューで出たものは、もう何も残っていない。

## ローカルセッション8（2026-10-12）：GPU（4.8）を実装し、RX 9070 で動作

**現状。** 4.8 は実装・コミット済み。作業ツリーはクリーン。設計セッション8のローカル手順
1〜10 は完了。ローカルセッション4の終了時に戻した設計項目はすべて実装済みになった。

- `csrc/libtch/CMakeLists.txt`：`-DTCH_LIBTORCH_DIR=<dir>` の手動リンクモード
  （`option()` ではなく `CACHE PATH`）。既定の経路はビット単位で同一。ビルド：
  `build/libtch`（CPU、不変）、`build/libtch-rocm`（`cmake -S csrc/libtch -B
  build/libtch-rocm -DTCH_LIBTORCH_DIR=$PWD/libtorch-rocm -DCMAKE_BUILD_TYPE=Release
  && cmake --build build/libtch-rocm -j 12`、約1分）、`build/libtch-manual`（CPU
  アーカイブでの手動モード、確認用のみ）。
- `TchSys`：`atc_*`、`at_context_*`（`at_context_has_cudart` を追加）、
  `atm_fuser_cuda_*` の external。`Tch`：`CudnnIsAvailable`、`CudaManualSeed(All)`、
  `CudaSynchronize`、`CudnnUserEnabled`/`Set…`、`SetCudnnBenchmark`、
  `TGpuBackend`/`GpuBackend`、`GpuRuntimeVersion`、`CudnnVersion`、
  `TDevice.ToString`。`TchJit`：`JitFuserCudaEnabled`/`SetJitFuserCudaEnabled`。
  `TchNN`：`TRNN` の条件付き cuDNN 平坦化呼び出し。
- `tests/gpu/gpu_test.pas` ＋ `run.sh [rocm|cuda|cpu]`：RX 9070 で全項目 OK。`cpu` は
  `SKIP` を出す。モック：CPU ビルド相当のスタブと `TestGpuBackend`。CPU の jit テスト：
  fuser フラグ。CPU での回帰（abi、api、nn、jit、モック）：すべて OK。
- `libtorch-rocm/lib` には zip に含まれない **シンボリックリンクが8つ** 必要だった
  （SONAME のリンク7つと `libnuma.so`）。ないとプロセスが起動しない。コマンドは
  DESIGN 4.8「結果」にある。展開し直したらやり直すこと。

**実測で設計と違ったこと**（すべて DESIGN 4.8「結果」）：
- H34 不成立：ROCm に cuDNN はない（`CudnnIsAvailable` は False）ので、そこでは RNN の
  平坦化は呼ばれない（H30 は対象外）。RNN の数値は再現。
- H35：ROCm では `has_hip` False、`has_cuda` True、`has_cudart` False。`GpuBackend` は
  「HIP、または CUDART なしの CUDA」を ROCm とする。`GpuRuntimeVersion` は ROCm で例外。
- libtorch 2.13 では nvfuser が削除済み：`SetJitFuserCudaEnabled(True)` はどのビルド
  でも例外。
- `libtorch_rocshmem.so` は起動時に stderr へ `(null): No such file or directory` を
  4回出す（RDMA 用の `dlopen`）。害はない。
- Haiku がモックのスタブと2回の回帰を担当した。今回は作業も報告も正確だった（差分は
  レビュー済み）。

**未解決 / 次（設計済みで未実装のものは残っていない）：**
- CUDA の経路は未実測（ここに NVIDIA の GPU はない）：`gbCuda` の分岐、cuDNN の
  平坦化呼び出し、`GpuRuntimeVersion`/`CudnnVersion` の値。
- H29（tch-rs が書いた `.ot` との相互運用）は依然 Rust ツールチェーンが要る。
- 次のマイルストーンはまだ設計がない：ユーザーとテーマを決めて設計セッションを行う
  （セッション6〜8と同じく Fable サブエージェントで）。

## ローカルセッション7（2026-10-12）：マイルストーン3のレイヤー（4.6.10）を実装

**現状。** 4.6.10 は実装・コミット済み。作業ツリーはクリーン。設計セッション7のローカル
手順 1〜6、8、9 は完了。手順7（任意のモック確認）は省いた：名前と順序は libtorch に対して
確認している。

- `src/TchNN.pas`：`TConvConfigND`、`DefaultConvConfigND`、`ConvConfigToND`、
  `PadWithMode`（非公開の `ModeNames` を置き換え）、`TConvND` ＋ `TConv1D/2D/3D`
  （`TConv2D` は基底を付け替え、API は不変）、転置畳み込みの一族、`TGroupNorm`、
  `TRNNConfig`/`TRNNState`/`TRNN`/`TLSTM`/`TGRU`、`TIdentity`。
- `tests/nn/nn_test.pas` のグループ 11、4.6.10 の項目 1〜11（44 チェック）：libtorch
  2.13.0 CPU ですべて OK。実測済みの数値をすべて再現（conv1d の各モード、PyTorch 順の
  ND パディング `[[7, 10], [5, 8]]`、転置 1D/2D/3D、group norm ±0.99998、GRU
  `0.380797`、LSTM `0.380797 / 0.181700`、tch-rs の RNN 設定 10 通り、`BatchFirst
  False`）。グループ 8 の畳み込みの数値は新しい基底を通しても不変。
- 回帰：`tests/abi`、`tests/api`、`tests/nn`、`tests/jit`、モック — すべて OK。
- `docs/UML.md`/`UML_jp.md`：4.6.10 の要素から planned を外した。

**実装中に見つかった設計との違い**（DESIGN 4.6.10 の末尾に記録）：
- RNN のコンストラクタの引数は `AHiddenDim`：`HiddenDim` はプロパティ `HiddenDim` と
  重複識別子になる。
- protected の `TRNN.Create` は警告 3018 を出す。`TJitModule.CreateRaw` と同じく
  `{$push}{$warn 3018 off}` で抑える。

**次：** **4.8 GPU** — 未実装で残る唯一の設計項目。ROCm の前提はそろっている
（`libtorch-rocm/`、H32/H33）。下の設計セッション8のローカル手順の 1 から始める。
H31、H34、H35 は未解決。`TRNN` の cuDNN 平坦化呼び出し（H30）は入れ先の `TRNN` ができた。

## ローカルセッション6（2026-10-12）：TorchScript のオブジェクト（4.6.9）を実装

**現状。** 4.6.9 は実装・コミット済み。作業ツリーはクリーン。設計セッション6のローカル
手順 1〜8 は完了。

- `src/TchSys.pas`：external 4つ（`atm_create_class_`、`ati_object_method_`、
  `ati_object_getattr_`、`ati_clone`）。「未宣言」は `atm_fuser_cuda_*` だけになった。
- `src/TchJit.pas`：`ivObject = 14`、`IJitObject`（`TIValue` の前で前方宣言）、
  `TJitObjectHandle`、`FromObject`/`:=`/`AsObject`、`ToC` はクローン、`FromC` は
  ポインタを保持（`Keep`）、`TJitModule.CreateClass`、`JitLiveObjects`。
- `tests/jit/jit_test.pas`：`TestObjects`、4.6.9 の項目 a〜g（29 チェック）、
  libtorch 2.13.0 CPU ですべて OK。**H26、H27、H28 は成立**（結果は DESIGN 4.6.9 に
  記録）。`[O, 42]` は `:=` で要素ごとに変換される（未実測だった）。
- モック：`mock_tch.c` のタグ 14 オブジェクト、`jit_mock_test.pas` の `TestObjects`。
  `tests/mock/run.sh` は OK。
- 回帰：`tests/abi`、`tests/api`、`tests/nn`、`tests/jit`、モック — すべて OK。
- `docs/UML.md`/`UML_jp.md`：4.6.9 の要素から planned を外した。

**実装中に見つかった設計との違い：**
- `CreateClass(const ClassName: …)` はコンパイルできない：`ClassName` は
  `TObject.ClassName`（重複識別子）。引数名は `QualifiedName`。DESIGN 4.6.9 を更新。
- モックの数：モックのオブジェクトは1セル **＋属性ごとに1セル**（属性はクローンした
  ivalue）なので、設計の `mock_live_ivalues = 1` はテストでは `Cells`（`[1, 2.5]` で 3）。
  項目7（Device の兄弟が失敗）は文の前後の差分で確認する：ルーチン内では項目5〜6の
  一時変数がまだハンドルを持っている（H1）。差分は 0 — 変換済みの兄弟はすぐ解放される。

**Haiku との分担（このセッションから）。** ユーザーは、機械的な作業とテスト実行・報告に
Claude Haiku 4.5 のサブエージェントを使いたい。このセッションでは Haiku がモックのスタブ
（4.6.9 の仕様から）、UML の en/jp 同期、回帰の実行を担当した。モックにはリークがあり
（`ati_object_method_` が要素をクローンし、`ati_tuple` がさらにクローンしていた）、
その結果の失敗を「無関係」と報告した。UML の編集は1文を取りこぼした。どちらもここで
修正済み。したがって：Haiku には仕様が完全に決まった作業を渡し、失敗は解釈せずそのまま
報告させ、差分はレビューする。

**次（指定がなければどれからか聞く）：**
- **4.6.10 マイルストーン3のレイヤー**（CPU のみ。ローカル手順は下の設計セッション7）。
  4.8 の `TRNN` の flatten 呼び出しはこれに依存する。
- **4.8 GPU**（ROCm の前提はそろっている。設計セッション8のローカル手順の 1 から。
  H31、H34、H35 は未解決）。

## ローカルセッション5（2026-10-11〜12）：3つの設計がそろい、ROCm 版 libtorch を入手

**現状。** 以下はすべてコミット・push 済み。やりかけのものはなく、作業ツリーはクリーン。

- **設計セッション6〜8（下の各節）** は、このローカルセッションから Claude Fable 5.1 の
  サブエージェントとして1件ずつ実行し、ここで確認してコミットした：TorchScript の
  オブジェクト（DESIGN 4.6.9）、マイルストーン3のレイヤー（4.6.10）、CUDA/ROCm（4.8）。
  費用は Anthropic のクレジットで1件あたり約5〜6ドル。読む節を指定し、ツール呼び出しの
  目安を示し、ダウンロードを禁じた絞った依頼にすると後の回ほど安くなった。H36 はここで
  tch-rs 4227b89b の `src/nn/rnn.rs` と照合して解決（バイアスなしで stride0 を 2 にするのは
  明記済みの逸脱）。
- **`docs/UML.md` / `UML_jp.md`**：実装済みと予定の要素を描いた Mermaid の図8枚（ユニット、
  ユニットごとのクラス図、ForwardIV の所有権とファインチューニングのシーケンス、ビルドの
  変種）と状況表。予定の要素を実装したら更新する。
- **ROCm 版 libtorch を入手**（設計セッション8のユーザー側の前提1）：
  `https://download.pytorch.org/libtorch/rocm7.1/` の
  `libtorch-shared-with-deps-2.13.0+rocm7.1.zip` を `libtorch-rocm/` に展開（12GB、
  `build-version` は `2.13.0+rocm7.1`。zip は展開後に削除）。`.gitignore` に `libtorch-*/`
  を追加。アーカイブ名から `cxx11-abi` は消えているが cxx11 ABI。2.14.1+rocm7.14（1.6GB）も
  あったが、生成 op が 2.13.0 由来なので採らなかった。
  - **(H33) 解決：** `libtorch_hip.so` に `gfx1201`（RX 9070）がある。gfx1200、gfx11xx、
    gfx1030、gfx9xx もある。`gfx1036`（iGPU）はないので `HIP_VISIBLE_DEVICES=0` は引き続き
    必須。
  - **(H32) 解決：** `ldd libtorch_hip.so` で not found なし。`libamdhip64`、`libMIOpen`、
    `librocblas`、`libhipblaslt`、`librccl`、`libhsa-runtime64` が `lib/` に同梱。AMD の
    ROCm パッケージは不要。
    **ローカルセッション8で修正：** zip にはシンボリックリンクがなく、何かを読み込む前に
    8つ足す必要がある（DESIGN 4.8「結果」）。
  - **罠：** `LD_LIBRARY_PATH=libtorch-rocm/lib` にするとシステムのツールが同梱の
    `libtinfo.so.6` を読む（bash が "no version information available" と警告）。
    全体の `LD_LIBRARY_PATH` は使わず、DESIGN 4.8 のビルドごとの rpath を使う。
- **ユーザーとの約束（自動メモリにもある）：** 大きなダウンロードが終わったら報告して
  止まる。展開・検証は指示があってから。

**次（ユーザーが 18:00 のトークンリセット後に始める。指定がなければどれからか聞く）：**
- **4.8 GPU** — ROCm の前提はそろったので、下の設計セッション8のローカル手順を1から
  始められる（ユーザー側の前提1〜3は完了：アーカイブあり、H32 成立、ローカルログインから
  デバイスにアクセス可）。未検証の仮説は H31、H34、H35。
- **4.6.9 TorchScript のオブジェクト** と **4.6.10 マイルストーン3のレイヤー** — CPU だけで
  できる。ローカル手順は下の設計セッション6と7の節。
- いつもどおり最後に DESIGN/HANDOFF/UML（en + jp）を更新する。

## 設計セッション8（2026-10-11）：CUDA/ROCm を設計 — 上のローカルセッション8で実装済み

下の「引き継ぎ（ローカルセッション4の終了時点）」の項目3への回答 — 最後に残っていた
項目。設計のみ：何もコミットせず、何もダウンロード・インストールしていない。スクラッチ
パッドで使い捨ての cmake ビルドを 1 回。詳細と理由は DESIGN 4.8。

**決定**（DESIGN 4.8）：
- 変種ごとに展開した libtorch を 1 つ（`libtorch/` は今のまま CPU、`libtorch-rocm/`、
  `libtorch-cuda/`）、ビルドディレクトリも変種ごと（`build/libtch`、`build/libtch-rocm`、
  `build/libtch-cuda`）。Pascal ユニット、C ラッパー、ABI は不変：HIP は CUDA を装う
  （`libtorch/include/ATen/Context.h:638-650` で確認）ので、`TDevice.Cuda(0)`、
  `device_of_int`、`atc_*` はそのまま AMD GPU を指す。
- `csrc/libtch/CMakeLists.txt` に `-DTCH_LIBTORCH_DIR=<dir>` を追加：`find_package(Torch)`
  の代わりに手動のインクルード/リンク行（`-Wl,--no-as-needed libtorch.so`、続いて
  `libtorch_cpu.so libc10.so`、`-D_GLIBCXX_USE_CXX11_ABI=1`、`BUILD_RPATH <dir>/lib`）。
  理由は ROCm アーカイブの `Caffe2Config.cmake` が `LoadHIP.cmake` を include し、それが
  `/opt/rocm` の ROCm SDK を要求するから。CPU アーカイブ向けの既定経路は不変。
- L2：`atc_cudnn_is_available`、`atc_manual_seed(_all)`、`atc_synchronize`、
  `atc_user_enabled_cudnn`、`atc_set_user_enabled_cudnn`、`atc_set_benchmark_cudnn`、
  `at_context_has_cuda/hip/cudnn`、`at_context_version_cudart/cudnn`、`atm_fuser_cuda_*`。
  L3（4.7 のブロック）：`CudnnIsAvailable`、`CudaManualSeed(All)`、
  `CudaSynchronize(Index = -1)`、`CudnnUserEnabled`/`SetCudnnUserEnabled`、
  `SetCudnnBenchmark`、`TGpuBackend = (gbNone, gbCuda, gbRocm)` + `GpuBackend`、
  `GpuRuntimeVersion`、`CudnnVersion`、`TDevice.ToString`；`TchJit`：
  `JitFuserCudaEnabled`/`SetJitFuserCudaEnabled`。CPU ビルドで安全なのは
  `CudaIsAvailable` / `CudaDeviceCount` だけで、ほかは `ETorchNativeError` になる。
- `TRNN`：`Device.IsCuda and CudnnIsAvailable` のとき tch-rs の平坦化呼び出し
  （`_cudnn_rnn_flatten_weight(FFlatWeights, 4 または 2, InputSize, Mode 2/3, HiddenSize, 0,
  NumLayers, BatchFirst, Bidirectional)`）、結果は捨て、`ETorchNativeError` は握りつぶす
  （ヒントに過ぎない。MIOpen は拒否しうる）。
- `tests/gpu/gpu_test.pas` + `run.sh <変種>`：`CudaIsAvailable` が False なら `SKIP` と
  exit 0；それ以外は 4.6.7/4.6.8/4.6.10 の CPU の数値（`3 5 7`、`6`、`[0.9, 0.8]`、
  `0.380797`、`0.1817`）を再利用する 10 項目、H13 の実デバイス移動（項目 5）と H30
  （項目 8）。Raphael iGPU（`gfx1036`、非対応）を隠して `CudaDeviceCount = 1` にするため
  `HIP_VISIBLE_DEVICES=0` で走らせる。
- モック：新しい `atc_*`/`at_context_*` スタブは CPU ビルドと同じ値を返す；`mock_test.pas`
  は `GpuBackend = gbNone` とフューザーフラグの往復を確認。

**確認したこと**（何も変えていない）：`rocm-smi --showproductname` → GPU[0] RX 9070
`gfx1201`、GPU[1] Raphael iGPU `gfx1036`；`/sys/class/kfd` に両方ある（kernel 7.0.0 の
amdgpu/KFD は動作）。インストール済みの ROCm ユーザー空間は **`rocm-smi 7.1.1` +
`librocm_smi64`（Ubuntu）だけ**；`/opt/rocm` なし、`libamdhip64` なし、MIOpen なし、
`rocminfo` なし。ユーザーのグループ：`joerg adm cdrom sudo dip plugdev users lxd ollama` —
`render`/`video` には入っていないが、シートの ACL により `/dev/kfd` は既にユーザーから
読み書きできる。実測：手動リンクの CMakeLists で CPU アーカイブに
対して libtch が 28 秒でビルドできる；できた .so の `NEEDED` は `libtorch_cpu.so` +
`libc10.so` だけ（as-needed が傘を落とした — ゆえに GPU ビルドでは明示の
`--no-as-needed`。バックエンドは `libtorch.so` 経由でしか届かない）。

**新しい仮説**（ROCm 版 libtorch が要る。ここでは何も計測できない）：
- **H31** 手動リンクの libtch は ROCm アーカイブに対してもそのまま動く（`torch_api.cpp`
  に `__HIP_PLATFORM_AMD__` などの追加 define は不要）。
- **H32** `libtorch-cxx11-abi-shared-with-deps-2.13.0+rocmX.Y` アーカイブは HIP ランタイム、
  MIOpen、rocBLAS、hipBLASLt、RCCL を `lib/` に同梱している（`ldd
  libtorch-rocm/lib/libtorch_hip.so | grep 'not found'` で確認）。していなければ同じ X.Y の
  AMD ROCm ランタイムパッケージ。
- **H33** そのアーカイブに `gfx1201` のコードオブジェクトがある（`strings -n 7
  libtorch_hip.so | grep -oE 'gfx[0-9a-f]+' | sort -u`）。ローカルでは見えない；PyTorch の
  ROCm 7.x ビルドにはあるはずで、ROCm 6.x にはない見込み。
- **H34** ROCm で `atc_cudnn_is_available` は 1（hipify されたフック経由で MIOpen が cuDNN の
  代わりになる）。
- **H35** ROCm で `at_context_has_hip` は True；`at_context_has_cuda` も True かは不明
  （`GpuBackend` は HIP を先に見るのでどちらでも正しい。テストが両方を印字）。
- **H36** tch-rs `rnn.rs` の平坦化呼び出しは記憶から再構成（リポジトリはローカルにない）：
  `is_cuda && cudnn_is_available`、stride0 4、mode 2（LSTM）/ 3（GRU）、proj_size 0。
  **解決**：取りまとめ側のセッションが tch-rs 4227b89b `src/nn/rnn.rs`（154〜166 行、
  239〜251 行）で確認し一致。tch-rs はバイアスなしでも stride0 を 4 に固定するが、DESIGN 4.8
  はその場合 2（PyTorch）とし、明記済みの逸脱。

**ユーザー側の前提**（設計セッションでは行っていない。説明のみ）：
1. download.pytorch.org から `libtorch-cxx11-abi-shared-with-deps-2.13.0+rocmX.Y.zip`
   （CPU と同じ 2.13.0 の ROCm 版。2.13.0 向けに提供される最も高い ROCm バージョンを選ぶ —
   RDNA4/gfx1201 は ROCm 7.x が要る）を取得し、リポジトリ直下に `libtorch-rocm/` として
   展開（git-ignore）。何かビルドする前に上の 2 つのワンライナーで H33 と H32 を確認。
2. H32 が外れたら：X.Y に対応する AMD の ROCm ランタイムパッケージ（`rocm-hip-runtime`、
   `miopen-hip`、`rocblas`、`hipblaslt`、`rccl`、`hipfft`、`hipsparse`、`rocsolver`、
   `hiprand`）を AMD のリポジトリから入れる。手動リンクモードなら SDK（`rocm-dev`/cmake
   ファイル）は不要。
3. デバイスへのアクセス：`/dev/kfd` と `/dev/dri/renderD*` は `root:render` に ACL（`+`）
   付きで、デスクトップのログインからは `test -r /dev/kfd -a -w /dev/kfd` が既に通る
   （logind がシートに付与）ので、ローカルセッションからの実行には何も要らない。ssh/cron
   から走らせる場合だけユーザーを `render` と `video` に追加（`sudo usermod -aG
   render,video joerg`、再ログイン）。アクセスがないと `rocm-smi`（sysfs を読む）には
   見えていても HIP はデバイスなしと報告する。
4. CUDA 機の場合：`+cuXYZ` アーカイブを `libtorch-cuda/` に、NVIDIA ドライバ。ほかは変種を
   `cuda` にするだけで同一。

**ローカル実装リスト**（機械的。順序に意味がある）：
1. `csrc/libtch/CMakeLists.txt`：DESIGN 4.8 の `TCH_LIBTORCH_DIR` 分岐；従来の方法で
   `build/libtch` を再ビルドして変化なしを確認し、`-DTCH_LIBTORCH_DIR=$PWD/libtorch` で
   `build/libtch-manual` に 1 回ビルドして手動経路（CPU）が `tests/api` を通すことを確認。
2. `src/TchSys.pas`：上の L2 外部宣言（`uint64_t` は QWord、`int64_t` は Int64、C `bool` は
   `Boolean`、`int` は `cint`）；ユニットコメントの「未宣言」リストを空にする。
3. `src/Tch.pas`：4.7 ブロックへの追加、`TGpuBackend`、`GpuBackend`、`TDevice.ToString`；
   どの呼び出しが CPU で安全かを API コメントに書く。
4. `src/TchJit.pas`：`JitFuserCudaEnabled`/`SetJitFuserCudaEnabled`。
5. `src/TchNN.pas`：`TRNN` の protected コンストラクタ（`FFlatWeights` が完成したあと）に
   上記のガード付き・握りつぶしの平坦化呼び出し。
6. `tests/mock/mock_tch.c` のスタブ + `mock_test.pas` の確認；`tests/jit` に CPU での
   フューザーフラグの往復を追加。CPU ビルドで `tests/mock/run.sh`、`tests/api`、`tests/nn`、
   `tests/jit` を実行：変化なし。
7. `tests/gpu/gpu_test.pas` と `tests/gpu/run.sh`（変種引数、可視性変数、
   `-Flbuild/libtch-$v -k-rpath=...`）；まず `build/libtch` に対して走らせる：ちょうど
   `SKIP: no GPU in this libtorch`、exit 0。
8. ユーザー側の前提が済んだら：`cmake -S csrc/libtch -B build/libtch-rocm
   -DTCH_LIBTORCH_DIR=$PWD/libtorch-rocm -DCMAKE_BUILD_TYPE=Release && cmake --build
   build/libtch-rocm -j 8`；`ldd build/libtch-rocm/libtch.so | grep 'not found'` が空で
   あること。
9. `tests/gpu/run.sh rocm`：項目 1 の能力印字、H13 と H30 の結果、H31〜H35 の結果を各仮説の
   横（DESIGN 4.8 とここ）に記録；次に CPU リンクの `tests/nn` と `tests/jit` のバイナリの
   前に `LD_LIBRARY_PATH=build/libtch-rocm` — GPU 版 libtorch をロードしても CPU テンソルで
   全部通る（同じ ABI）。
10. ここに「ローカルセッション7」の節を追加（実際はローカルセッション8になった）（en + jp）；H31〜H36 を解決または修正済みと
    記す；数値が違えば DESIGN 4.8 を更新。

## 設計セッション7（2026-10-11）：マイルストーン3のレイヤーを設計 — 上のローカルセッション7で実装済み

下の「引き継ぎ（ローカルセッション4の終了時点）」の項目2への回答。項目3
（CUDA/ROCm）は未着手のまま。設計のみ：何もコミットせず、スクラッチパッド外に
コードなし。ローカル機で本物の libtorch 2.13.0（CPU）と FPC 3.2.2 に対して
実行したので、DESIGN 4.6.10 の数値は導出ではなく実測。

**決定事項**（詳細と理由は DESIGN 4.6.10）：
- tch-rs のジェネリックな `ConvConfigND<ND>` は、`TInt64Array` フィールドを持つ
  ジェネリックでない1つの `TConvConfigND`（`Nd = Length`）、1つの基底クラス
  `TConvND`（`Forward` は `FNd` で分岐）、スカラー設定のコンストラクタだけを持つ
  サブクラス `TConv1D/2D/3D` になる。`TConv2D` の API は不変、本体は基底へ移る。
  `ConvConfigToND(Cfg, Nd)`、`DefaultConvConfigND(Nd)`、`PadWithMode`（公開、
  `pmZeros` は `'constant'`）を追加。`TConvTransposeND` + `1D/2D/3D` と
  `TConvTransposeConfig[ND]` も同じ形（weight は `[In, Out div Groups, K..]`）。
- `TGroupNorm(NumGroups, NumChannels[, Cfg])` は `group_norm` 上。`Affine` のとき
  weight、bias `[NumChannels]` の順。
- `TRNN = class abstract`（tch-rs と同じく `TModule` ではない）に `ZeroState`、
  `Step`、`Seq`、`SeqInit`。`TLSTM` と `TGRU` で1つの
  `TRNNState = record H, C: TTensor end`（GRU は `C` を nil のまま）。`TRNNConfig`
  は共通。`FFlatWeights` は層ごと方向ごとに `weight_ih_l{L}[_reverse]`、
  `weight_hh_…`、`bias_ih_…`、`bias_hh_…` として登録。`SeqInit` は生成された
  `lstm`/`gru` を呼び、`out` の結果を関数結果（出力）と `OutState.H`/`.C` に受ける。
- `nn::Id` は `TIdentity`。
- tch-rs からの逸脱（それぞれ 4.6.10 に明記）：reversed-padding-repeated-twice は
  PyTorch の順（tch-rs のは非対称な ND パディングで誤り、実測）。`BatchFirst False`
  を `Seq`/`Step` で扱う。バイアス初期化は `Option<Init>` でなく素の `TInit`。
  `ZeroState` は kind/device を呼び出し時に最初の重みから読む。cuDNN 平坦化は
  CUDA/ROCm マイルストーンへ。

**計測**（プローブ `scratchpad/fable-layers/probe*.pas`、FPC 3.2.2 + libtorch 2.13.0
CPU）：
- M-A：`array of Int64` を取る基底コンストラクタ + サブクラスの `overload`
  コンストラクタ2つは、スカラー呼び出しも、サブクラス経由の継承 ND 呼び出しも解決する。
  グループ8の conv2d の数値は基底経由で不変。
- M-B / M-B2：`SeqInit(X, S, S)` は入口で `S` を nil にする（H8）→ `ETorchError
  "undefined tensor passed as hx to gru"`。`S := Step(X, S)` は安全（結果は一時変数経由）。
- M-C：4.6.10 のテスト一覧の全数値（conv1d の4モード、conv3d、非対称 ND パディング、
  conv_transpose 1D/2D/3D（stride 2 と `OutputPadding` を含む）、group_norm
  ±0.99998、GRU `0.380797`、LSTM `0.1817 / 0.380797`、tch-rs の5つの RNN 設定の形と
  変数名、`batch_first` False の形）。

**新しい仮説**（ここの CPU libtorch では測れない）：**H29** tch-rs が書いた
RNN/conv-transpose/group-norm の `.ot` ファイルとの相互運用（Rust が要る）。
**H30** CUDA/ROCm の store での cuDNN 平坦化呼び出し（項目3）。

**ローカル実装リスト**（機械的。すべて `src/TchNN.pas` と `tests/nn/nn_test.pas`、
L2 と C の変更なし）：
1. `TConvConfigND`、`DefaultConvConfigND`、`ConvConfigToND`、`PadWithMode`
   （private の `ModeNames` を置き換え、`pmZeros` は `'constant'`）を追加。
   `TConvND` に ND コンストラクタ（長さ検査は `ETorchError`）、
   `FPadTwice[2*I] = FPadTwice[2*I+1] = Padding[Nd-1-I]`、`Forward` は 4.6.10 の表
   どおり。`TConv2D` をその上に載せ替え（本体 →
   `inherited Create(P, In, Out, [K, K], ConvConfigToND(Cfg, 2))`）、`TConv1D`、
   `TConv3D` を追加。既存のグループ8を実行：不変。
2. `TConvTransposeConfig`、`TConvTransposeConfigND`、`Default*` 2つ、
   `ConvTransposeConfigToND`、`TConvTransposeND`、`TConvTranspose1D/2D/3D`。
3. `TGroupNormConfig`、`DefaultGroupNormConfig`、`TGroupNorm`。
4. `TRNNConfig`、`DefaultRNNConfig`、`TRNNState`、`TRNN`（protected コンストラクタ
   = `rnn_weights`、`GateMul` は 4 か 3。`Step`、`Seq`、`BatchDimIndex`）、`TLSTM`、
   `TGRU`（`ZeroState`、`SeqInit`）。`InState`/`OutState` は別変数という規則を宣言の
   そばに書く。
5. `TIdentity`。
6. `tests/nn/nn_test.pas` グループ11、4.6.10 の一覧の項目 1–11。最後の
   `TchLiveHandles = 0` は維持。
7. モック（`tests/mock`）：数値的に足すものはない。任意で、形だけのスタブ上で
   `TLSTM(2, 4)` の生成と登録順（2層双方向で16名）。
8. 回帰：`tests/nn`、`tests/api`、`tests/mock/run.sh`、`tests/jit`。
9. H29/H30 の結果はテスト可能になった場合だけ記録。ここに「ローカルセッション6」
   の節を追加（実際はローカルセッション7になった）（en + jp）。「引き継ぎ（ローカルセッション4の終了時点）」の項目3が
   残る設計作業。

## 設計セッション6（2026-10-11）：TorchScript のオブジェクトを設計 — 上のローカルセッション6で実装済み

下の「引き継ぎ（ローカルセッション4の終了時点）」の項目1への回答。項目2
（マイルストーン3のレイヤー）と3（CUDA/ROCm）は未着手のまま。設計のみ：何もコミット
せず、スクラッチパッド外にコードは置いていない。セッションはローカル機で動かしたので、
設計は本物の libtorch 2.13.0（CPU）とビルド済みの `libtch.so` に対して実測している。
すべて **DESIGN 4.6.9** にある。要約：

1. **ハンドル。** `IJitObject`、`TInterfacedObject` で参照カウントするインターフェース
   （4.1 の `TTensorHandle` と同様。インターロック、決定的な解放）。実装クラス
   `TJitObjectHandle` は implementation 部に隠す。レコードではなくインターフェースなのは、
   `TIValue` がフィールドを必要とし、オブジェクトのメソッドが `TIValue` を受け取り返す
   から：FPC はレコードを前方宣言できないがインターフェースはできる（実測）。
   `JitLiveObjects` が `TchLiveHandles` と同様に生きているハンドルを数える。
2. **`TIValue`。** `ivObject = 14`、フィールド `Obj: IJitObject`、`FromObject`、
   `IJitObject` からの `:=`、`AsObject`、`TagName = 'Object'`。**`FromC` はタグ 14 では
   ポインタを保持する**（`Keep` フラグ。ハンドルが所有）。**`ToC` は
   `ati_clone(Obj.Raw)` を返す** — 呼び出し側がクローンを解放し、ハンドルのポインタは
   解放のために C に渡されない（tch-rs の issue 475 の修正）。コンテナ内では特別な
   ことはない：`ati_to_*` は新しい `IValue` を渡し（実測）、後の子が失敗すれば
   変換済みの兄弟は `IValuesFromC` のローカル配列をコンパイラが巻き戻すことで解放される。
3. **API。** `IJitObject.MethodIV(Name, Inputs)` と `GetAttr(Name)`
   （`TJitModule.MethodIV` の形）。`TJitModule.CreateClass(ClassName, Inputs): IJitObject`
   （修飾名、例 `'__torch__.InputObject'`。tch-rs の `IValue` ではなくオブジェクトを返す、
   明記）。オブジェクトはモジュールを生かしておかず、その必要もない（実測：`atm_free`
   の後もメソッド呼び出しが動く）。
4. **L2。** external 4つ（`atm_create_class_`、`ati_object_method_`、
   `ati_object_getattr_`、`ati_clone`）、宣言は 4.6.9。**フォークへのパッチ：なし**
   （`atm_create_class_` の未使用ローカルは無害）。
5. **テスト。** `tests/jit/jit_test.pas` のグループ 14：`jit6`（`foo6.pt`、`y()` →
   `[6, 8, 10]`）、`jit_double_free`（`foo7.pt`、`make_input_object` の後 `add_them` →
   `[5, 7, 9]`、同じハンドルで2回）、`CreateClass`、実測したエラーメッセージ、タプル／
   リスト／辞書を通るオブジェクト、共有、`M.Free` 後のオブジェクト、数が戻ること、
   `10^4` 回のループ。モック：名前付き属性 `a0, a1, …` を持つタグ 14 の `mock_ivalue`、
   `mock_last_class`、`TestObjects`（8つの確認）。

**計測（libtorch 2.13.0 CPU、FPC 3.2.2。プローブはスクラッチパッドのみ）：**
- M9：`foo6.pt`/`foo7.pt` に生の C エントリポイント — 両オブジェクト結果で `ati_tag` は
  14。`y()` → `[6, 8, 10]`。`getattr x` → `[3, 4, 5]`。`ati_clone` は元の `ati_free` の後も
  モジュールの `atm_free` の後も動く。タプルの子は新しいポインタとして戻り、タプル解放
  後も使える。同じオブジェクトポインタで `add_them` を2回 → `[5, 7, 9]` が2回。
  `atm_create_class_('__torch__.InputObject', [T1, T2])` → `add_them` `[5, 7, 9]`。素の
  クラス名は失敗。エラーメッセージ9つを 4.6.9 に原文で記録（属性／メソッドなし、引数の
  数、オブジェクトへの `to_tensor`/`length`、未知のクラス、`__init__` の引数不足、引数の
  型違い、非オブジェクトのポインタ）。
- M10：FPC は `IJitObject = interface;` の前方宣言 → レコードのフィールド → レコードを
  使う完全なインターフェースを受け付ける。コピーはハンドルを共有、解放は決定的、
  ルーチンが戻った後に数は 0 に戻る（ルーチン内では一時変数が 1 を保つ、H1）。
  `SizeOf` は 16。
- M11：`atm_forward` はテンソルでない結果すべてに "forward did not return a tensor" を
  投げる（`torch_api.cpp` を読んだだけで、オブジェクトでは走らせていない → H27）。

**新しい仮説（本物の libtorch が必要）：**
- **(H26)** オブジェクトはタプルと同様に `GenericList` と `GenericDict` の値としても
  往復する（コンテナより長生きする新しいタグ 14 の `IValue`）。
- **(H27)** `foo6.pt` への `CreateClass('__torch__.TorchScriptClass', [x])` は
  `y() = 2x`。`foo6.pt` への `Forward`（テンソル API）は "forward did not return a
  tensor" を出す。
- **(H28)** `10^4` 回のオブジェクトメソッド呼び出しで `JitLiveObjects`、
  `TchLiveHandles`、RSS が平坦。

**ローカルセッション、この順で（機械的に）：**
1. `src/TchSys.pas`：4.6.9 の external 4つを `ati_free` の後に。ユニットコメントの
   「未宣言」リストは `atm_fuser_cuda_*` だけにする。
2. `src/TchJit.pas`、interface 部：`TIValueTag` に `ivObject = 14`。`TIValue` の前に
   `IJitObject = interface;`。フィールド `Obj: IJitObject`、`FromObject`、
   `class operator :=(const O: IJitObject)`、`AsObject`。`TIValue` の後に完全な
   `IJitObject`（新しい GUID。`Raw`、`MethodIV`、`GetAttr`）。`TJitModule.CreateClass`。
   `function JitLiveObjects: Integer`。ヘッダコメント：「オブジェクト未対応」を消し、
   「オブジェクトはモジュールを生かしておかない」を足す。
3. `src/TchJit.pas`、implementation 部：`TagNames` → `'Object'`。`LiveObjects` カウンタと
   `JitLiveObjects`。`TJitObjectHandle`（コンストラクタの順序は `inherited; Inc; FRaw := P`、
   デストラクタは `ati_free` + `Dec`）。`AsObject`/`FromObject`/`:=`。`ToC` の `ivObject`
   分岐（`ati_clone`、nil の `Obj` → `ETorchError('ivalue: nil object')`）。`FromC` の
   case 14 に `Keep` ローカル、`finally` に `if not Keep then ati_free(P)`。
   `TJitObjectHandle.MethodIV`/`GetAttr` と `TJitModule.CreateClass` は 4.6.9 の手順5の
   とおり（`IValuesToC`、呼び出し、`TchCheck`、`finally FreeIValues`、`FromC`。
   `CreateClass` は `.AsObject` で終わる）。`tests/mock/run.sh` をコンパイル（手順4まで
   モックにシンボルはないが、テストプログラムは使うものだけを参照するので既存の3つは
   リンクできる）。
4. モック：`mock_ivalue` に `cls`/`names`、`iv_clone`/`ati_free` の更新、
   `atm_create_class_` + `mock_last_class`、`ati_object_getattr_`、`ati_object_method_`、
   `ati_clone`、14 で失敗する `ati_length`。
5. `tests/mock/jit_mock_test.pas`：`mock_last_class` の external、4.6.9 の8つの確認を
   持つ `TestObjects`（数は呼び出し側で比較）、最後に `JitLiveObjects = 0`。
   `tests/mock/run.sh`。
6. `tests/jit/jit_test.pas`：4.6.9 のグループ 14「Objects」項目 a〜g、H26〜H28 を確認。
   最後の `TchLiveHandles = 0` の隣に `JitLiveObjects = 0`。ファイルヘッダのとおり
   ビルドして実行。
7. 回帰：`tests/jit`、`tests/mock/run.sh`、`tests/abi`（C は不変）、`tests/api`、
   `tests/nn`。
8. H26〜H28 の結果を DESIGN 4.6.9 の仮説の横に記録（en + jp）、ここに「ローカル
   セッション5」の節を追加（en + jp）。「引き継ぎ（ローカルセッション4の終了時点）」の
   項目2と3が残りの設計作業。

## ローカルセッション4（2026-10-11）：マイルストーン3（JIT）を実装

下のクラウドセッション5の手順1〜8を完了。すべてのテストが通る。
コミットは `8a912eb` … `b816950`。

1. **`FromArray` の改訂**（DESIGN 4.3）：`Single` のオーバーロードを削除し、残り4つに
   `AKind` を追加（`Double` + `kFloat` は Pascal 側で `Single` のバッファに丸める）、
   `FromSingleArray` を追加。`tests/compiler` に新しい `h2_fromarray.pas` と
   `xfail_h2_single.pas`、`tests/api` と `tests/nn` も更新。テストで見つけた罠：
   x86-64 では比較式中の実数リテラルは `Extended` なので `T.DoubleValue([0]) = 0.9` は
   False。`Double(0.9)` と比較する。
2. **4.6.7 の積み残し：** `TOptimizer.CreateRaw` を `{$push}{$warn 3018 off}` で囲んだ
   （警告は消えた）。半精度の `LoadPartial` の確認を `TestSaveLoad` に追加（通る：
   `u2` は `kHalf` で平均 42、`v2` は `kFloat` で平均 1、欠けているのは `['a.b.t2']`）。
3. **フォークへのパッチ：** `csrc/libtch/torch_api.{h,cpp}` に `atm_create`、
   `atm_register_parameter`、`atm_define`。libtch を再ビルド、`tests/abi` とモックは通る。
4. `tests/jit/models/foo.pt` … `foo8.pt` を tch-rs の2つのライセンスファイル、出典を書いた
   短い README とともに**取り込み**。
5. **`src/TchSys.pas`：** 4.6.8 の JIT の型と external。
6. **`src/TchJit.pas`：** `TIValue`、`TJitModule`、`TTrainableJitModule`、`Jit*` の
   グローバル。小さな逸脱（DESIGN 4.6.8 の末尾に記録）：`TagName` は `case`（値を明示
   した列挙型を FPC は配列の添字にできない）。`CreateByTracing` は
   `atm_create_for_tracing` 以降の *あらゆる* 失敗で後始末する。`Item`/`Key`/`Value` は
   範囲を確認する。
7. **モック：** `tests/mock/mock_tch.c` に `atm_*`/`ati_*`、
   `tests/mock/jit_mock_test.pas`（`ToC` や `FromC` で子が失敗しても C の ivalue が
   残らないことも確認）、`run.sh` に追加。
8. **`tests/jit/jit_test.pas`：** 13 グループすべて通る。**H19〜H25 はすべて成立**
   （結果は DESIGN 4.6.8 末尾の仮説の横）。

- 回帰：`tests/api`、`tests/nn`、`tests/generated`、`tests/ownership`、`tests/abi`、
  `tests/compiler/run.sh`、`tests/mock/run.sh` は通る。`tests/fpu/run.sh` は従来どおり
  （計測用で、マスクしないモードは設計上クラッシュまたはハングする）。
- 依頼どおり手を付けていないもの：マイルストーン3のレイヤー、CUDA/ROCm。

## 引き継ぎ（2026-10-11、ローカルセッション4の終了時点）— 項目1、2、3は上の設計セッション6、7、8で回答済み

**設計のみ**（CLAUDE.md）。止まっているものはなく、以下はどれも任意の次の
マイルストーン。本物の libtorch が必要なものは H26 以降として記すこと。

1. **TorchScript のオブジェクト（ati_tag 14）** — *設計済み：DESIGN 4.6.9、上の
   設計セッション6。* `ati_object_method_`、
   `ati_object_getattr_`、`ati_clone`、`atm_create_class_`。tch-rs の `Object`、
   テスト `jit6` と `jit_double_free`、アセット `foo6.pt`/`foo7.pt`（取り込み済みだが
   未使用）。DESIGN 4.6.8 にある参照カウント付きハンドル（オブジェクトは C の `IValue`
   を生かし続ける）と、`TIValue` がそれをどう持つか（コピーは共有。現在 `FromC` は
   タグ 14 で例外）が必要。
2. **マイルストーン3のレイヤー**（DESIGN 4.6.5 の先送りリスト）— *設計済み：DESIGN
   4.6.10、上の設計セッション7。*
3. **CUDA/ROCm** — *設計済み：DESIGN 4.8、上の設計セッション8。* これまで CPU のみ
   （H13 の実デバイスへの移動は未検証、
   `atm_fuser_cuda_*` は未宣言）。ローカル機には AMD Radeon RX 9070（Navi 48）と
   `rocm-smi` がある。ROCm 版 libtorch はまだ試していない。よって先に設計する GPU の
   経路は ROCm（libtorch の HIP ビルドはデバイスを CUDA として報告する）。

**次の設計セッションの進め方は未定：** クラウドのサービスクレジットを使い切ったため、
Fable への設計作業の渡し方はユーザーが後で決める。それまでここで待つものはない。（ローカル
セッション5で決定：Fable 5.1 のサブエージェントをローカルセッションから1件ずつ走らせる。）

## クラウドセッション5（2026-10-10）：JIT を設計、`FromArray` を改訂、ローカルセッション3を確認 — 上のローカルセッション4で実装済み

下の依頼（「クラウドへの引き継ぎ、ローカルセッション3の終了時点」）の項目1〜3に
回答しました。項目4（マイルストーン3のレイヤー、CUDA/ROCm）には手を付けていません。
設計のみ：何もコミットしておらず、スクラッチパッドの外にコードは書いていません。
要約：

1. **JIT（DESIGN 4.6.8）。** L2：`PTorchModule`、`PTorchIValue`、そこに列挙した 21 個の
   `atm_*`/`at_set_graph_executor_optimize` と 31 個の `ati_*` の external
   （`atm_named_parameters` は `TTorchLoadCallback` を再利用）。宣言しないもの：
   TorchScript のオブジェクト（タグ 14：`ati_object_*`、`ati_clone`、`atm_create_class_`、
   テスト `jit6`/`jit_double_free`、`foo6.pt`/`foo7.pt` — 参照カウント付きハンドルが要る
   ので後のマイルストーン）と `atm_fuser_cuda_*`（CUDA）。`TIValue`：タグの値 = `ati_tag`
   の 0〜13 と入力専用の `ivStringList`/`ivDevice`。静的コンストラクタ、`TTensor`/`Int64`/
   `Double`/`Boolean`/`String` からの暗黙の `:=`、`As*`/`Item`/`Key`/`Value` アクセサ。
   `ToC`（呼び出し側が解放）／`FromC`（消費する）は nil 初期化した子のスロットと
   `finally` での後始末。`GenericDict` は平坦なキー／値の `Items`。`TJitModule`：
   `Create(file[, device])`、`CreateFromStream`、`CreateByTracing`、`CreateEmpty` +
   `RegisterParameter` + `Define`（フォークの追加 `atm_create`/`atm_register_parameter`/
   `atm_define`：`Module::define`、`register_parameter`、`training` 属性の上の1行関数3つ）、
   `Forward`/`Method`（テンソル）、`ForwardIV`/`MethodIV`（ivalue）、`SetEval`/`SetTrain`、
   `ToDevice(device, kind)`、`Save`、`NamedParameters`（4.6.3 のトランポリンを `TchJit` に
   複製）、`Jit*` のグローバル関数。`TTrainableJitModule = class(TModule)`：
   `atm_load_on_device(P.Device)`、`P.Add('.'→'_' した名前, T, T.RequiresGrad)`、ハンドルは
   共有。`Forward(X, Train)` は `Train` が変わったときに `atm_train`/`atm_eval` で適用する
   （明示した差異：tch-rs は無視する）。**テスト資材：** tch-rs の `tests/foo*.pt` を
   `tests/jit/models/` に取り込む（ライセンスファイルを隣に）**かつ**、パラメータ付き／
   `self.training` のモジュールはテスト内で TorchScript のソースから作る。トレースだけでは
   パラメータを作れない。手計算できる数値を持つ13のテストグループは 4.6.8 に。
2. **`FromArray`（DESIGN 4.3）。** `Single` のオーバーロードを外す。`Double`/`Int64`/
   `Byte`/`Boolean` のオーバーロードは末尾に自然な既定値の `AKind` を持つ（`kFloat`/
   `kInt64`/`kUInt8`/`kBool`）。`Single` のバッファには `FromSingleArray`
   （`FromInt32Array` と同様）。実測：これですべての実数リテラルが `Double` に解決する
   （既定で float32 のテンソル。PyTorch の規則で、Python と同じビット列）。`[1, 2]` は
   `Int64` のまま。リテラル内の `Single` 変数は変換されるが、`array of Single` の変数には
   名前付きの関数が要る。
3. **ローカルセッション3の確認。** lr 1e-10：`‖g‖² = 80.955² + 8.974² = 6634.2`、
   `49 · 1e-10 · 6634.2 = 3.25e-5`、確認。実測の `-3.24e-5` は 23 付近の loss の float32 の
   分解能（1.9e-6）の範囲内。4.6.7 テスト7は tch-rs の *add* / *add_partial* の構成
   （`t123` は1回）に訂正。`TVarPath.Group`、`FullName` の検査（`TryGet` は `.`/`|` で
   例外）、`AddEntry` の nil 検査を承認。`CreateRaw` は private のまま。警告 3018 は
   `{$push}{$warn 3018 off} … {$pop}` で消す（実測：`strict private` でも警告は出る）。
   追加テストはすべて 4.6.7 に採用。1つ追加予定
   （`save_and_load_partial_var_store_incomplete_file` の半精度の後半）。

**クラウドでの計測（FPC 3.2.2。スクラッチパッドのみ）：**
- M4：オープン配列リテラルと `FromArray` のオーバーロードの組（表は 4.3）：実数リテラルが
  `Single` になるのは binary32 で正確に表せるときだけ — `[1.0, 2.0]`、`[2.5]`、
  `[1.0, 0.1]` は `Single` を選び、`[0.9, -1.9]`、`[3.14]`、`[0.1]` は曖昧。`Single` の
  オーバーロードがなければすべて `Double` に解決。`AKind` の既定値は解決を変えない。
- M5：明示したタグ値を持つ `TIValue` record（`TIValueTag(12) = ivGenericList`）、入れ子の
  タプル、`Int64`/`Double`/`Boolean`/`String`/record からの暗黙の `:=`。
  **`[T, 42, 1.5]` はこれらの演算子を通して `array of TIValue` 引数に要素ごとに
  変換される**。`SizeOf(Boolean) = 1`。
- M6：FPC は `private` と `strict private` のコンストラクタに `(3018) Constructor should
  be public` と警告する。`{$push}{$warn 3018 off} … {$pop}` で消える。
- M7：フォークの `torch_api.{h,cpp}` の `atm_*`/`ati_*` の領域は上流 4227b89b と同一
  （`diff`）。`foo*.pt` は zip 形式バージョン3で、その TorchScript（`code/__torch__.py`）
  は 4.6.8 に要約。
- M8：4.6.8 のインターフェース全体（`TIValue`、`TJitModule`、`TTrainableJitModule`、
  `Jit*` 関数）を、本体をスタブにした使い捨てのユニットとして本物の `Tch`/`TchNN` に対して
  コンパイル：エラーなし、プラグマで囲んだ `CreateRaw` からの警告なし、テストの呼び出し
  形 `ForwardIV([X, 42, 1.5])`、`Tuple([2.0, 3.0, 4])`、`GenericDict(['bar', X, 'foo',
  X])`、`StringList([...])` が解決する。

**新しい仮説（本物の libtorch が必要）：**
- **(H19)** 取り込んだ `tests/jit/models/foo*.pt` は libtorch 2.13 で読み込め、
  `jit_tests.rs` の数値（4.6.8 の項目1〜7）を与える。
- **(H20)** フォークの追加：`Module::define` は 4.6.8 の2つの TorchScript ソース
  （`torch.matmul`、`torch.t`、`self.training`）をコンパイルする。登録した `training`
  属性で `self.training` と `atm_train`/`atm_eval` が働く。`named_parameters` は登録した
  パラメータをその `requires_grad` とともに返す。
- **(H21)** パラメータの共有：var-store への1回の SGD ステップの後に
  `TTrainableJitModule.Forward(X) = 3.0` で、`Save` + 読み戻しで学習済みの値が保たれる。
- **(H22)** `ati_generic_dict` の `Dict[str, Tensor]` への特化が `foo8.pt` の `generate`
  に受け入れられる。
- **(H23)** 例外を投げるトレースのクロージャの後の `atm_end_tracing(M, name, nil, 0)` で、
  次の `CreateByTracing` が使える。
- **(H24)** `GenericDict` の往復は挿入順を保つ（`c10::Dict` は順序を保つ）。
- **(H25)** 新しいプロセスで `JitGetProfilingMode` は True。

**ローカルセッション、この順に（機械的）：**
1. `FromArray` の改訂（DESIGN 4.3）：`src/Tch.pas` — `array of Single` のオーバーロードを
   外し、他の4つに `AKind` の既定値を足し（`kFloat` の高速経路：Pascal 側で `Single` の
   バッファに変換。それ以外は `totype`）、`FromSingleArray` を足す。テスト：
   `tests/api/api_test.pas`（`TDoubleArray.Create(0.25, 0.5)` は今後 `kFloat` — `kDouble`
   を渡すか期待値を変える。`FromArray([0.9, -1.9])`、`FromArray([1, 2], kFloat)`、
   `FromSingleArray` を追加）、`tests/nn/nn_test.pas`（`Double(…)` のキャストは外せる）、
   `tests/compiler/h2_fromarray.pas`（新しい組。`[0.9, -1.9]`、`[3.14]`、`[1.0, 0.1]` →
   Double）と、`Single` と `Double` の両方があると `[0.9, -1.9]` が曖昧になることを示す
   新しい `xfail_h2_single.pas`。`tests/compiler/run.sh`、`tests/api`、`tests/nn`、
   `tests/mock/run.sh` を実行。
2. 4.6.7 の積み残し：`TOptimizer.CreateRaw` を `{$push}{$warn 3018 off}` / `{$pop}` で
   囲む。4.6.7 項目 7d の半精度の `LoadPartial` の確認を `TestSaveLoad` に足す。
3. フォークのパッチ：`csrc/libtch/torch_api.{h,cpp}` に `atm_create`、
   `atm_register_parameter`、`atm_define`（コードは 4.6.8）。libtch を再ビルド。
   `tests/abi`、`tests/mock/run.sh`（モックのスタブは手順7で。テストプログラムは使う
   ものしか参照しない）。
4. tch-rs 4227b89b（`tests/`）から `tests/jit/models/foo.pt` … `foo8.pt` と `LICENSE-MIT`、
   `LICENSE-APACHE` を取り込む。コミットメッセージに出典のファイルと
   `tests/create_jit_models.py` を書く。
5. `src/TchSys.pas`：4.6.8 の JIT の型と external。
6. `src/TchJit.pas`。各部分が単独でコンパイルできるようこの順に：`TIValue`（record、
   コンストラクタ、演算子、アクセサ）→ `ToC`/`FromC` → `TJitModule`（load/free/forward/
   method/eval/train/to/save）→ `NamedParameters` のトランポリン → `CreateByTracing` →
   `CreateEmpty` / `RegisterParameter` / `Define` → `Jit*` のグローバル →
   `TTrainableJitModule`。
7. モック：`tests/mock/mock_tch.c` に `atm_*`/`ati_*` のスタブ（4.6.8「モック」）、
   `tests/mock/jit_mock_test.pas`、`run.sh` に追加。
8. 4.6.8 の13グループによる `tests/jit/jit_test.pas`。出てきた順に H19〜H25 を確認し、
   結果を DESIGN.md の各 (Hn) の横に記録する。
9. DESIGN/HANDOFF（英語・日本語）を更新。その後、必要なら TorchScript のオブジェクト
   （タグ 14）、マイルストーン3のレイヤー（4.6.5 の先送り一覧）、CUDA/ROCm を
   設計セッションに戻す。

## ローカルセッション3（2026-10-10）：マイルストーン2を実装

下のクラウドセッション4の一覧の手順1〜5を完了し、すべてのテストが通ります。

1. **フォークのパッチ** `ato_set_momentum_group`：`} if` → `} else if`
   （`csrc/libtch/torch_api.cpp`）。libtch を再ビルドし、`tests/abi` と
   `tests/mock/run.sh` が通る。*パッチ前*のソースのビルドを H16 の計測専用に
   `build/libtch-unpatched/`（git 管理外）に残してある。
2. **L2/L3 の追加：** `src/TchSys.pas` に `TTorchLoadCallback`、`at_save_multi`、
   `at_load_callback_with_device`、`at_loadz_callback_with_device`、`PTorchOptimizer`
   と 14 個の `ato_*`（13 個 + `ato_free`）。`src/Tch.pas` に `TTensor.CopyFrom`
   （`at_copy_`）。
3. **`src/TchNN.pas`** は DESIGN 4.6 のスケッチどおり。小さな追加：`TVarPath.Group`。
   `TVarPath.FullName` が名前を検査するので `TryGet` も `.`/`|` を拒否する。`AddEntry` は
   nil テンソルで例外。private の `TOptimizer.CreateRaw` に FPC が「Constructor should be
   public」と警告する（無害。設計どおり private のまま）。参照に使った tch-rs のソースは
   4227b89b の `src/nn` と `tests` のスパースクローンで、セッションのスクラッチパッドに
   置いた（コミットしていない）。
4. **`tests/nn/nn_test.pas`**（ビルド方法はヘッダ）：4.6.7 の10グループすべてが通る。
   加えて AdamW の1ステップ目（`[0.899, -1.898]`、減衰が更新より先）、存在しないファイルの
   Load（`ETorchNativeError`）、`CopyFrom`、部分木への `TVarPath.SetKind`、`TSequential` の
   MLP、`AddFn` へのメソッドポインタも確認。**H13〜H18 はすべて解決**（結果は DESIGN.md の
   各仮説の横）。4.6.7 の訂正が2点：(a) `LoadPartial → ['a.b.t2']` は tch-rs の
   `add_partial` の構成（`t123` は1回）が必要。完全な構成だと `a.b.ccc.t123__3` も欠ける。
   (b) lr 1e-10 の判定は tch-rs では符号付き。loss は実際に 3.25e-5（手計算）／3.24e-5
   （実測）下がるので、絶対値 1e-5 の上限は成り立たない。`build/nn_test h16` は H16 だけを
   実行する（`LD_LIBRARY_PATH=build/libtch-unpatched` 用）。
5. **モック：** `tests/mock/mock_tch.c` に 4.6.7 のスタブ（オプティマイザのカウンタ、
   保存した名前、`err_after_first` / `nil_tensor` というファイル名で挙動が変わる load
   コールバック、`set_requires_grad`、`set_data`、`fill_`、`uniform_`、`copy_`、勾配
   モード）。`tests/mock/nn_mock_test.pas` を追加し、`run.sh` は両方を実行する。モックの
   インプレース op は2つ目のハンドルではなくコピーを返す（配線の確認のみ）。

- 回帰：`tests/api`、`tests/generated`、`tests/ownership`、`tests/compiler/run.sh` が通る。
- **新しい計測、(H2) 追記**（DESIGN 4.3）：オープン配列リテラルの要素型は先頭の要素で
  決まる。`[0.9, -1.9]`、`[3.14]`、`[1e-3]` は `FromArray` の `Single` と `Double` の
  オーバーロードの間で**曖昧**。`[1.0, 0.1]` は黙って `Single` を選ぶ。テストでの回避策は
  `[Double(0.9), -1.9]`。

## クラウドへの引き継ぎ（2026-10-10、ローカルセッション3の終了時点）— 上のクラウドセッション5で回答済み

**設計のみ**（CLAUDE.md）。本物の libtorch で確認が必要なことは H19 以降として記す。

1. **JIT マイルストーン（`TchJit`）。** 形は DESIGN 4.6 で決まっている（`TJitModule`
   クラス、`TIValue` タグ付きレコード、H10 解決済み、`TTrainableJitModule =
   class(TModule)`）。まだ機械的に進められない点：`torch_api.h`（201〜264 行）の
   `atm_*` / `ati_*` のどれをどう宣言するか（`atm_forward` と `ivalue` を返す
   `atm_forward_`、`atm_method[_]`、`atm_named_parameters` のコールバック — 4.6.3 と同じ
   トランポリン方式か）。`TIValue` ↔ `ivalue` の変換と所有権（`ati_free`、タプル、汎用
   リスト／辞書、マイルストーン3でどのタグまで）。`atm_to`/`atm_eval`/`atm_train`。
   `TTrainableJitModule` がパラメータを `TVarPath` に登録する方法（名前、学習対象フラグ）。
   **Python なしのテスト資材：** tch-rs のテストは `create_jit_models.py` で作った
   `tests/foo*.pt` を読む。それらを取り込む（ライセンスは tch-rs と同じ MIT/Apache）か、
   Pascal から `atm_create_for_tracing` / `atm_end_tracing` / `atm_save` でモジュールを
   作るか。4.6.7 のように手で確かめられる数値で。
2. **`FromArray` のリテラル（H2 追記）。** 先頭要素の規則を文書化するだけか、名前付きの
   `FromSingles`/`FromDoubles` を足すか、オーバーロードの組を変えるか（例：`Single` を
   外して実数リテラルを `Double` にする。PyTorch の既定 float32 とはずれる）を決める。
   `[1.0, 0.1]` が黙って丸められる点も考慮。
3. **ローカルセッション3で設計どおりにならなかった点の確認**（詳細は上の
   「ローカルセッション3」と DESIGN_jp.md の各項目の横）。それぞれ承認または修正し、
   DESIGN 4.6 / 4.6.7 をコードとテストの現状に合わせる：
   - 4.6.7 テスト3：lr 1e-10 の上限。DESIGN には tch-rs の判定は符号付きで、loss は
     3.25e-5（手計算）／3.24e-5（実測）下がると書いた。計算を確認すること。
   - 4.6.7 テスト7：`LoadPartial → ['a.b.t2']` は tch-rs の `add_partial` の構成
     （`t123` は1回）が必要。完全な構成だと `a.b.ccc.t123__3` も欠ける。DESIGN 4.6.7 は
     まだ直していない。
   - スケッチにない追加：`TVarPath.Group`。`TVarPath.FullName` が名前を検査する
     （`TryGet` も `.`/`|` を拒否する）。`AddEntry` は nil テンソルで例外。
   - private の `TOptimizer.CreateRaw` への FPC の警告「Constructor should be public」：
     private のままでよいか、別の生成パターンにするか。
   - 4.6.7 にないテストの追加（AdamW の1ステップ目 `[0.899, -1.898]`、存在しない
     ファイルの Load、`CopyFrom`、部分木の `SetKind`、MLP、`AddFn` へのメソッド
     ポインタ）：4.6.7 に取り込むか、テストだけに置くか。
4. **任意、後で：** マイルストーン3のレイヤー（DESIGN 4.6.5 の先送り一覧）、CUDA/ROCm
   （H13 の実際のデバイス移動は未確認。ここまで CPU のみ）。

最後にいつもどおり DESIGN/HANDOFF（英日）を更新すること。

## クラウドセッション4（2026-10-10）：DESIGN 4.6 を確定 — 上のローカルセッション3で実装済み

下の依頼（「クラウドへの引き継ぎ、ローカルセッション2の終了時点」）に回答しました：
DESIGN.md 4.6 にインターフェースのスケッチと小節 4.6.1〜4.6.7 を書き、それぞれ
4227b89b の tch-rs の具体的なファイルに根拠を置いています。何もコミットしておらず、
スクラッチパッドの外にコードは書いていません。決定事項の要約：

1. **初期化（4.6.1）。** `TInit` は `Kind`、`A`、`B` と Kaiming のペイロード（`Dist`、
   `Fan`、`NonLin`、`Gain`）を持つ。fan と gain の式は `init.rs` から（fan-in =
   `Dims[1] * prod(Dims[2..])`、ReLU の gain `sqrt(2)`、一様分布の範囲
   `sqrt(3) * gain / sqrt(fan)`）。`Make` = `f_init` を op 単位で（`zeros`/`ones`/
   `mul_scalar`、`uniform_`、`randn`、`empty.normal_`、`t_`、
   `linalg_qr(…, 'reduced', Q, R)`、`diag(0).sign`、`mul_`、`mul_scalar_`、`contiguous`、
   最後に `.view(Dims)` — 唯一の明示した差異で、PyTorch の形の規則）。`Make` に勾配
   ガードはなし。`Apply`（tch-rs の `Init::set`）は自分でガードする。tch-rs が `Float` を
   直書きしている箇所はどこでもストアの kind を使う。
2. **ストア（4.6.2）。** 追加のみの `array of TVarEntry`（名前、テンソル、trainable、
   グループ）+ 学習対象の添字の `array of Integer`（tch-rs の `trainable_variables`）+
   `TDictionary<String, Integer>` の索引（3.2.2 で計測、大文字小文字を区別）。重複する
   `Add` は tch-rs と同じく `<name>__<Count>` に改名。`.`、`|`、空の名前は例外。
   `GetOrAdd` は次元にかかわらず既存のテンソルを返す。`Freeze`/`Unfreeze` = 学習対象の
   要素への `set_requires_grad`。`SetDevice`/`SetKind` = その場での `set_data(to/totype)`。
   `half()` 系には `SetFloatKind`。`CopyFrom` は2パスで、`NoGradGuard` の下。
   等価性/コンテナの論点は閉じた：`TTensor` に `=` は不要。
3. **Save/Load（4.6.3）。** `Save` → `at_save_multi`（`.`→`|`）。`Load` / `LoadPartial` →
   `at_load_callback_with_device`（`.bin`/`.pt` → `at_loadz_callback_with_device`、
   `.safetensors` は例外）。`data` に `TLoadContext` クラスのインスタンスを渡す `cdecl` の
   トランポリン。例外は `AcquireExceptionObject` で捕まえ、C の呼び出し後に再 raise。
   エラースロットはどの経路でも空にする。C のハーネスで計測済み。読み込み時の精度の
   更新（`set_data(totype(ファイルの kind))` してからコピー）は tch-rs と同じ。
   `at_load_multi[_]` は使わない。
4. **オプティマイザ（4.6.4）。** `PTorchOptimizer = Pointer`、external は `torch_api.h`
   のとおり。構築時にすべての学習対象の要素を追加し、`ZeroGrad`/`Step`/`BackwardStep*` が
   新しいものを遅延追加（`FVarsInOptimizer`）。デフォルト値は `nn/optimizer.rs` から
   （AdamW の weight decay 0.01、RmsProp の alpha 0.99）。`ClipGradValue` =
   `grad.clamp_`。`ClipGradNorm` = 勾配ごとの `norm`、`stack(...).norm`、
   `mul_scalar_(coef)`。どちらも `NoGradGuard` の下。**フォークのバグを発見：**
   `ato_set_momentum_group` が `} else if` ではなく `} if`（`torch_api.cpp:564`）。
   ローカルでパッチする。
5. **レイヤー（4.6.5）。** `TLinear`（`linear`）、`TConv2D`（`conv2d`、スカラーの
   `ConvConfig`、padding モードは `pad` 経由）、`TBatchNorm`（Nd 1/2/3、`batch_norm`、
   `Train` を使う）、`TLayerNorm`（`layer_norm`）、`TEmbedding`（`embedding`）、関数と
   しての dropout。デフォルト値と変数名は 4.6.5 の表に tch-rs のファイルごとに。
   Conv1D/3D、ConvTranspose、GroupNorm、LSTM/GRU はマイルストーン3へ。
6. **Sequential（4.6.6）。** `specialize TObjectList<TModule>`。`AddFn` は4つの
   オーバーロード（関数、関数+Train、メソッド、メソッド+Train。解決を計測済み）。`Train`
   を全ての子に渡す。`ForwardAll`。
7. **ユニット/テスト（4.6.7）。** `TchNN.pas` 1つ。`TchSys` にオプティマイザ/save/load の
   external、`Tch.pas` に `TTensor.CopyFrom`。そこに挙げた手計算できる数値による
   `tests/nn/nn_test.pas`（初期 loss 22.99967、SGD の最初のステップ `w = 0.80955`、
   `b = 0.08974`、Adam の最初のステップ `lr·sign(g)`、tch-rs のクリッピングの数値、conv の
   padding のベクトル、`LoadPartial → ['a.b.t2']`）。mock は帳簿、コールバック、遅延追加の
   回数だけを確認する。

**クラウドでの計測（FPC 3.2.2、gcc 13。スクラッチパッドのみ）：**
- M1：`data` にクラスのインスタンスを渡し、C のハーネスから `cdecl` のトランポリンを
  3回呼ぶ。ハンドラで `AcquireExceptionObject`、呼び出し後に再 raise：クラスと
  メッセージは無傷、以後のコールバックは飛ばされ、ハンドルはすべて所有される。
- M2：mock の libtch に対する `TTensor` と `Generics.Collections`：
  `TDictionary<String, Integer>` は大文字小文字を区別し、重複する `Add` → `EListError`。
  `TTensor` フィールドを持つ `array of record` と `TList<TTensor>` はハンドルを正しく
  解放する（H1 の式の一時変数だけがルーチン終了まで残る）。抽象基底クラスと `for .. in`
  での `TObjectList<TModule>` が動く。`Contnrs.TObjectList` も動く。
- M3：関数ポインタ / メソッドポインタ、`Train` あり・なしの4つの `AddFn` オーバーロードは
  objfpc で曖昧さなく解決し、チェーンも動く。
- 副作用：`build/mock/libtch.so` が古かった（ローカルセッション2のスタブより前にビルド）
  ので `tests/mock/run.sh` で再ビルドした（45件のチェックが通る）。`build/` は
  git-ignore されているので、コミットするものはない。

**新しい仮説（本物の libtorch が必要）：**
- **(H13)** `set_data` は共有ハンドルを同期させる：`SetDevice` / `SetKind` のあと、
  レイヤーの `Weight` と先に作ったオプティマイザが新しいストレージを見る（tch-rs は
  これに依存している）。
- **(H14)** Orthogonal 初期化：`[3, 5]` で `Q·Qᵀ = I`、`[5, 3]` で `Qᵀ·Q = I`
  （`allclose` 1e-5）、結果の形 = `Dims`。
- **(H15)** 読み込み時の精度の更新：`kHalf` のファイルを読んだ `kFloat` のストアは
  正しい値の `kHalf` になる。
- **(H16)** パッチ前の `ato_set_momentum_group` は Adam で "unexpected optimizer" を
  投げ、パッチ後（`} else if`）は投げない。
- **(H17)** 学習対象の葉への `TInit.Apply` は `NoGradGuard` なしで失敗し（"a leaf
  Variable that requires grad is being used in an in-place operation"）、ありで成功する。
- **(H18)** `Freeze; Step` は値を変えず、例外も出ない（libtorch は grad が未定義の
  パラメータを飛ばす）。

**ローカルセッション、この順に（機械的）：**（手順1〜6はローカルセッション3で完了）
1. フォークのパッチ：`csrc/libtch/torch_api.cpp` の `ato_set_momentum_group`：
   `} if (auto sgd` → `} else if (auto sgd`。libtch を再ビルド。`tests/abi`、
   `tests/mock/run.sh`。
2. `src/TchSys.pas`：`PTorchOptimizer`、`TTorchLoadCallback`、`at_save_multi`、
   `at_load_callback_with_device`、`at_loadz_callback_with_device`、13個の `ato_*`
   （シグネチャは 4.6.4 に）。`src/Tch.pas`：`TTensor.CopyFrom`。
3. `src/TchNN.pas`。各部分が単独でコンパイルできるようこの順に：`TInit`（4.6.1）→
   save/load なしの `TVarPath`/`TVarStore`（4.6.2）→ save/load（4.6.3）→ `TOptimizer`
   （4.6.4）→ `TModule`、`TFuncModule`、`TSequential`（4.6.6）→ 5つのレイヤー（4.6.5）。
4. 4.6.7 の10グループによる `tests/nn/nn_test.pas`。出てきた順に H13〜H18 を確認し、
   結果を DESIGN.md の各 (Hn) の横に記録する。
5. mock：4.6.7 のスタブを `tests/mock/mock_tch.c` に足し、帳簿のチェックのために
   `tests/mock/nn_mock_test.pas`（または `mock_test.pas` の拡張）を書く。
6. DESIGN/HANDOFF（英語・日本語）を更新。その後、必要なら JIT（`TchJit`）と CUDA を
   設計セッションに戻す。

## クラウドへの引き継ぎ（2026-10-10、ローカルセッション2の終了時点）— 上のクラウドセッション4で回答済み

**設計のみ。** コミットするコード（ユニット、生成器、テスト）は書かないこと。
論点を決めるための小さな使い捨ての計測はよい（CLAUDE.md）。実装はローカル
セッションに戻す。本物の libtorch がないと確認できないことは、ローカル向けの
新しい仮説（H13 以降）として印を付ける。クラウドのコンテナには FPC はあるが
libtorch はない（`tests/mock` の mock `libtch.so` は使える）。

マイルストーン1は完了（下の「ローカルセッション2」）。次は DESIGN 4.6
（オプティマイザ、VarStore/nn）。4.6 で全体の形は決まっているが、次の点は
機械的に実装できるほどには決まっていない：

1. **初期化（`TInit.Make`）。** tch-rs 4227b89b の `nn/init.rs` に沿った正確な式：
   `Dims` からの fan-in/fan-out（どの次元か、畳み込みのカーネル）、`KaimingUniform`
   のゲインと範囲（tch-rs の `DEFAULT_KAIMING_UNIFORM`）、`KaimingNormal`、
   `Orthogonal`（どの生成 op を使うか：`linalg_qr`？符号の補正は？）、`Make` を
   `NoGradGuard` の下で実行するか。それぞれが呼ぶ生成 op（名前は
   `src/TchTensorGenerated_intf.inc` のとおり）。
2. **`TVarStore` の内部。** 名前付き変数のコンテナ（`Variables`/`TrainableVariables`
   とオプティマイザの遅延追加には順序が効く）、変数ごとの trainable フラグとグループ、
   名前の検証（tch-rs は名前の中の `.` を拒否）、同名で `Add` したときの動作、
   `Freeze`/`Unfreeze`/`SetDevice`/`SetKind`/`CopyFrom` が既存のハンドルに何をするか
   （その場で？no-grad の下で？）。等価性とコンテナの論点：`Generics.Collections` か
   素の配列か。
3. **Save/Load。** C の入口：`at_save_multi(tensors, names, n, filename)`、
   `at_load_multi(tensors, names, n, filename)`（nil の配列を渡すと新しいテンソルが
   返る）、`at_load_multi_`（既存のテンソルにコピー）、コールバック形式の
   `at_load_callback[_with_device]` / `at_loadz_callback[_with_device]`
   （`void (*f)(void *data, char *name, tensor t)`）。tch-rs と同様に
   `Save`/`Load`/`LoadPartial` がどれを使うか決める。**手順4からの制約：** Pascal の
   例外を C++ のフレームを通して伝播させてはならないので、Pascal のコールバックは
   例外を出さない。エラーを記録し、C の呼び出しから戻った後で呼び出し側が raise する。
   コールバックの宣言（`cdecl`、`data` で Pascal のオブジェクトをどう渡すか）も設計に
   含める。名前の `.` ↔ `|` は tch-rs と同じ。
4. **オプティマイザ。** C のシグネチャ：`ato_sgd(lr, momentum, dampening,
   weight_decay, int nesterov)`、`ato_adam/ato_adamw(lr, beta1, beta2,
   weight_decay, eps, bool amsgrad)`、`ato_rms_prop(lr, alpha, eps,
   weight_decay, momentum, int centered)`、`ato_add_parameters(opt, t,
   size_t group)`、`ato_set_learning_rate[_group]`、`ato_set_momentum[_group]`、
   `ato_set_weight_decay[_group]`、`ato_zero_grad`、`ato_step`、`ato_free`
   （すべて `PROTECT` 付きなので毎回 `TchCheck`）。決めること：`PTorchOptimizer` 型、
   新しい trainable 変数の遅延追加の方法（tch-rs の `variables_in_optimizer`）、
   勾配クリッピングの実装（`ClipGradValue`/`ClipGradNorm` を Pascal 側で生成 op を
   使って書く：どの op か、no-grad の下か）、AdamW/RmsProp のデフォルト値（tch-rs のもの）。
5. **マイルストーン2のレイヤー。** `TLinear` 以外に何を入れるか（tch-rs でよく使われる
   順：`Conv2D`、`BatchNorm`、`Embedding`、`LayerNorm`、関数としての `Dropout`、
   `LSTM`/`GRU`？）。それぞれの設定 record、デフォルトの初期化（tch-rs のもの）、
   `Forward` が呼ぶ生成 op。`TLinear` の forward は `matmul` + bias か `linear` か。
6. **`TSequential` / `TFuncModule`。** `TObjectList` か
   `specialize TObjectList<TModule>` か。`AddFn` は素の関数ポインタか `of object` か。
   train フラグを子に渡すか（渡す：すべての子に `Forward(X, Train)`）。
7. **ユニット構成とテスト。** `TchNN`（と、必要なら `TchOptim`）のユニットと
   何をどこに置くか。手で確かめられる数値を使ったマイルストーン2の受け入れテスト
   （例：SGD の線形回帰が既知の重みに収束する、小さな問題での Adam、
   save → load の往復、`LoadPartial` が欠けた名前を返す）と、mock ライブラリで
   どこまで検証できるか。

いつもどおり最後に DESIGN/HANDOFF（英語・日本語）を更新すること。設計の前提に
してよいローカルの状態は、下の「ローカルセッション2」にあるものすべて。

## 現状（2026-10-10、クラウド設計セッション2回目の終了時点）

- 3つの層すべての設計を DESIGN.md に書きました。まだ何もビルドしていません。
- 基準：tch-rs `4227b89b72059b0651ff83a38637693574e0a2d6`、libtorch 2.13.0。
- 決定済み：
  - tch-rs の libtch をフォークする（C の関数名は維持し、`PROTECT` を強化し、
    `extern "C"` をガードで囲む）。libtch は共有ライブラリ `libtch.so` にする。
  - `TTensor` は参照カウント付きインターフェースを包む record にする。
  - libtch を呼ぶたびにエラーを確認し、`ETorchError`/`ETorchNativeError` を投げる。
    省略不可のテンソル引数は呼び出し前に必ず nil ハンドルをチェックする。
  - 生成する op はスネークケース（予約語は `&` でエスケープ）、手書きの API は
    キャメルケースにする。
  - 複数出力の op は `out` 引数にする。末尾の単純な引数には生成時にデフォルト値を付ける。
    `IntListOption` には `TOptIntList` を使う。
  - フォークした gen.ml に一覧ファイルを出力させ、Pascal の生成器がそれを読む。
  - ライセンス：tch-rs と同じ MIT OR Apache-2.0（リポジトリ直下に `LICENSE-MIT`、
    `LICENSE-APACHE`）。取り込んだ tch-rs のファイルの横には tch-rs 自身の
    ライセンスのコピーを置く。
  - OCaml：`gen/gen.ml` はフォークの一部としてソースでリポジトリに入る。それを
    実行するための OCaml のコンパイラと opam パッケージ（`yaml`、`base`、`stdio`、
    `dune`）はローカルのマシンに入れる。メンテナー用の道具で、新しい libtorch 向けに
    再生成するときだけ必要。tch-fpc のビルドには不要。
- セッション2では、4 章を tch-rs のソースと突き合わせてレビューし、4.6
  （nn / VarStore / オプティマイザ / JIT をクラスで、`TVarPath` は record で、
  `Forward(X, Train = False)` は1つに）と 4.7（勾配モード）を追加しました。
  FPC 3.2.2 の未検証の挙動は DESIGN.md で **(H1)**〜**(H11)** と印を付け、下に並べています。

## クラウドセッション3（2026-10-10）：引数名のルールを改訂

- **引数名とメンバーの衝突、改訂（H12）。** ローカルセッション1の `_` を足す
  ルールをやめ、`Tch.pas` に `{$modeswitch duplicatelocals}` を入れる。生成する
  引数名・`out` の名前はそのまま（`dim`、`indices`、`pow`）、`NumDims` は `Dim` に
  戻し、予約語は op 名と同じ `&` エスケープ（`&out`、`&end`、`&to`）。`result`
  （3 op）だけ `result_`。クラウドのコンテナの FPC 3.2.2 で実測：
  `tests/compiler/h12_duplicatelocals.pas` と `xfail_h12_*.pas` 3本。
  `tests/compiler/run.sh` 全体が通る。詳細とコンパイラのソースの確認は
  DESIGN_jp.md の 4.4。README（en/jp）も更新。
- 変えたコード：`src/Tch.pas`（スイッチ、`Dim`、仮の op は `dim`）、
  `tests/ownership/ownership_test.pas`（`V.Dim`）。ownership テストは libtorch が
  要るのでクラウドでは **再実行していない**。ローカルで一度走らせること
  （`Tch.pas` 自体はコンパイルできる）。
## クラウドセッション3の後半：手順8をクラウドで実装

設計を実測で確かめられたので、生成器は設計するだけでなく *作った*。コンテナに
FPC 3.2.2 を入れ、OCaml は apt から（`yaml` は入らなかった：opam のリポジトリに
プロキシ越しで届かないため、このセッションの scratchpad に置いた 150 行の代替
`Yaml` モジュールで gen.ml を動かした。コミットはしていない）。DESIGN_jp.md の
5 章に書いてあることは、すべてコミットしたコードが実際にしていること。

- **gen.ml** が `gen/ops.tsv` を書く（`gen.exe <yaml> <csrc/libtch> <ops.tsv>`。
  引数なしなら上流と同じ振る舞い）。再生成した `torch_api_generated.{h,cpp}` は
  コミット済みのものとバイト一致。`gen/ops.tsv` はコミット済み（2,657 op）。
- **gen/tchgen.pas**（Pascal 生成器）が `src/TchSysGenerated.pas`、
  `src/TchTensorGenerated_intf.inc`、`src/TchTensorGenerated_impl.inc` を生成
  （コミット済み）。`src/Tch.pas` はこれらを取り込み、`TKind` 全部（`kNone`、0..45）、
  `TLayout`、`TDevice`、`TScalar`、`TOptInt64`、`TOptDouble`、`TOptIntList`、入れ子の
  `TTensorArray`、生成した本体が使う補助関数、`ETorchNativeError.Detail` を持つ。
  仮の op はなくなった。全 op 入りの `Tch.pas` は 2.7 秒でコンパイルできる。
- **決定**（詳細は DESIGN_jp.md）：エラーメッセージは `Exception raised from` で
  分割（4.2）。`TKind` は 45 まで広げ、省略可能な dtype には `kNone`。`TOptKind` は
  なし（4.3）。フォークの autocast 関数はデバイスを取る API に修正、警告ハンドラーは
  c10 のハンドラーがスレッドローカルなので保留（4.2）。デフォルト引数のルールと
  その数（4.4）。結果が入力そのものの op には out 引数なし（4.4）。`FromArray` の
  オーバーロードは `Int32` なし（4.3）。
- **tests/mock**：モックの `libtch.so`（C、libtorch 不要）と、生成した op の形を
  すべて動かす `mock_test.pas`。45 項目が通る（`tests/mock/run.sh`）。
  `tests/compiler/run.sh` も引き続き通る。`tests/ownership/ownership_test.pas` は
  コンパイルできる（ここではリンクしていない。`ones` は `TDevice.Cpu` を取るようになった）。

## ローカルセッション2（2026-10-10）：下の手順1〜6完了

- **1.** autocast のパッチ入りで libtch を再ビルド。`tests/abi` は合格し、
  `[W` の警告行はもう出ない（`at_autocast_*` を呼ぶたびに出ていた非推奨 API の
  警告が消えた）。`tests/fpu/run.sh` はローカルセッション1と同じ結果。
- **2.** opam の本物の `yaml` で gen.exe をビルドし、tch-rs 4227b89b の
  `Declarations-v2.13.0.yaml`（そのファイルだけを repo の外に sparse clone）で
  実行：`ops.tsv` と `torch_api_generated.{h,cpp}` は**バイト単位で一致**。
  クラウドの代替 YAML パーサーはデフォルト値をすべて同じ型で読んでいた。
- **3.** tchgen：差分なし（2657 op、デフォルト引数あり 479、out 引数あり 149、
  渡したテンソルに書き込むもの 97）。
- **4.** `tests/ownership` は本物の libtorch で合格（10^6 回で RSS 一定、1.4 秒）。
  `tests/mock/run.sh` も合格。
- **5.** 新規 `tests/generated/generated_test.pas`、全件合格。期待値は手計算
  （Python は使っていない）。実測したこと：
  - `sum_dim_intlist`：`sum` では `NoIntList` も `IntList([])` も全次元で
    縮約する（0 次元、15）。PyTorch と同じ。
  - `pad(..., 'constant', NoDouble)` は 0 で埋める。`9.0` は `TOptDouble` に変換される。
  - 2 次元テンソルの `linalg_norm(2, NoIntList)` は**行列**の 2 ノルム
    （最大特異値、ここでは sqrt 54）で、ベクトルノルムではない。最初の期待値
    （sqrt 55）は私の誤りで、libtorch は PyTorch の `torch.linalg.norm` どおり。
    1 次元ならベクトルノルム。
  - `to_sparse(ltNone, ...)`（レイアウトが nullopt）は `ltSparse` と同じく sparse COO。
  - **エラーの分割を本物のメッセージで確認**：`Message` = "mat1 and mat2
    shapes cannot be multiplied (2x3 and 2x3)"、`Detail` は 2,217 文字で
    `Message` から始まり `Exception raised from` を含む。
  - 終了時 `TchLiveHandles = 0`。

- **6. 完了：マイルストーン1の手書き API**（`src/Tch.pas`）。テストは
  `tests/api/api_test.pas`（ビルド方法はファイル先頭）、全件合格：
  - `Numel`、`Device`、`ShallowClone`、`Copy`。`FromArray`（Single、Double、Int64、
    Byte、Boolean）、`FromInt32Array`、`FromBytes`。`To{Single,Double,Int64}Array`
    （先に変換）、`CopyData`（自分の kind のまま）。
  - 演算子：テンソル同士の `+ - * /`、単項 `-`、`** Double`、`Double`/`Int64` との
    `+ - * /`（左右両方）。`d - A` は `rsub_scalar`、`d / A` は `reciprocal * d`。
    Int64 テンソルに整数の指数 `-1` で `pow` すると失敗するため（実測、DESIGN 4.1 の表）。
  - 自動微分：`Backward(KeepGraph, CreateGraph)`、`RequiresGrad`、`ZeroGrad`。
    `grad`/`requires_grad_` は生成 op。grad モードとグローバル設定（4.7）：
    `SetGradEnabled`、`NoGradGuard`（代入しない呼び出しは効かないことをテスト済み）、
    `ManualSeed`、`Set/GetNumThreads`、`CudaIsAvailable`、`CudaDeviceCount`、
    `TDevice.CudaIfAvailable`。
  - CPU 上のファクトリのオーバーロード `zeros/ones/empty/rand/randn(ASize; AKind = kFloat)`。
    実測：`objfpc` では `overload` 指示子は不要。tchgen は `overload;` 付きのメンバーを
    意図したオーバーロードとして扱い、複数行の宣言をまとめて読むようにした（DESIGN 4.4）。
  - `KindElementSize`：46 種すべてについて libtorch と照合済み（DESIGN 4.3）。
  - `TTensor` のメソッドで `T` という名前のローカル変数を使うと生成 op の `t` と
    衝突する（コンパイルエラー、4.4 の落とし穴）。手書きのローカル変数は1文字の
    op 名を避ける。
  - `tests/mock/mock_tch.c` に新しい手書き external のスタブを追加。

次：クラウドセッション4で完了（このファイルの先頭）。続けて、そこに挙げたマイルストーン2のローカル実装。

ローカルセッションでやること（この順で。すべて機械的）：

1. **libtch を再ビルド**：`csrc/libtch/torch_api.cpp` に autocast のパッチ
   （`is_autocast_enabled(at::kCUDA)` / `set_autocast_enabled`）が入っているが、
   クラウドではコンパイルしていない。そのあと `tests/abi` と `tests/fpu` を前と同じく。
2. **本物のツールチェーンで `gen/ops.tsv` を再現**：
   `(cd gen && dune build ./gen.exe)` のあと
   `gen/_build/default/gen.exe <tch-rs>/third_party/pytorch/Declarations-v2.13.0.yaml csrc/libtch gen/ops.tsv`。
   `git diff` が空になるはず（ops.tsv と C のファイル）。デフォルト値の文字列が
   違ったら、代替の YAML パーサーがスカラーに別の型を付けていたということ：
   gen.ml の `default_text` を直し、tchgen を再実行して、本物の出力をコミットする。
3. **tchgen を実行**（`fpc -FUbuild/gen -obuild/gen/tchgen gen/tchgen.pas &&
   build/gen/tchgen gen/ops.tsv src`）。差分なしのはず。
4. **ownership テストを本物の libtorch で実行**（ビルド方法はファイル先頭）。
   それから `tests/mock/run.sh`（gcc と fpc だけで動く）。
5. **生成した op を本物の libtorch で試す最初のテスト**（新規、小さく）：
   `split`、`max_dim`、`sort_values`、`cat`、`add_scalar(1.5)`、
   `sum_dim_intlist(IntList([]))` と `NoIntList`、`pad(..., 'constant', NoDouble)`、
   `linalg_norm`（Scalar + IntListOption + デフォルト）、`LayoutOption` の op を1つ
   （`to_sparse`）、そして `Message` にはバックトレースがなく `Detail` にはあるエラー。
   tch-rs/PyTorch の結果と比べる。
6. その次にマイルストーン1の手書き API（DESIGN 6 章）：`FromArray` の
   オーバーロード、`ToDoubles`/`CopyData`、スカラーの演算子（`+ 1`、`* 2.5`）、
   `Zeros/Ones` の便利なオーバーロード（生成した名前をオーバーロードするのに
   `overload` が要るか確認）、自動微分。

## クラウドへの引き継ぎ（2026-10-10、ローカルセッション1の終了時点）

手順1〜7は完了し、仮説 H1〜H11 はすべて実測済み（結果は下の「ローカルの進捗」と、
DESIGN_jp.md の各 (Hn) の横）。手順8のための OCaml の環境はローカルに入っている。
ユーザーの判断で、手順8の設計はクラウドで行う。次のクラウドセッションへのお願い：

1. **生成器（手順8）を設計する。** ローカルの作業が機械的に進められる程度に：
   - gen.ml が出力する `ops.tsv` の正確な形式（列、エスケープ、デフォルト値・省略可能や
     リストの型・レシーバー・結果の形の表し方）。
   - `gen/tchgen.pas` の構成と、op の形（固定個数、可変個数、スカラー、戻り値なし）ごとに
     出力する Pascal の正確な形。`src/Tch.pas` の仮の op（`add`、`cat`、`max_dim`、
     `ones`）が、すでに動いている本体の見本になる。
   - 名前：引数名・結果名のルール（DESIGN_jp.md の 4.4。クラウドセッション3で改訂、
     上を参照）、`&` のエスケープ、
     手書きのメンバーと op 名の衝突チェック（「引数名と `TTensor` のメンバーの衝突」の
     tch-rs についてのメモを参照）。
2. **生成器に関わる未解決の論点を決める：** ネイティブのエラーメッセージの形
   （`Message` と `Detail`）、`TKind` の 27〜45、`TORCH_WARN` の扱い（`at_autocast_*` の
   修正か警告ハンドラー、または両方）、デフォルト引数の範囲、`FromArray` の
   `array of Int32` のオーバーロードをなくすこと（H2）。
3. 最後にいつもどおり DESIGN/HANDOFF（英語版と jp）を更新する。

設計の前提にしてよいローカルの状態：`src/TchSys.pas`、`src/Tch.pas`（最小限の
`TTensor`、`Dim`、`TchLiveHandles`）、`tests/` 以下のテスト。ビルド方法は各テストの
先頭と「ローカルの進捗」にある。

## ローカルの進捗（2026-10-10）

- **手順1 完了。** FPC 3.2.2、g++ 15.2.0、CMake 4.2.3（libtorch の CMake 設定を問題なく
  読める。「kineto not found」の警告は無害）、`libtorch/` に libtorch 2.13.0+cpu
  （cxx11 ABI）。OCaml は未導入（手順8で必要）。
- **手順2 完了。** `d81f48b` が無改変の取り込み、`a15806e` がパッチ
  （`git diff d81f48b a15806e` でパッチだけが見える）。ビルド：
  `cmake -S csrc/libtch -B build/libtch -DCMAKE_PREFIX_PATH=$PWD/libtorch
  -DCMAKE_BUILD_TYPE=Release && cmake --build build/libtch -j 8`（約30秒）。
  `atg_*` を 2657 個公開、`ldd -r` で未解決シンボルなし。gen.ml も直したので、
  `extern "C"` のガードは再生成しても残る。
- **手順3 完了。** `tests/c/smoke.c` が通る（ビルド方法はファイル先頭）。
  その過程で分かったこと：`torch_api.h` の C 側の分岐に `<stddef.h>`（`size_t`）と
  `<stdbool.h>`（C23 より前の `bool`）が必要だったので、パッチに追加した。
  エラーメッセージは libtorch の本文のあとに `Exception raised from ...` で始まる
  C++ の発生箇所・バックトレースが続く（未解決の論点を参照）。

- **手順4 完了。** `tests/abi/abi_test.pas` が通る（ビルド方法はファイル先頭。
  `build/abi_test nilarg` で nil 引数のケースを実行）。測った結果：
  - C99 の `bool` の戻り値は `Boolean` で宣言する。FPC は `%al` だけを見る
    （`testb %al,%al`）。SysV ABI が保証するのもそこだけ。**`LongBool` や ctypes の
    `cbool`（実体は `LongBool`）は使わない**：FPC が `%eax` 全体を見る
    （`orl %eax,%eax`）。今回は g++ が上位ビットを0にしていたので正しく読めたが、
    保証はない。`Boolean` の引数（`at_autocast_set_enabled`）も正しく渡る。
  - `c10::ScalarType` の 0〜26 は `TKind` と完全に一致（Float8 の 23〜26 も含む）。
    libtorch 2.13 には **27〜45** もある（UInt16/32/64、UInt1〜7、Int1〜7、
    Float8_e8m0fnu、Float4_e2m1fn_x2）。CPU で `atg_empty` がすべて作れて、
    `at_scalar_type` も一致する（未解決の論点を参照）。
  - `uint8_t x_null` を `Byte`、`int8_t` の layout を `ShortInt`（-1 = nullopt を含む）
    として渡して、意図どおりに動く（`atg_argmax`、`atg_to_sparse`）。
  - `external 'tch'` と `-Flbuild/libtch -k-rpath=$PWD/build/libtch` で、実行時に
    `libtch.so` が見つかる。libtorch は libtch の RUNPATH 経由で見つかる。
  - 省略不可の引数に nil のテンソルを渡す（`atg_add(@S, nil, A)`）と、FPC の
    SIGSEGV ハンドラーが C++ のフレームの中から捕まえられる `EAccessViolation` に
    変え、プロセスは動き続ける。回復できるように見えるが安全ではない（C++ の
    巻き戻しが起きず、libtorch の状態は不明）。呼び出し前の nil ハンドルのチェックは
    やはり必要。
  - libtorch は `TORCH_WARN` のメッセージを直接 stderr に書く（例：`at_autocast_*`
    を呼ぶたびに非推奨 API の警告、量子化型や ComplexHalf の作成時）。
    未解決の論点を参照。

- **手順5 完了。** `tests/fpu/fpu_test.pas` と `tests/fpu/run.sh`（モードごとに別プロセス、
  タイムアウト30秒）。FPC の既定は MXCSR=$1900、x87CW=$1372。
  `SetExceptionMask(all)` のあとは $1F80/$137F。
  - マスクなし・4要素：C++ のフレームの中から `EZeroDivide` が投げられる。
  - マスクなし・10^7 要素：OpenMP のワーカーで未処理の例外になり、そのあと
    **固まる**（メインスレッドの Pascal の状態も壊れる）。
  - 先にマスク：どちらの大きさでも 1/0 は +Inf。
  - マスクせずにプールを作り、あとでマスク：やはり固まる。マスクは `Tch` の
    `initialization` で設定すべきことの確認。
  - **(H4) 解決：** マスクのあとに起動した `TThread` もマスクされている。その中の
    小さな op も並列の op も Inf を返す。
  - **(H5) 解決：** 整数の `EDivByZero` を捕まえたあともマスクは残る。
  - DESIGN_jp.md の 4.2 もこれに合わせて更新した。

- **手順6 完了。** 最初のコード：`src/TchSys.pas`（手書きの external 宣言と、テストに
  必要な少数の `atg_*` の仮宣言）と `src/Tch.pas`（`TTensor`/`TTensorHandle`、
  `TchCheck`、nil 引数のチェック、`initialization` での FPU マスク、
  `TchLiveHandles` カウンター。生成器が出す形で手書きした仮の op：`add`、`mul`、
  `cat`、`max_dim`、`ones`）。テストは `tests/ownership/ownership_test.pas` で、全部通る。
  - `B := A; A := Default(TTensor)` のあとも B は生きている。`A := A + B` も正しい。
  - `D := (A + B) * C` を 10^6 回：ハンドル数も RSS も一定（全体で約1.5秒）。
  - **(H1) 解決：** 一時値は文の終わりではなく、枠が再利用されるかルーチンを
    抜けるまで生きている。
  - **(H6) 解決：** `cat([A, B], 0)` も一時値の `cat` も正しく、リークも二重解放もない。
  - **(H8) 解決：** レシーバーを `out` に渡すと `ETorchError`。`out` に渡した変数の
    以前の値は解放される。
  - 新しく見つかった問題（未解決の論点を参照）：生成する引数名が `TTensor` の
    メンバーと衝突する（`dim` と `Dim`）。仮の op はクラウドセッション3（H12）まで
    `dim_` にしていた。

- **手順7 完了。** `tests/compiler/run.sh`（h*.pas はコンパイルできて動くこと、
  xfail_*.pas は拒否されること、それに生成した大きな record）。すべて想定どおり。
  詳細は DESIGN_jp.md の各仮説の横に書いた。
  - **(H2)** `[1.0, 2.0]` は `Single` を選ぶ。`Int32` と `Int64` の両方のオーバーロードが
    あると `[1, 2]` が曖昧になる → `Int32` のオーバーロードは置かない。
  - **(H3)** スカラーの演算子は意図どおりに解決される。`**` と単項の `-` も使える。
  - **(H7)** エスケープした名前はすべてコンパイルでき、呼べる。
  - **(H9)** オーバーライドでもデフォルト値を繰り返す（でないと `Derived.Forward(X)` が
    コンパイルできない）。
  - **(H10)** コンパイルできる。コピーすると `Items` は共有される（コピーオンライトなし）。
  - **(H11)** ローカル変数のガードはルーチンの終わりで解放される。戻り値を捨てた
    `NoGradGuard;` はすぐ解放される（落とし穴）。
  - 2,657 個のメソッドを `{$I}` で取り込んだ record（管理型のフィールドあり）：
    約1秒でコンパイルできる（-O2 で 1.6 秒）。`default` のインデックス付きプロパティで
    `T[5][2]` と書ける。

- **OCaml の環境を用意（手順8の前提）。** apt の `ocaml` 5.4.0 と `opam` 2.5.0
  （Ubuntu に `yaml` のパッケージがないので opam を使う）。
  `opam init --bare --no-setup`（シェルの設定ファイルには触れない）、`ocaml-system` を
  使うスイッチ `tch-fpc`、`opam install dune base stdio yaml`。ビルドの前に
  `eval $(opam env --switch=tch-fpc)` を実行し、`cd gen && dune build ./gen.exe` で
  警告なしにビルドできる。4227b89b の tch-rs のチェックアウトで実行すると
  （`third_party/pytorch/Declarations-v2.13.0.yaml` を読み、上流のパスに書き出す）、
  パッチ済みの gen.exe は `csrc/libtch/torch_api_generated.{h,cpp}` をバイト単位で
  再現する（2657 関数、0.5 秒）。

## 次の作業（ローカル実装）

1. **ツールの確認。** FPC 3.2.2、g++、CMake を用意し、libtorch 2.13.0 の CPU 版
   （cxx11 ABI）を `libtorch/` に展開する（`.gitignore` 済み）。
2. **libtch の取り込み。** 上記コミットの tch-rs から `csrc/libtch/` と `gen/` に
   コピーし、LICENSE-MIT / LICENSE-APACHE を追加する。まず無改変のコピーを
   コミットし（メッセージに取り込み元のファイル名を書く）、2つ目のコミットで
   こちらのパッチを当てる：
   - ストリーム・Python・画像のコードを削除する。
   - `tchf_free` を追加する。
   - `PROTECT` に `catch (...)` を追加する。
   - `torch_api_generated.h` の `extern "C"` を `#ifdef __cplusplus` で囲む。

   CMake で `libtch.so` をビルドする。YAML
   （`third_party/pytorch/Declarations-v2.13.0.yaml`）はそのコミットの tch-rs
   リポジトリにありますが、浅い／部分的なクローンには含まれないことがあります。
   取得するのは再生成するときだけでよいです。
3. **C での動作確認**（Python ではなく小さな C プログラムで）：テンソルを作り、
   `atg_add` を呼び、表示する。わざとエラーを起こし、`get_and_reset_last_err` で
   読めることを確かめる。生成ヘッダーを include するには手順2の `extern "C"` の
   ガードが必要。
4. **Pascal での ABI 確認**（推測せず、実際に測る）：
   - `bool` の戻り値（`at_autocast_is_enabled` など）が `Boolean` として正しく読めるか。
   - `c10::ScalarType` の数値が `TKind` と一致するか。Float8 の 23〜26 も含む
     （型ごとのテンソルについて `at_scalar_type` を表示する）。
   - `uint8_t x_null` の省略フラグを `Byte` として、`int8_t` を `ShortInt` として渡せるか。
   - リンク：`external 'tch'` と rpath で、実行時に `libtch.so` と libtorch が見つかるか。
   - 省略不可の引数に `nullptr` のテンソルを渡すと本当にセグメンテーション違反になるか
     （nil ハンドルのチェックが必要なことの確認）。
5. **FPU マスクのテスト。**
   - `SetExceptionMask` なしで、CPU テンソルで `1.0 / 0` を計算すると FPC の
     プログラムが落ちるか。`Tch` の initialization での対処で直ることを確かめる。
   - **(H4)** メインスレッドで `SetExceptionMask` したあとに起動した `TThread` は
     そのマスクを引き継ぐか、FPC の既定に戻るか。全スレッドで
     `TchMaskFpuExceptions` を呼ぶ必要があるかがこれで決まる。
   - **(H5)** Pascal コードで `EZeroDivide` を発生させて捕まえ、そのあと NaN を出す
     テンソル演算を実行する。RTL の SIGFPE 処理のあともマスクは残っているか。
6. **所有権のテスト。** `(A + B) * C` を 10^6 回ループして RSS（常駐メモリ）が増えないことを
   確認する。`B := A` のあと `A := Default(TTensor)` としても B が生きていることを確認する。
   - **(H1)** `TTensorHandle.Destroy` に計測を入れ、`(A + B) * C` の一時値が
     いつ解放されるか調べる：文の終わりか、ループ1周の終わりか、ルーチンの終わりか。
   - **(H6)** `TTensor` のオープン配列コンストラクタを使った `TTensor.cat([A, B], 0)`：
     リークも二重解放もないこと。
   - **(H8)** `out` 引数の意味論：`T.max_dim(1, False, T, I)` がクラッシュではなく
     `ETorchError` になる（レシーバーが入口で解放される）こと。また、以前の値を持つ
     `V` を `out` に渡すと古いハンドルが解放されること。
7. **コンパイラが受け付けるかのテスト**（生成器ができる前に、小さなプログラムで）：
   - **(H2)** `array of Single` と `array of Double` のオーバーロードがあるとき、
     `FromArray([1.0, 2.0])` が曖昧にならずにコンパイルできるか。`Int32`/`Int64` での
     `[1, 2]` も同様。だめなら `FromSingles`/`FromDoubles`/... にする。
   - **(H3)** 演算子オーバーロード `+(TTensor, Double)` と `+(TTensor, Int64)` が
     共存でき、`T + 1`、`T + 1.5`、`2 * T` がすべて解決されるか。record で `**` を
     オーバーロードできるか。単項の `-` も。
   - **(H7)** `&div`、`&var`、`&to`、`&set`、`&repeat` という名前の record メソッドと、
     修飾子 `absolute`、`alias`、`index`（`&` あり・なしの両方）がコンパイルでき、
     `t.&div(u)` のように呼べるか。
   - **(H9)** 仮想抽象メソッド `Forward(const X: TTensor; Train: Boolean = False)` で、
     オーバーライドでもデフォルト値を繰り返したとき、基底型と派生型の両方から
     `Model.Forward(X)` と呼べるか。
   - **(H10)** `TIValue = record ... Items: array of TIValue; end;` がコンパイルできるか。
   - **(H11)** `NoGradGuard` を代入した `IInterface` のローカル変数が、ルーチンの終わりで
     （それより早くではなく）解放されるか。
   - `{$I}` で record 宣言の中に約 2,650 個のメソッドを取り込んでも、妥当な時間で
     コンパイルできるか。`T[i]` の糖衣が欲しければ、`{$modeswitch advancedrecords}` の
     record でプロパティが使えるか。
   - **(H12、クラウドセッション3で解決)** `{$modeswitch duplicatelocals}` で、
     `objfpc` のままメソッドの引数にメンバーと同じ名前を使える。引数名 `&out` も
     コンパイルできる。関数の引数名 `result` と、メンバーと同名のローカル変数は
     引き続き拒否される。
8. **生成器。クラウドセッション3で完了**（このファイルの先頭を参照）：gen.ml が
   `ops.tsv` を書き、`gen/tchgen.pas` が `TchSysGenerated.pas` と `.inc` を書き、
   全体がコンパイルでき、`tests/mock` で生成層が動く。ローカルでは本物の `yaml`
   ライブラリで `ops.tsv` を再現し、ownership テストを走らせ、生成した op を本物の
   libtorch で試す最初のテストを書く。

## 未解決の論点

- **ネイティブのエラーメッセージの形：決定済み**（クラウドセッション3）。`Message` は
  `#10'Exception raised from '` より前の本文、`Detail` は全文（DESIGN_jp.md の 4.2。
  `ETorchNativeError.Create` に実装済み）。ローカルセッション2で
  本物の libtorch のメッセージで確認済み。
- **26 を超える `TKind`：決定済み**（クラウドセッション3）。2.13 の 46 個全部に
  広げ、省略可能な dtype 用に `kNone = -1` を足した（DESIGN_jp.md の 4.3）。
  要素サイズはローカルセッション2で解決：`FromBytes`/`CopyData` はすべての kind を
  扱い、サイズは libtorch と照合済み（DESIGN_jp.md の 4.3）。
- **libtorch の警告：決定済み**（クラウドセッション3）。autocast の2関数のフォーク
  パッチだけ（ローカルセッション2でコンパイル・テスト済み）。c10 の警告ハンドラーは
  スレッドローカルなので、Pascal のコールバックは必要になるまで保留
  （DESIGN_jp.md の 4.2）。
- **引数名と `TTensor` のメンバーの衝突：決定後に改訂**（2026-10-10、ユーザー判断）。
  最初の決定（ローカルセッション1）：重ならなくなるまで `_` を足し、`Dim` → `NumDims`。
  クラウドセッション3で改訂（H12）：`Tch.pas` の `{$modeswitch duplicatelocals}` で
  衝突そのものがなくなり、名前はそのまま、`Dim` に戻し、予約語は `&`、`result` →
  `result_`。ルール、実測、コンパイラのソースの確認は DESIGN_jp.md の 4.4。
  tch-rs でこれが要らなかった理由：Rust では引数はただのローカル変数で、メソッドは
  `self.dim()` や `Tensor::dim` の形でしか呼べないので、`fn dim(&self)` と `dim: i64` を
  持つ約250の op が共存できる（`duplicatelocals` は `{$mode delphi}` のうち、この点で
  Rust と同じ振る舞いをする部分）。
  tch-rs が *対処している* のは op 名の衝突で、手順8ではこちらの名前に対して同じ
  チェックが必要：gen.ml の `replace_map`（Rust の予約語の `where`/`unsafe`、手書きの
  メソッドと重なる `view`、`to_device`、`t` → `tr`）と `prefixed_functions`（素の名前を
  手書き版に譲る `add`、`mul`、`div`、`sub` などに `g_` を付ける）。これらは Rust の
  ラッパーの名前を変えるだけで、生成器が読む `atg_*` の名前には影響しない。README にも記載。
- **複数出力の op**：`out` 引数（決定済み。149 op）。結果が渡したテンソルそのものの
  97 op には out 引数なし（クラウドセッション3、DESIGN_jp.md の 4.4）。まだ未決：
  実際にコードを書いてから、よく使う op（`max_dim`、`sort`、`topk`、`lstm`）に
  手書きの結果用 record を足す価値があるか。(H8) が実際に問題になるなら `var`。（その後
  H8 は解決：`out` のまま、DESIGN_jp.md の 4.4）
- **デフォルト引数：決定済み**（クラウドセッション3、DESIGN_jp.md の 4.4）：479 op に
  デフォルトが付く。out 引数のある op には付かない（107 op には付いたはず）。
  ローカルセッション2：`zeros`、`ones`、`empty`、`rand`、`randn` のオーバーロードを
  追加。`objfpc` では `overload` 指示子は不要（実測）だが、tchgen は意図した
  オーバーロードの目印に `overload;` を使う（DESIGN_jp.md の 4.4）。未決：out 引数の op に `topk(k)` 型のデフォルト。
- **実数リテラルの `FromArray`：決定**（クラウドセッション5、DESIGN 4.3 の H2 追記）。
  要素型は先頭の要素で決まり、実数リテラルが `Single` になるのは正確に表せるときだけ
  なので、`[0.9, …]` は曖昧で `[1.0, 0.1]` は `Single` に丸められていた。`Single` の
  オーバーロードを外し、他は自然な既定値の `AKind` を取り（`Double` には `kFloat`）、
  `Single` のバッファは `FromSingleArray` で。ローカルセッション4で実装済み。
- **等価性とコンテナ：決定**（クラウドセッション4）。`TTensor` の `=` は
  オーバーロードしないまま。`TchNN` に必要なのは追加のみの `array of TVarEntry`、
  `TDictionary<String, Integer>` の名前の索引、`TObjectList<TModule>` だけで、
  すべて 3.2.2 で計測済み（DESIGN_jp.md 4.6.2、4.6.6）。必要になれば
  `TList<TTensor>` も動く（バイト比較 = ハンドルの同一性）。
- **Train フラグ：決定**（クラウドセッション4）。`Forward(X, Train)` のまま。
  `TSequential` が `Train` を全ての子に渡し、ユーザーの `TModule` は明示的に渡す
  （DESIGN_jp.md 4.6.6）。`Training` プロパティは作らない。
- **`TIValue` の表現。** タグ付き record：決定済みで、H10 でコンパイルできることを確認
  （手順7）。コピーすると `Items` を共有するので、変更しないものとして扱う。
- **VarStore のスレッドセーフ性。** スレッドセーフでないと明記している。データ読み込み用の
  スレッドが必要になったら `TCriticalSection` を足す。
- **ストリーム／画像。** 後で必要になったら：tch-rs の Rust 実装のストリーム関数の代わりに、
  Pascal から C の関数ポインタをまとめた構造体を渡す形にする（`TStream` を包む）。
  画像は stb ではなく Pascal 側（FPImage）で処理できる。
- **Windows / macOS。** `cdecl` と `tchf_free` 以外はまだ設計していない。Windows では
  さらに `tch.dll` からのシンボルのエクスポートが必要（`--export-all-symbols` か
  `.def` ファイル）。
- **ROCm（保留。まず CPU）— ローカルセッション8で実施**（DESIGN_jp.md の 4.8「結果」。
  以下は当初の計画）。手順2〜7は CPU 版 libtorch で進める。手元の GPU は
  RX 9070（Navi 48、gfx1201）と内蔵の Raphael で、システムに ROCm は入っていない。
  libtorch 2.13.0 の ROCm 版は `+rocm7.1` のみ（約5.8GB、2026-10-10 確認）。
  未測定の見込み：ROCm 版は HIP を CUDA として見せる（`cuda` デバイス、
  `torch::cuda::is_available`）ので、C API・`TDevice`・`CudaIsAvailable` は変更不要。
  `libtorch-rocm/` として追加するときに確認すること：`torch_hip` を
  `-Wl,--no-as-needed` でリンクする（libtch は直接参照しない）、zip に gfx1201 の
  カーネルが入っているか、内蔵 GPU の列挙（`HIP_VISIBLE_DEVICES`）、同梱の依存だけで
  システムの ROCm なしに動くか。DESIGN.md の1章は `libtorch_cuda.so` しか書いていない。
- **リリースの中身。** 生成ファイル（`ops.tsv`、`torch_api_generated.*`、
  `TchSysGenerated.pas`、`.inc`）はコミットされるので、どのタグのソースアーカイブも
  OCaml なしでビルドできる。未決：リリースに libtorch のバージョン・プラットフォーム別の
  ビルド済み `libtch.so`/`tch.dll` も添付するか、利用者が常に CMake でビルドするか。
  libtorch 本体は同梱しない。
- **公開。** ライセンスは決定済み（上記）。リポジトリはユーザーが公開を決めるまで
  非公開のまま。
