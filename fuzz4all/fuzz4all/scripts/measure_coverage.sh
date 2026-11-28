#!/bin/bash
set -u

# === CONFIGURACAO DE CAMINHOS (ajuste se necessario) ===
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CJSON_DIR="${CJSON_DIR:-$SCRIPT_DIR/../../../cJSON}"
FUZZ4ALL_OUT="${FUZZ4ALL_OUT:-$base/outputs/cjson_final}"
LIBFUZZER_BIN="$CJSON_DIR/cjson_libfuzzer"
LIBFUZZER_PROFDATA="$CJSON_DIR/libfuzzer.profdata"

WORK_DIR="/tmp/cjson_cov_eval"
PROF_DIR="$WORK_DIR/profraw"
HTML_FUZZ4ALL="$WORK_DIR/html_fuzz4all"
HTML_LIBFUZZER="$WORK_DIR/html_libfuzzer"

rm -rf "$WORK_DIR"
mkdir -p "$PROF_DIR"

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

for f in "$FUZZ4ALL_OUT"/*.fuzz; do
  [ -e "$f" ] || continue
  TOTAL=$((TOTAL + 1))
  BASENAME=$(basename "$f" .fuzz)
  BIN="$WORK_DIR/bin_$BASENAME"

  # -x c forca o clang a tratar a extensao .fuzz como codigo C
  clang -g -O1 -x c "$f" \
    -I"$CJSON_DIR" -L"$WORK_DIR" -lcjson_cov \
    -Wl,-rpath,"$WORK_DIR" \
    -fprofile-instr-generate -fcoverage-mapping \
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
  elif [ $RET -ne 124 ]; then
    CRASHED=$((CRASHED + 1))
  fi

  rm -f "$BIN"
done

echo ""
echo "--- Estatisticas do Fuzz4All ---"
echo "Total de arquivos .fuzz : $TOTAL"
echo "Compilaram com sucesso  : $COMPILED"
echo "Executaram sem erro     : $EXECUTED"
echo "Crashes/erros na exec.  : $CRASHED"

if [ "$COMPILED" -eq 0 ]; then
  echo "Nenhum arquivo .fuzz compilou. Verifique $FUZZ4ALL_OUT."
  exit 1
fi

echo ""
echo "=== 3. Consolidando perfis de cobertura do Fuzz4All ==="
llvm-profdata merge -sparse "$PROF_DIR"/*.profraw -o "$WORK_DIR/fuzz4all.profdata"

echo ""
echo "=========================================================="
echo " COBERTURA: FUZZ4ALL (cJSON.c)"
echo "=========================================================="
llvm-cov report "$WORK_DIR/libcjson_cov.so" \
  -instr-profile="$WORK_DIR/fuzz4all.profdata" \
  "$CJSON_DIR/cJSON.c"

llvm-cov show "$WORK_DIR/libcjson_cov.so" \
  -instr-profile="$WORK_DIR/fuzz4all.profdata" \
  "$CJSON_DIR/cJSON.c" \
  -format=html -output-dir="$HTML_FUZZ4ALL"

if [ -f "$LIBFUZZER_BIN" ] && [ -f "$LIBFUZZER_PROFDATA" ]; then
  echo ""
  echo "=========================================================="
  echo " COBERTURA: LIBFUZZER (cJSON.c)"
  echo "=========================================================="
  llvm-cov report "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c"

  llvm-cov show "$LIBFUZZER_BIN" \
    -instr-profile="$LIBFUZZER_PROFDATA" \
    "$CJSON_DIR/cJSON.c" \
    -format=html -output-dir="$HTML_LIBFUZZER"
else
  echo ""
  echo "[Aviso] LibFuzzer nao encontrado em $LIBFUZZER_BIN ou $LIBFUZZER_PROFDATA."
  echo "Rode o LibFuzzer primeiro para ver a comparacao lado a lado."
fi

echo ""
echo "=== 4. Top funcoes cobertas por cada ferramenta ==="
echo "Relatorios HTML salvos em:"
echo "  Fuzz4All  : $HTML_FUZZ4ALL/index.html"
echo "  LibFuzzer : $HTML_LIBFUZZER/index.html"