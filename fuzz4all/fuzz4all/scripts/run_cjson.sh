#!/bin/bash
TEST_FILE="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CJSON_DIR="${CJSON_DIR:-$SCRIPT_DIR/../../../cJSON}"
BIN_FILE="/tmp/cjson_fuzz_bin_$$"

# 1. Compila o programa C gerado pelo LLM linkando com cJSON + ASan + UBSan
clang -g -O1 -fsanitize=address,undefined \
  -I"$CJSON_DIR" \
  "$CJSON_DIR/cJSON.c" -x c "$TEST_FILE" -x none \
  -o "$BIN_FILE" -lm 2>"/tmp/cjson_compile_$$.err"

if [ $? -ne 0 ]; then
  rm -f "$BIN_FILE" "/tmp/cjson_compile_$$.err"
  exit 1  # Erro de compilacao (invalido)
fi
rm -f "/tmp/cjson_compile_$$.err"

# 2. Executa o binario com timeout de 2 segundos
timeout 2s "$BIN_FILE" >/dev/null 2>"/tmp/cjson_run_$$.err"
RET=$?
rm -f "$BIN_FILE"

if [ $RET -eq 124 ]; then
  rm -f "/tmp/cjson_run_$$.err"
  exit 124  # Timeout (loop infinito)
fi

if [ $RET -ne 0 ]; then
  cat "/tmp/cjson_run_$$.err" >&2
  rm -f "/tmp/cjson_run_$$.err"
  exit 99  # Crash ou alerta de sanitizer (potencial bug)
fi

rm -f "/tmp/cjson_run_$$.err"
exit 0  # Compilou e executou sem erros (valido)