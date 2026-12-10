#!/usr/bin/env bash
# ITa of T24 (written by the harness owner; agents run it, they do not change it).
# Builds src/qlora_verify.pas against src/, and the filter as it was before
# T24 (src/ of commit 1a3fff7, from git) into a separate unit directory.
# Runs, each from a fresh directory outside the project, on
# tests/ita/T24/files (two programs that free everything, six that leak in
# four dialects, a leak with a wrong output, a leak with exit code 3, a
# pitfall sample, an Oxygene program):
#   the old filter, and the new one without --leak-check (must be identical);
#   the new one with --leak-check on the directory, and on ok-objfpc.pas and
#   exc-objfpc.pas alone (exit 0); --help; --leak-check twice;
# then the T19 ITa (the rehearsal model) and the T20 ITa with the same src/.
# tests/ita/T24/check.bb gives cases 001-008. Writes
#   work/ita/T24/summary.tsv: case, OK|NG, value, limit, note
# (OK when value <= limit), then the exit codes and the count of stderr
# lines other than the GPU warnings. Takes a few minutes.
# Usage: QLORA_MODEL=<absolute path of the rehearsal GGUF> tests/ita/T24-run.sh
# T24_RESULTS and T24_UNITS are for the harness owner's own check; agents
# leave them unset.
set -euo pipefail
P=$(cd "$(dirname "$0")/../.." && pwd)
M=${QLORA_MODEL:?set QLORA_MODEL to the rehearsal GGUF (absolute path)}
root=$(cd "$P/../.." && pwd)
export HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1
ids="001 002 003 004 005 006 007 008"
BASE=1a3fff7
F=$P/tests/ita/T24/files
R=${T24_RESULTS:-$P/work/ita/T24}
U=${T24_UNITS:-$P/work/bin/T24}
mkdir -p "$R" "$U/new" "$U/old/src"
rm -rf "$R/summary.tsv" "$R/ours.tsv" "$R/errors.txt" "$R/errors-other.txt" "$R/t19" "$R/t20" \
  "$R"/base.tsv "$R"/new.tsv "$R"/leak.tsv "$R"/leakok.tsv "$R"/help.txt "$R"/twice.tsv
# the old filter: its src/ from git, built from that copy (FPC takes units
# next to the main source first)
for f in $(git -C "$P" ls-tree --name-only "$BASE" -- src/ | sed 's|^.*/||'); do
  git -C "$P" show "$BASE:samples/qwen-lora/src/$f" > "$U/old/src/$f"
done
if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- -Fu"$U/old/src" -Fu"$root/src" -FU"$U/old" \
     "$U/old/src/qlora_verify.pas" -o"$U/old/qlora_verify" > "$R/build-old.log" 2>&1; then
  echo "build of the old filter failed: $R/build-old.log" >&2
  exit 1
fi
if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- -Fu"$P/src" -Fu"$root/src" -FU"$U/new" \
     "$P/src/qlora_verify.pas" -o"$U/new/qlora_verify" > "$R/build-new.log" 2>&1; then
  echo "build failed: $R/build-new.log" >&2
  exit 1
fi
: > "$R/errors.txt"
codes=""
run() {  # run OUTFILE BINARY ARGS... ; prints the exit code
  local out=$1 bin=$2 w rc=0
  shift 2
  w=$(mktemp -d)
  (cd "$w" && "$bin" "$@") > "$out" 2>> "$R/errors.txt" || rc=$?
  rm -rf "$w"
  echo "$rc"
}
rc=$(run "$R/base.tsv" "$U/old/qlora_verify" "$F"); codes="$codes old $rc"
rc=$(run "$R/new.tsv" "$U/new/qlora_verify" "$F"); plain=$rc; codes="$codes plaindir $rc"
rc=$(run "$R/leak.tsv" "$U/new/qlora_verify" --leak-check "$F"); leakdir=$rc; codes="$codes leakdir $rc"
rc=$(run "$R/leakok.tsv" "$U/new/qlora_verify" "$F/ok-objfpc.pas" --leak-check "$F/exc-objfpc.pas"); leakok=$rc
codes="$codes leakok $rc"
rc=$(run "$R/help.txt" "$U/new/qlora_verify" --help); codes="$codes help $rc"
rc=$(run "$R/twice.tsv" "$U/new/qlora_verify" --leak-check --leak-check "$F"); twice=$rc; codes="$codes twice $rc"
rc=0
env T19_RESULTS="$R/t19" T19_UNITS="$R/t19-units" QLORA_MODEL="$M" \
  bash "$P/tests/ita/T19-run.sh" > "$R/t19-run.txt" 2>> "$R/errors.txt" || rc=$?
codes="$codes t19 $rc"
rc=0
env T20_RESULTS="$R/t20" T20_UNITS="$R/t20-units" \
  bash "$P/tests/ita/T20-run.sh" > "$R/t20-run.txt" 2>> "$R/errors.txt" || rc=$?
codes="$codes t20 $rc"
rc=0
bb "$P/tests/ita/T24/check.bb" "$P/tests/ita/T24/expected.tsv" "$R/base.tsv" "$R/new.tsv" "$R/leak.tsv" \
  "leakdir $leakdir leakok $leakok plaindir $plain" "$R/help.txt" "$twice" \
  "$R/t19/summary.tsv" "$R/t20/summary.tsv" "$HOME" > "$R/ours.tsv" 2>> "$R/errors.txt" || rc=$?
codes="$codes check $rc"
grep -v -e 'agent.cpp' -e '^(null): No such file or directory$' "$R/errors.txt" > "$R/errors-other.txt" || true
for id in $ids; do
  line=$(awk -F'\t' -v id="ITa-T24-$id" '$1 == id' "$R/ours.tsv")
  if [ -z "$line" ]; then
    printf 'ITa-T24-%s\tNG\t-\t-\tno output from the driver\n' "$id" >> "$R/summary.tsv"
    continue
  fi
  printf '%s\n' "$line" | awk -F'\t' -v OFS='\t' '{ r = ($2 + 0 <= $3 + 0) ? "OK" : "NG"; print $1, r, $2, $3, $4 }' >> "$R/summary.tsv"
done
printf 'driver\texit codes:%s; %s other stderr lines (%s)\n' \
  "$codes" "$(wc -l < "$R/errors-other.txt")" "$R/errors-other.txt" >> "$R/summary.tsv"
cat "$R/summary.tsv"
