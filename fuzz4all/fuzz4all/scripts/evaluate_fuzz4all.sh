#!/bin/bash
set -u

# === Avaliacao e triagem automatizada dos programas .fuzz do Fuzz4All ===
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FUZZ4ALL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
RUN_SCRIPT="$SCRIPT_DIR/run_cjson.sh"

IN_DIR="$FUZZ4ALL_DIR/outputs/cjson_piloto"
TRIAGE_DIR="$REPO_ROOT/findings/fuzz4all_raw"
EVAL_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --in)
      IN_DIR="$2"
      shift 2
      ;;
    --triage)
      TRIAGE_DIR="$2"
      shift 2
      ;;
    --out)
      EVAL_DIR="$2"
      shift 2
      ;;
    --help|-h)
      echo "Uso: $0 [--in PASTA_FUZZ] [--triage PASTA_TRIAGEM] [--out PASTA_AVALIACAO]"
      exit 0
      ;;
    *)
      echo "Argumento desconhecido: $1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$EVAL_DIR" ]; then
  EVAL_DIR="$IN_DIR/eval"
fi

if [ ! -d "$IN_DIR" ] || ! compgen -G "$IN_DIR/*.fuzz" >/dev/null; then
  echo "[Erro] Nenhum arquivo .fuzz encontrado em $IN_DIR" >&2
  exit 1
fi

mkdir -p "$EVAL_DIR" "$TRIAGE_DIR/crashes" "$TRIAGE_DIR/timeouts"

CSV_FILE="$EVAL_DIR/results.csv"
SUMMARY_FILE="$EVAL_DIR/summary.txt"
TMP_ERR="/tmp/cjson_eval_err_$$.txt"

echo "file,exit_code,status,duration_ms" > "$CSV_FILE"

total=0
ok=0
comp_err=0
crash_err=0
timeout_err=0
other_err=0

START_EPOCH=$(date +%s)

# Ordena numericamente quando os nomes sao 0.fuzz, 1.fuzz, ...
mapfile -t FUZZ_FILES < <(ls -1 "$IN_DIR"/*.fuzz | sort -V)

for f in "${FUZZ_FILES[@]}"; do
  [ -e "$f" ] || continue
  total=$((total + 1))
  base=$(basename "$f")
  stem="${base%.fuzz}"

  t0=$(date +%s%3N)
  "$RUN_SCRIPT" "$f" 2>"$TMP_ERR"
  rc=$?
  t1=$(date +%s%3N)
  dur=$((t1 - t0))

  case $rc in
    0)
      ok=$((ok + 1))
      status="OK"
      ;;
    1)
      comp_err=$((comp_err + 1))
      status="COMPILE_ERROR"
      ;;
    99)
      crash_err=$((crash_err + 1))
      status="CRASH_OR_SANITIZER"
      cp "$f" "$TRIAGE_DIR/crashes/${stem}.c"
      cp "$TMP_ERR" "$TRIAGE_DIR/crashes/${stem}.asan_ubsan.log"
      echo "[CRASH/SANITIZER] $base -> salvo em $TRIAGE_DIR/crashes/${stem}.c"
      ;;
    124)
      timeout_err=$((timeout_err + 1))
      status="TIMEOUT"
      cp "$f" "$TRIAGE_DIR/timeouts/${stem}.c"
      echo "[TIMEOUT] $base -> salvo em $TRIAGE_DIR/timeouts/${stem}.c"
      ;;
    *)
      other_err=$((other_err + 1))
      status="OTHER_${rc}"
      ;;
  esac

  echo "${base},${rc},${status},${dur}" >> "$CSV_FILE"
done

rm -f "$TMP_ERR"
END_EPOCH=$(date +%s)
ELAPSED=$((END_EPOCH - START_EPOCH))
COMPILED=$((total - comp_err))

COMP_RATE=$(awk -v c="$COMPILED" -v t="$total" 'BEGIN { printf "%.2f", (t>0 ? (c*100.0)/t : 0) }')
OK_RATE=$(awk -v o="$ok" -v t="$total" 'BEGIN { printf "%.2f", (t>0 ? (o*100.0)/t : 0) }')

{
  echo "=== Resumo da Avaliacao Fuzz4All (cJSON) ==="
  echo "Pasta avaliada            : $IN_DIR"
  echo "Duracao da avaliacao (s)  : $ELAPSED"
  echo "Total de programas (.fuzz): $total"
  echo "Compilacao valida         : $COMPILED (${COMP_RATE}%)"
  echo "  - OK (0)                : $ok (${OK_RATE}%)"
  echo "  - Crash/Sanitizer (99)  : $crash_err"
  echo "  - Timeout 2s (124)      : $timeout_err"
  echo "Erro de compilacao (1)    : $comp_err"
  echo "Outros codigos            : $other_err"
  echo "CSV detalhado             : $CSV_FILE"
  echo "Artefatos para triagem    : $TRIAGE_DIR"
} | tee "$SUMMARY_FILE"
