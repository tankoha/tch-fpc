# shellcheck shell=bash
# Where the data tools live since the split (DESIGN 8.21, S5): source this
# file from a training or evaluation script of this sample.
#   . <tch-fpc>/samples/qwen-lora/pdsft.sh
# The verifier, the data set builder and the evaluator (qlora_verify,
# qlora_dataset, qlora_eval), the evaluation tasks (eval/) and the data sets
# are in the repository pascal-dialects-sft, built there by ./build.sh into
# work/bin/. Override PDSFT when it is not next to tch-fpc.
# Exports PDSFT, QLORA_VERIFY, QLORA_EVAL, QLORA_DATASET, EVAL_DIR, EVAL_TASKS;
# returns 1 (and says what to do) when a binary or the task file is missing.
# No set -euo pipefail here: a sourced file must not change the caller's options
# (work/m5/eval/after.sh runs without -e on purpose).
PDSFT=${PDSFT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/pascal-dialects-sft}
QLORA_VERIFY=$PDSFT/work/bin/qlora_verify
QLORA_EVAL=$PDSFT/work/bin/qlora_eval
QLORA_DATASET=$PDSFT/work/bin/qlora_dataset
EVAL_DIR=$PDSFT/eval
EVAL_TASKS=$EVAL_DIR/tasks.jsonl
export PDSFT QLORA_VERIFY QLORA_EVAL QLORA_DATASET EVAL_DIR EVAL_TASKS
for f in "$QLORA_VERIFY" "$QLORA_EVAL" "$QLORA_DATASET"; do
  if [ ! -x "$f" ]; then
    echo "pdsft.sh: no $f; build it with $PDSFT/build.sh (or set PDSFT)" >&2
    return 1 2>/dev/null || exit 1
  fi
done
if [ ! -f "$EVAL_TASKS" ]; then
  echo "pdsft.sh: no $EVAL_TASKS (set PDSFT to the pascal-dialects-sft checkout)" >&2
  return 1 2>/dev/null || exit 1
fi
