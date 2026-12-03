#!/bin/bash
set -euo pipefail

# === Linha de base LibFuzzer para cJSON ===
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FUZZ4ALL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CJSON_DIR="${CJSON_DIR:-$SCRIPT_DIR/../../../cJSON}"

MAX_TIME=300
UNIT_TIMEOUT=2
OUT_DIR="${OUT_DIR:-$FUZZ4ALL_DIR/outputs/libfuzzer_baseline}"
SEED_DIR="$CJSON_DIR/fuzzing/inputs"
DICT_FILE="$CJSON_DIR/fuzzing/json.dict"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --time)
      MAX_TIME="$2"
      shift 2
      ;;
    --timeout)
      UNIT_TIMEOUT="$2"
      shift 2
      ;;
    --out)
      OUT_DIR="$2"
      shift 2
      ;;
    --help|-h)
      echo "Uso: $0 [--time SEGUNDOS] [--timeout SEGUNDOS_POR_ENTRADA] [--out PASTA_SAIDA]"
      exit 0
      ;;
    *)
      echo "Argumento desconhecido: $1" >&2
      exit 1
      ;;
  esac
done

FUZZ_BIN="$CJSON_DIR/cjson_libfuzzer"
COV_BIN="$CJSON_DIR/cjson_libfuzzer_cov"
PROFDATA="$CJSON_DIR/libfuzzer.profdata"

CORPUS_DIR="$OUT_DIR/corpus"
ARTIFACT_DIR="$OUT_DIR/artifacts"
LOG_FILE="$OUT_DIR/libfuzzer.log"
SUMMARY_FILE="$OUT_DIR/summary.txt"
PROFRAW_FILE="$OUT_DIR/libfuzzer.profraw"

rm -rf "$OUT_DIR"
mkdir -p "$CORPUS_DIR" "$ARTIFACT_DIR"

if [ -d "$SEED_DIR" ]; then
  cp -a "$SEED_DIR"/. "$CORPUS_DIR"/
fi
SEED_COUNT=$(find "$CORPUS_DIR" -maxdepth 1 -type f | wc -l)

echo "=== 1. Compilando alvo LibFuzzer (ASan + UBSan) ==="
clang -g -O1 -fsanitize=fuzzer,address,undefined \
  -I"$CJSON_DIR" \
  "$CJSON_DIR/cJSON.c" "$CJSON_DIR/fuzzing/cjson_read_fuzzer.c" \
  -o "$FUZZ_BIN" -lm

echo "=== 2. Compilando alvo LibFuzzer instrumentado para cobertura (llvm-cov) ==="
clang -g -O1 -fsanitize=fuzzer,address,undefined \
  -fprofile-instr-generate -fcoverage-mapping \
  -I"$CJSON_DIR" \
  "$CJSON_DIR/cJSON.c" "$CJSON_DIR/fuzzing/cjson_read_fuzzer.c" \
  -o "$COV_BIN" -lm

echo "=== 3. Executando LibFuzzer por ${MAX_TIME}s (timeout por entrada: ${UNIT_TIMEOUT}s) ==="
START_TS=$(date -Iseconds)
START_EPOCH=$(date +%s)

DICT_ARGS=()
if [ -f "$DICT_FILE" ]; then
  DICT_ARGS=(-dict="$DICT_FILE")
fi

# -fork=1 + -ignore_* permite continuar ate o fim do orcamento salvando todos os artefatos
set +e
ASAN_OPTIONS="detect_leaks=1:abort_on_error=1:symbolize=1" \
UBSAN_OPTIONS="print_stacktrace=1:halt_on_error=1" \
  "$FUZZ_BIN" "$CORPUS_DIR" \
  "${DICT_ARGS[@]}" \
  -max_total_time="$MAX_TIME" \
  -timeout="$UNIT_TIMEOUT" \
  -fork=1 \
  -ignore_crashes=1 \
  -ignore_timeouts=1 \
  -ignore_ooms=1 \
  -artifact_prefix="$ARTIFACT_DIR/" \
  -print_final_stats=1 \
  2>&1 | tee "$LOG_FILE"
FUZZ_RC=${PIPESTATUS[0]}
set -e

END_TS=$(date -Iseconds)
END_EPOCH=$(date +%s)
ELAPSED=$((END_EPOCH - START_EPOCH))

echo "=== 4. Coletando perfil de cobertura do corpus final ==="
set +e
LLVM_PROFILE_FILE="$PROFRAW_FILE" \
  "$COV_BIN" -runs=0 "$CORPUS_DIR" >/dev/null 2>&1
set -e

if [ -f "$PROFRAW_FILE" ]; then
  llvm-profdata merge -sparse "$PROFRAW_FILE" -o "$PROFDATA"
else
  echo "[Aviso] $PROFRAW_FILE nao foi gerado." >&2
fi

FINAL_CORPUS_COUNT=$(find "$CORPUS_DIR" -maxdepth 1 -type f | wc -l)
CRASH_COUNT=$(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'crash-*' | wc -l)
TIMEOUT_COUNT=$(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'timeout-*' | wc -l)
OOM_COUNT=$(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'oom-*' | wc -l)
LEAK_COUNT=$(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'leak-*' | wc -l)

{
  echo "=== Resumo da Execucao LibFuzzer (cJSON) ==="
  echo "Inicio                 : $START_TS"
  echo "Fim                    : $END_TS"
  echo "Duracao real (s)       : $ELAPSED"
  echo "Orcamento configurado  : ${MAX_TIME}s"
  echo "Timeout por entrada    : ${UNIT_TIMEOUT}s"
  echo "Codigo de saida        : $FUZZ_RC"
  echo "Sementes iniciais      : $SEED_COUNT"
  echo "Corpus final           : $FINAL_CORPUS_COUNT"
  echo "Artefatos crash-*      : $CRASH_COUNT"
  echo "Artefatos timeout-*    : $TIMEOUT_COUNT"
  echo "Artefatos oom-*        : $OOM_COUNT"
  echo "Artefatos leak-*       : $LEAK_COUNT"
  echo "Log completo           : $LOG_FILE"
  echo "Perfil de cobertura    : $PROFDATA"
  echo ""
  echo "--- Estatisticas finais do LibFuzzer ---"
  grep -E "^stat::" "$LOG_FILE" || true
} | tee "$SUMMARY_FILE"

if [ -f "$PROFDATA" ]; then
  echo ""
  echo "=== 5. Relatorio rapido de cobertura (cJSON.c) ==="
  llvm-cov report "$COV_BIN" -instr-profile="$PROFDATA" "$CJSON_DIR/cJSON.c" | tee "$OUT_DIR/coverage_report.txt"
fi
