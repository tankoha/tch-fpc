#!/usr/bin/env bash
# ITa of T25 (written by the harness owner; agents run it, they do not change it).
# Builds src/qlora_verify.pas against src/, and the filter as it was before
# T25 (src/ of commit 112f3ad, from git) into a separate unit directory.
# Then, each verifier run from a fresh directory outside the project:
#   the precondition: the host's .NET runtime patch above the flatpak's;
#   the T22 ITa (Oxygene files, T19 ITa) with this src/;
#   the 159 Oxygene answers of M5 (work/m5/eval/, written out by
#   tests/ita/T25/m5files.bb) with --dialect oxygene;
#   the T24 ITa files with the old and the new filter, without and with
#   --leak-check;
#   the T20 ITa with this src/.
# tests/ita/T25/check.bb gives cases 001-007. Writes
#   work/ita/T25/summary.tsv: case, OK|NG, value, limit, note
# (OK when value <= limit), then the exit codes and the count of stderr
# lines other than the GPU warnings. Takes about 20 minutes.
# Usage: QLORA_MODEL=<absolute path of the rehearsal GGUF> tests/ita/T25-run.sh
# T25_RESULTS, T25_UNITS, T25_EXTRA_FU are for the harness owner's own check
# against a reference unit; agents leave them unset (T25_EXTRA_FU builds
# qlora_verify from a copy in T25_UNITS and is passed on to the T22 and T20
# runs).
set -euo pipefail
P=$(cd "$(dirname "$0")/../.." && pwd)
M=${QLORA_MODEL:?set QLORA_MODEL to the rehearsal GGUF (absolute path)}
root=$(cd "$P/../.." && pwd)
export HIP_VISIBLE_DEVICES=-1 ROCR_VISIBLE_DEVICES=-1
ids="001 002 003 004 005 006 007"
BASE=112f3ad
F=$P/tests/ita/T24/files
R=${T25_RESULTS:-$P/work/ita/T25}
U=${T25_UNITS:-$P/work/bin/T25}
mkdir -p "$R" "$U/new" "$U/old/src"
rm -rf "$R/summary.tsv" "$R/ours.tsv" "$R/errors.txt" "$R/errors-other.txt" "$R/t22" "$R/t20" "$R/m5" \
  "$R"/m5-expected.tsv "$R"/m5.tsv "$R"/old-plain.tsv "$R"/new-plain.tsv "$R"/old-leak.tsv "$R"/new-leak.tsv
for f in $(git -C "$P" ls-tree --name-only "$BASE" -- src/ | sed 's|^.*/||'); do
  git -C "$P" show "$BASE:samples/qwen-lora/src/$f" > "$U/old/src/$f"
done
if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- -Fu"$U/old/src" -Fu"$root/src" -FU"$U/old" \
     "$U/old/src/qlora_verify.pas" -o"$U/old/qlora_verify" > "$R/build-old.log" 2>&1; then
  echo "build of the old filter failed: $R/build-old.log" >&2
  exit 1
fi
prog=$P/src/qlora_verify.pas
if [ -n "${T25_EXTRA_FU:-}" ]; then
  cp "$prog" "$U/new/qlora_verify.pas"
  prog=$U/new/qlora_verify.pas
fi
if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- ${T25_EXTRA_FU:+-Fu"$T25_EXTRA_FU"} -Fu"$P/src" -Fu"$root/src" \
     -FU"$U/new" "$prog" -o"$U/new/qlora_verify" > "$R/build-new.log" 2>&1; then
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
latest() { grep -o 'Microsoft.NETCore.App [0-9.]*' | awk '{print $2}' | sort -V | tail -1; }
hv=$(dotnet --list-runtimes 2>/dev/null | latest || true)
fv=$(flatpak run --command=/app/dotnet/dotnet com.remobjects.earth --list-runtimes 2>/dev/null | latest || true)
rc=0
env T22_RESULTS="$R/t22" T22_UNITS="$R/t22-units" ${T25_EXTRA_FU:+T22_EXTRA_FU="$T25_EXTRA_FU"} \
  QLORA_MODEL="$M" bash "$P/tests/ita/T22-run.sh" > "$R/t22-run.txt" 2>> "$R/errors.txt" || rc=$?
codes="$codes t22 $rc"
rc=0
bb "$P/tests/ita/T25/m5files.bb" "$P/eval/tasks.jsonl" "$P/work/m5/eval/after.jsonl" \
  "$P/work/m5/eval/report/results.tsv" "$R/m5" 2>> "$R/errors.txt" || rc=$?
codes="$codes m5files $rc"
rc=$(run "$R/m5.tsv" "$U/new/qlora_verify" --dialect oxygene "$R/m5"); codes="$codes m5 $rc"
rc=$(run "$R/old-plain.tsv" "$U/old/qlora_verify" "$F"); codes="$codes oldplain $rc"
rc=$(run "$R/new-plain.tsv" "$U/new/qlora_verify" "$F"); codes="$codes newplain $rc"
rc=$(run "$R/old-leak.tsv" "$U/old/qlora_verify" --leak-check "$F"); codes="$codes oldleak $rc"
rc=$(run "$R/new-leak.tsv" "$U/new/qlora_verify" --leak-check "$F"); codes="$codes newleak $rc"
rc=0
env T20_RESULTS="$R/t20" T20_UNITS="$R/t20-units" ${T25_EXTRA_FU:+T20_EXTRA_FU="$T25_EXTRA_FU"} \
  bash "$P/tests/ita/T20-run.sh" > "$R/t20-run.txt" 2>> "$R/errors.txt" || rc=$?
codes="$codes t20 $rc"
rc=0
bb "$P/tests/ita/T25/check.bb" "${hv:-none} ${fv:-none}" "$R/t22/summary.tsv" "$R/m5-expected.tsv" "$R/m5.tsv" \
  "$R/old-plain.tsv" "$R/new-plain.tsv" "$R/old-leak.tsv" "$R/new-leak.tsv" \
  "$P/tests/ita/T24/expected.tsv" "$R/t20/summary.tsv" > "$R/ours.tsv" 2>> "$R/errors.txt" || rc=$?
codes="$codes check $rc"
grep -v -e 'agent.cpp' -e '^(null): No such file or directory$' -e '^[0-9]* answers written$' \
  "$R/errors.txt" > "$R/errors-other.txt" || true
for id in $ids; do
  line=$(awk -F'\t' -v id="ITa-T25-$id" '$1 == id' "$R/ours.tsv")
  if [ -z "$line" ]; then
    printf 'ITa-T25-%s\tNG\t-\t-\tno output from the driver\n' "$id" >> "$R/summary.tsv"
    continue
  fi
  printf '%s\n' "$line" | awk -F'\t' -v OFS='\t' '{ r = ($2 + 0 <= $3 + 0) ? "OK" : "NG"; print $1, r, $2, $3, $4 }' >> "$R/summary.tsv"
done
printf 'driver\texit codes:%s; %s other stderr lines (%s)\n' \
  "$codes" "$(wc -l < "$R/errors-other.txt")" "$R/errors-other.txt" >> "$R/summary.tsv"
cat "$R/summary.tsv"
