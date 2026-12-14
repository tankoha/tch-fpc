# samples/qwen-lora

英語版が正本です: [README.md](README.md)。

`qwen35` の GGUF モデル（ローカルの Qwen3.8 27B。予行は Qwen3.5 0.8B）を、GGUF
の詰め込まれた重みの上で LoRA により 2 枚の Radeon で微調整し、5 つの方言の
Pascal をよりよく書かせる tch-fpc のサンプル。設計は tch-fpc の
`docs/DESIGN.md` 8 章（テーマ B）。

## データ作業は別のリポジトリ

2026-12-14（DESIGN 8.21、手順 S5）から、データ作業は
**[pascal-dialects-sft](https://github.com/tankoha/pascal-dialects-sft)** にある：
生成ドライバ（`gen/gen.bb`）、データ仕様、検証器（`DialectVerify`、
`qlora_verify`）、データセットの構築（`DatasetFilter`、`DatasetCli`、
`qlora_dataset`）、評価タスクと評価器（`eval/`、`EvalCli`、`EvalReport`、
`qlora_eval`）、データセット（`data/qwen/dataset-v1`、`-v1.1`、`-v1.2`）。
tch-fpc のコミット `9486080` までの履歴はこのリポジトリに残る。

このサンプルのスクリプトは [`pdsft.sh`](pdsft.sh) を source してそれらを見つける。
`PDSFT`（既定は tch-fpc の隣の `pascal-dialects-sft`）、`QLORA_VERIFY`、
`QLORA_EVAL`、`QLORA_DATASET`（あちらで `./build.sh` が `work/bin/` に作る）、
`EVAL_DIR`、`EVAL_TASKS` を設定する。

## ここにあるもの

| パス | 内容 |
|---|---|
| `src/` | `GgufFile`、`GgufQuant*`、`GgufWriter`、`GgufMerge`、`QwenTokenizer`、`QwenChat`、`QwenBlocks`、`QwenModel`、`DeltaRule`、`PackedLinear`、`Lora*`、`Recompute`、`TrainData`、`TrainStep`、`Checkpoint`、CLI のユニット、プログラム `qlora_train`、`qlora_merge`、`qlora_export`、`qlora_logprobs`、`qlora_inspect`、`qlora_tokenize` |
| `tests/` | それらの UT（`tests/ut`、fpcunit）と ITa（`tests/ita`） |
| `docs/` | 外部設計と詳細設計、システムフローとプログラムフロー（T01–T05、T07–T18、T21、T23、T28） |
| `tasks/` | これまでの Hermes のタスクファイル（履歴。T06、T19、T20、T22、T24、T25 は今は pascal-dialects-sft にあるユニットのもの） |
| `test-results/`、`docs/defects.md` | UT と ITa の結果、欠陥 |
| `work/` | 実行、モデル、チェックポイント（git の対象外） |

## 学習の前に：トークナイザ検査（T28）

pascal-dialects-sft のデータセットは、どのモデルのトークナイザとも照合されていない。
学習の前に、学習するモデルで動かした同梱の `llama-server` の `/tokenize` と比べる：

```sh
# 学習する GGUF で llama-server を PORT で動かしておく（CPU で足りる）
bb tests/ita/T28/make-ref.bb PORT "$PDSFT/data/qwen/dataset-v1.2/train.jsonl" ref-train.jsonl
bb tests/ita/T28/make-ref.bb PORT "$PDSFT/data/qwen/dataset-v1.2/valid.jsonl" ref-valid.jsonl
cat ref-train.jsonl ref-valid.jsonl > ref.jsonl
work/bin/qlora_tokenize --check ref.jsonl MODEL.gguf train.jsonl valid.jsonl
```

終了コード 0：全レコードのプロンプトと回答が `/tokenize` と同じに符号化される。
1：ファイル、レコード、食い違う部分を 1 行ずつ出す。
設計は `docs/external-design/T28-external.md`。

## ビルドとテスト

プログラム：`fpc -Mobjfpc -Sh -O2 -Fusrc -Fu../../src -FU<units> src/<program>.pas`
（libtorch は `build/libtch` または `build/libtch-rocm`、work のスクリプトを参照）。
カバレッジ付きの UT：`bash .sdlc/ut-coverage.sh`。ITa：
`QLORA_MODEL=<予行の GGUF> tests/ita/TNN-run.sh`。エージェントの規則：
[AGENTS.md](AGENTS.md)。
