#!/bin/bash
set -u

# === CONFIGURACAO DE CAMINHOS (ajuste via variaveis de ambiente se necessario) ===
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FUZZ4ALL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CJSON_DIR="${CJSON_DIR:-$SCRIPT_DIR/../../../cJSON}"
FUZZ4ALL_OUT="${FUZZ4ALL_OUT:-$FUZZ4ALL_DIR/outputs/cjson_piloto}"
if [ -z "${LIBFUZZER_BIN:-}" ]; then
  if [ -f "$CJSON_DIR/cjson_libfuzzer_cov" ]; then
    LIBFUZZER_BIN="$CJSON_DIR/cjson_libfuzzer_cov"
  else
    LIBFUZZER_BIN="$CJSON_DIR/cjson_libfuzzer"
  fi
fi
LIBFUZZER_PROFDATA="${LIBFUZZER_PROFDATA:-$CJSON_DIR/libfuzzer.profdata}"

WORK_DIR="${WORK_DIR:-/tmp/cjson_cov_eval}"
PROF_DIR="/tmp/cjson_cov_profraw_$$"
HTML_FUZZ4ALL="$WORK_DIR/html_fuzz4all"
HTML_LIBFUZZER="$WORK_DIR/html_libfuzzer"

rm -rf "$WORK_DIR" "$PROF_DIR"
mkdir -p "$WORK_DIR" "$PROF_DIR"

HAS_FUZZ4ALL=0
if [ -d "$FUZZ4ALL_OUT" ] && compgen -G "$FUZZ4ALL_OUT/*.fuzz" >/dev/null; then
  HAS_FUZZ4ALL=1
fi

if [ "$HAS_FUZZ4ALL" -eq 1 ]; then
  echo "=== 1. Compilando libcjson_cov.so com instrumentacao LLVM ==="
  clang -g -O1 -fPIC -shared \
    -fprofile-instr-generate -fcoverage-mapping \
    -I"$CJSON_DIR" "$CJSON_DIR/cJSON.c" \
    -o "$WORK_DIR/libcjson_cov.so" -lm

  if [ $? -ne 0 ]; then
    echo "Erro ao compilar libcjson_cov.so"
    exit 1
  fi

  echo "=== 2. Compilando e executando arquivos .fuzz do Fuzz4All ==="
  TOTAL=0
  COMPILED=0
  EXECUTED=0
  CRASHED=0
  TIMEOUTS=0

  for f in "$FUZZ4ALL_OUT"/*.fuzz; do
    [ -e "$f" ] || continue
    TOTAL=$((TOTAL + 1))
    BASENAME=$(basename "$f" .fuzz)
    BIN="$WORK_DIR/bin_$BASENAME"

    # -x c forca o clang a tratar a extensao .fuzz como codigo C
    # Apenas libcjson_cov.so e instrumentada para evitar conflito de escrita no .profraw
    clang -g -O1 -x c "$f" \
      -I"$CJSON_DIR" -L"$WORK_DIR" -lcjson_cov \
      -Wl,-rpath,"$WORK_DIR" \
      -o "$BIN" -lm 2>/dev/null

    if [ $? -ne 0 ]; then
      continue
    fi
    COMPILED=$((COMPILED + 1))

    LLVM_PROFILE_FILE="$PROF_DIR/${BASENAME}.profraw" \
      timeout 2s "$BIN" >/dev/null 2>&1
    RET=$?

    if [ $RET -eq 0 ]; then
      EXECUTED=$((EXECUTED + 1))
    elif [ $RET -eq 124 ]; then
      TIMEOUTS=$((TIMEOUTS + 1))
    else
      CRASHED=$((CRASHED + 1))
    fi

    rm -f "$BIN"
  done

  echo ""
  echo "--- Estatisticas do Fuzz4All ---"
  echo "Total de arquivos .fuzz : $TOTAL"
  echo "Compilaram com sucesso  : $COMPILED"
  echo "Executaram sem erro     : $EXECUTED"
  echo "Timeouts (2s)           : $TIMEOUTS"
  echo "Crashes/erros na exec.  : $CRASHED"

  if [ "$COMPILED" -gt 0 ] && compgen -G "$PROF_DIR/*.profraw" >/dev/null; then
    echo ""
    echo "=== 3. Consolidando perfis de cobertura do Fuzz4All ==="
    llvm-profdata merge -sparse "$PROF_DIR"/*.profraw -o "$WORK_DIR/fuzz4all.profdata"

    echo ""
    echo "=========================================================="
    echo " COBERTURA: FUZZ4ALL (cJSON.c)"
    echo "=========================================================="
    llvm-cov report "$WORK_DIR/libcjson_cov.so" \
      -instr-profile="$WORK_DIR/fuzz4all.profdata" \
      "$CJSON_DIR/cJSON.c" | tee "$WORK_DIR/fuzz4all_coverage.txt"

    llvm-cov export --summary-only "$WORK_DIR/libcjson_cov.so" \
      -instr-profile="$WORK_DIR/fuzz4all.profdata" \
      "$CJSON_DIR/cJSON.c" > "$WORK_DIR/fuzz4all_coverage.json"

    llvm-cov export "$WORK_DIR/libcjson_cov.so" \
      -instr-profile="$WORK_DIR/fuzz4all.profdata" \
      "$CJSON_DIR/cJSON.c" > "$WORK_DIR/fuzz4all_coverage_full.json"

    llvm-cov show "$WORK_DIR/libcjson_cov.so" \
      -instr-profile="$WORK_DIR/fuzz4all.profdata" \
      "$CJSON_DIR/cJSON.c" \
      -format=html -output-dir="$HTML_FUZZ4ALL"
  else
    echo "[Aviso] Nenhum perfil .profraw gerado pelo Fuzz4All em $FUZZ4ALL_OUT."
  fi
else
  echo "[Aviso] Nenhum arquivo .fuzz encontrado em $FUZZ4ALL_OUT. Pulando cobertura do Fuzz4All."
fi

if [ -f "$LIBFUZZER_BIN" ] && [ -f "$LIBFUZZER_PROFDATA" ]; then
  echo ""
  echo "=========================================================="
  echo " COBERTURA: LIBFUZZER (cJSON.c)"
  echo "=========================================================="
  llvm-cov report "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c" | tee "$WORK_DIR/libfuzzer_coverage.txt"

  llvm-cov export --summary-only "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c" > "$WORK_DIR/libfuzzer_coverage.json"

  llvm-cov export "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c" > "$WORK_DIR/libfuzzer_coverage_full.json"

  llvm-cov show "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c" \
    -format=html -output-dir="$HTML_LIBFUZZER"
else
  echo ""
  echo "[Aviso] LibFuzzer nao encontrado em $LIBFUZZER_BIN ou $LIBFUZZER_PROFDATA."
  echo "Rode scripts/run_libfuzzer.sh primeiro para ver a comparacao lado a lado."
fi

echo ""
echo "=== Relatorios salvos em $WORK_DIR ==="
echo "  Fuzz4All HTML  : $HTML_FUZZ4ALL/index.html"
echo "  LibFuzzer HTML : $HTML_LIBFUZZER/index.html"
