#!/usr/bin/env bash
# ITa of T28, the tokenizer check on the training side (written by the harness
# owner; agents run it, they do not change it).
# Builds src/qlora_tokenize.pas and runs `qlora_tokenize --check` from a fresh
# directory outside the project with bare and relative names:
#   001-006 on T28/data.jsonl (the 32 parseable records of the T19 ITa) and
#           T28/ref-tokens.jsonl (T19's reference: the bundled llama-server's
#           /tokenize on the rehearsal model, x-tokenizer's answer planted
#           one token short) with the rehearsal model;
#   007     T05's ITa with this src/;
#   008     data set v1.2 from pascal-dialects-sft (train + valid, 5 055
#           records) against its 27B reference work/dataset-v1.2/ref-tokens.jsonl.
# Writes work/ita/T28/summary.tsv: case, OK|NG, value, expected, note; the
# outputs next to it (ITa-T28-NNN.*).
# Usage: QLORA_MODEL=<absolute path of the rehearsal GGUF> tests/ita/T28-run.sh
# Optional: QLORA_BIG_MODEL (the 27B GGUF, default the Ollama blob of
# qwen3.8-27b), PDSFT (default <tch-fpc>/../pascal-dialects-sft).
# Takes about a minute. T28_RESULTS, T28_UNITS, T28_PROG_DIR are for the
# harness owner's own check; agents leave them unset.
set -euo pipefail
P=$(cd "$(dirname "$0")/../.." && pwd)
M=${QLORA_MODEL:?set QLORA_MODEL to the rehearsal GGUF (absolute path)}
BIG=${QLORA_BIG_MODEL:-/usr/share/ollama/.ollama/models/blobs/sha256-f5f1dd8920d417aac2718b0bda3403da274301efdd6760b4f0f4b864ff2ad57d}
PDSFT=${PDSFT:-$(cd "$P/../../.." && pwd)/pascal-dialects-sft}
T=$P/tests/ita/T28
R=${T28_RESULTS:-$P/work/ita/T28}
U=${T28_UNITS:-$P/work/bin/T28}
mkdir -p "$R" "$U"
rm -f "$R"/ITa-T28-*.* "$R/summary.tsv"
if ! fpc -B -Mobjfpc -Sh -O2 -vew -l- -Fu"$P/src" -FU"$U" "${T28_PROG_DIR:-$P/src}/qlora_tokenize.pas" \
     -o"$U/qlora_tokenize" > "$R/build-qlora_tokenize.log" 2>&1; then
  echo "build failed: $R/build-qlora_tokenize.log" >&2
  exit 1
fi
Q=$U/qlora_tokenize
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
cd "$w"
cp "$T/data.jsonl" "$T/ref-tokens.jsonl" .
row() { printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >> "$R/summary.tsv"; }
# case id, expected exit, expected stdout file, note, command...
same() {
  local id=$1 want=$2 exp=$3 note=$4 rc=0 d; shift 4
  "$@" > "$R/$id.out" 2> "$R/$id.err" || rc=$?
  cp "$exp" "$R/$id.expected"
  d=$(diff "$R/$id.out" "$R/$id.expected" | grep -c '^[<>]' || true)
  if [ "$rc" -eq "$want" ] && [ "$d" -eq 0 ]; then row "$id" OK "exit $rc, $d lines differ" "exit $want, 0" "$note"
  else row "$id" NG "exit $rc, $d lines differ" "exit $want, 0" "$note"; fi
}

# 001: the planted mismatch and the second record of the duplicate id o1
printf 'data.jsonl\tx-tokenizer\tanswer\ndata.jsonl\to1\tprompt+answer\nchecked 32 records in 1 files: 30 match, 2 mismatch, 0 no reference\n' > exp1
same ITa-T28-001 1 exp1 "T19 records: x-tokenizer (answer) and the second o1 (first REF line counts)" \
  "$Q" --check ref-tokens.jsonl "$M" data.jsonl

# 002: a reference without o2
grep -v '"id":"o2"' ref-tokens.jsonl > ref-no-o2.jsonl
printf 'data.jsonl\to2\tno reference\ndata.jsonl\tx-tokenizer\tanswer\ndata.jsonl\to1\tprompt+answer\nchecked 32 records in 1 files: 29 match, 2 mismatch, 1 no reference\n' > exp2
same ITa-T28-002 1 exp2 "REF without o2: o2 has no reference" \
  "$Q" --check ref-no-o2.jsonl "$M" data.jsonl

# 003: without the two: everything matches
awk '/"id":"x-tokenizer"/ {next} /"id":"o1"/ {if (seen++) next} {print}' data.jsonl > data-ok.jsonl
printf 'checked 30 records in 1 files: 30 match, 0 mismatch, 0 no reference\n' > exp3
same ITa-T28-003 0 exp3 "records without x-tokenizer and the second o1: exit 0" \
  "$Q" --check ref-tokens.jsonl "$M" data-ok.jsonl

# 004: two DATA files under a relative directory, REF as ./name
mkdir sub
head -n 16 data.jsonl > sub/a.jsonl
tail -n +17 data.jsonl > sub/b.jsonl
printf 'sub/b.jsonl\tx-tokenizer\tanswer\nsub/b.jsonl\to1\tprompt+answer\nchecked 32 records in 2 files: 30 match, 2 mismatch, 0 no reference\n' > exp4
same ITa-T28-004 1 exp4 "two DATA files, relative names as given" \
  "$Q" --check ./ref-tokens.jsonl "$M" sub/a.jsonl sub/b.jsonl

# 005: usage errors: exit 2, the two usage lines, nothing on stdout
printf 'Usage: qlora_tokenize [--jsonl] MODEL FILE\n       qlora_tokenize --check REF MODEL DATA...\n' > usage
bad=0; n=0
for args in "--check" "--check ref-tokens.jsonl $M" "--jsonl --check ref-tokens.jsonl $M data.jsonl" \
            "--check ref-tokens.jsonl $M data.jsonl --x" "--check --x $M data.jsonl"; do
  n=$((n + 1)); rc=0
  # shellcheck disable=SC2086
  "$Q" $args > "$R/ITa-T28-005.$n.out" 2> "$R/ITa-T28-005.$n.err" || rc=$?
  if [ "$rc" -ne 2 ] || ! cmp -s usage "$R/ITa-T28-005.$n.err" || [ -s "$R/ITa-T28-005.$n.out" ]; then bad=$((bad + 1)); fi
done
if [ "$bad" -eq 0 ]; then r=OK; else r=NG; fi
row ITa-T28-005 "$r" "$bad of $n wrong" 0 "usage errors: exit 2, the two usage lines, empty stdout"

# 006: errors: exit 1, the stderr line as specified, no summary line
bad=0
chk() { # n, expected stderr pattern (grep -E), command...
  local n=$1 pat=$2 rc=0; shift 2
  "$@" > "$R/ITa-T28-006.$n.out" 2> "$R/ITa-T28-006.$n.err" || rc=$?
  if [ "$rc" -ne 1 ] || ! grep -Eq "$pat" "$R/ITa-T28-006.$n.err" || grep -q '^checked ' "$R/ITa-T28-006.$n.out"; then bad=$((bad + 1)); fi
}
chk 1 '^qlora_tokenize: .*missing\.jsonl' "$Q" --check ref-tokens.jsonl "$M" missing.jsonl
chk 2 '^qlora_tokenize: .*no-ref\.jsonl' "$Q" --check no-ref.jsonl "$M" data.jsonl
{ cat ref-tokens.jsonl; echo 'not json'; } > ref-bad.jsonl
chk 3 '^qlora_tokenize: REF line 33: ' "$Q" --check ref-bad.jsonl "$M" data.jsonl
{ head -n 2 data.jsonl; echo '{"id":"z","prompt":"p"}'; } > data-bad.jsonl
chk 4 '^qlora_tokenize: data-bad\.jsonl line 3: ' "$Q" --check ref-tokens.jsonl "$M" data-bad.jsonl
if [ "$bad" -eq 0 ]; then r=OK; else r=NG; fi
row ITa-T28-006 "$r" "$bad of 4 wrong" 0 "missing DATA, missing REF, bad REF line, bad DATA line: exit 1"

# 007: T05's ITa with this src/ (plain and --jsonl modes unchanged)
rc=0
QLORA_MODEL="$M" T05_RESULTS="$R/T05" T05_UNITS="$U/T05" bash "$P/tests/ita/T05-run.sh" > "$R/ITa-T28-007.out" 2>&1 || rc=$?
ng=$(awk -F'\t' '$1 ~ /^ITa-T05-/ && $2 != "OK"' "$R/T05/summary.tsv" 2>/dev/null | wc -l)
ok=$(awk -F'\t' '$1 ~ /^ITa-T05-/ && $2 == "OK"' "$R/T05/summary.tsv" 2>/dev/null | wc -l)
if [ "$rc" -eq 0 ] && [ "$ng" -eq 0 ] && [ "$ok" -eq 8 ]; then r=OK; else r=NG; fi
row ITa-T28-007 "$r" "exit $rc, $ok OK, $ng NG" "exit 0, 8 OK, 0 NG" "T05 ITa with this src/"

# 008: data set v1.2 (pascal-dialects-sft) against the 27B reference
D=$PDSFT/data/qwen/dataset-v1.2
cp "$D/train.jsonl" "$D/valid.jsonl" .
cp "$P/work/dataset-v1.2/ref-tokens.jsonl" ref-v12.jsonl
printf 'checked 5055 records in 2 files: 5055 match, 0 mismatch, 0 no reference\n' > exp8
same ITa-T28-008 0 exp8 "v1.2 train + valid against the 27B reference" \
  "$Q" --check ref-v12.jsonl "$BIG" train.jsonl valid.jsonl

cat "$R/summary.tsv"
