# Fuzzing Comparativo no `cJSON`: Fuzz4All vs. LibFuzzer

Experimento comparativo de fuzzing científico na biblioteca **`cJSON`**.
Comparamos a geração de casos de teste via **Fuzz4All** (com API Gemini em interface compatível com OpenAI) contra a linha de base do **LibFuzzer**.

Todos os testes são compilados com `clang` usando `AddressSanitizer` e `UndefinedBehaviorSanitizer` (`-fsanitize=address,undefined`).
Isso permite observar falhas de memória, comportamentos indefinidos, *timeouts* e cobertura de código sob critérios consistentes.

---

## O que é e o que faz

A pasta `cJSON` traz o código-fonte da biblioteca alvo em C para leitura, manipulação, impressão e minificação de JSON.
Ela também inclui arquivos de fuzzing como `fuzzing/cjson_read_fuzzer.c` e sementes iniciais.

A pasta `fuzz4all/fuzz4all` reúne o framework de geração por LLM e os arquivos do experimento.
A configuração de *autoprompting* fica em `config/cjson_autoprompt.yaml`.

O script `scripts/run_cjson.sh` compila cada arquivo `.fuzz` como código C (`-x c`) junto ao `cJSON.c` com sanitizers.
Ele executa cada binário com limite de dois segundos e retorna códigos distintos para sucesso (`0`), erro de compilação (`1`), *crash* ou sanitizer (`99`) e *timeout* (`124`).

O script `scripts/measure_coverage.sh` mede a cobertura de código alcançada no alvo.

---

## Como rodar

Configure o ambiente Python do Fuzz4All e tenha o `clang` instalado com suporte aos sanitizers.
Exporte a chave da API do Gemini no terminal antes de rodar, e defina `CJSON_DIR` apenas se o `cJSON` estiver fora do caminho padrão.

```bash
export GEMINI_API_KEY="sua_chave_aqui"
export CJSON_DIR="/caminho/para/cJSON" # opcional
Clone o repositório e entre na pasta do experimento para gerar o conjunto piloto.

Bash
git clone [https://github.com/MizaelGbb/fuzzer-tests.git](https://github.com/MizaelGbb/fuzzer-tests.git)
cd fuzzer-tests/fuzz4all/fuzz4all

rm -rf outputs/cjson_piloto && python Fuzz4All/fuzz.py \
  --config config/cjson_autoprompt.yaml main_with_config \
  --folder outputs/cjson_piloto \
  --batch_size 5 \
  --model_name gemini/gemini-3.5-flash-lite \
  --target "$PWD/scripts/run_cjson.sh"
Ainda dentro de fuzz4all/fuzz4all, avalie os arquivos .fuzz gerados com scripts/run_cjson.sh e meça a cobertura de código ao final.

Bash
SCRIPT="scripts/run_cjson.sh"
ok=0; comp_err=0; crash_err=0; timeout_err=0

for f in outputs/cjson_piloto/*.fuzz; do
  "$SCRIPT" "$f" 2>/tmp/cjson_last_err.txt
  rc=$?
  case $rc in
    0)   ((ok++)) ;;
    1)   ((comp_err++)) ;;
    99)  ((crash_err++)); echo "CRASH ($f):"; cat /tmp/cjson_last_err.txt ;;
    124) ((timeout_err++)); echo "TIMEOUT: $f" ;;
  esac
done

echo "OK: $ok \vert{} Erro compilacao (1):$comp_err | Crash/Sanitizer (99): $crash_err \vert{} Timeout (124):$timeout_err"
bash scripts/measure_coverage.sh

Para salvar no repositório e enviar ao GitHub:

```bash
cd "/home/mizael/Documentos/ingreis/final trab"
cat <<'EOF' > README.md
# Fuzzing Comparativo no `cJSON`: Fuzz4All vs. LibFuzzer

Experimento comparativo de fuzzing científico na biblioteca **`cJSON`**.
Comparamos a geração de casos de teste via **Fuzz4All** (com API Gemini em interface compatível com OpenAI) contra a linha de base do **LibFuzzer**.

Todos os testes são compilados com `clang` usando `AddressSanitizer` e `UndefinedBehaviorSanitizer` (`-fsanitize=address,undefined`).
Isso permite observar falhas de memória, comportamentos indefinidos, *timeouts* e cobertura de código sob critérios consistentes.

---

## O que é e o que faz

A pasta `cJSON` traz o código-fonte da biblioteca alvo em C para leitura, manipulação, impressão e minificação de JSON.
Ela também inclui arquivos de fuzzing como `fuzzing/cjson_read_fuzzer.c` e sementes iniciais.

A pasta `fuzz4all/fuzz4all` reúne o framework de geração por LLM e os arquivos do experimento.
A configuração de *autoprompting* fica em `config/cjson_autoprompt.yaml`.

O script `scripts/run_cjson.sh` compila cada arquivo `.fuzz` como código C (`-x c`) junto ao `cJSON.c` com sanitizers.
Ele executa cada binário com limite de dois segundos e retorna códigos distintos para sucesso (`0`), erro de compilação (`1`), *crash* ou sanitizer (`99`) e *timeout* (`124`).

O script `scripts/measure_coverage.sh` mede a cobertura de código alcançada no alvo.

---

## Como rodar

Configure o ambiente Python do Fuzz4All e tenha o `clang` instalado com suporte aos sanitizers.
Exporte a chave da API do Gemini no terminal antes de rodar, e defina `CJSON_DIR` apenas se o `cJSON` estiver fora do caminho padrão.

```bash
export GEMINI_API_KEY="sua_chave_aqui"
export CJSON_DIR="/caminho/para/cJSON" # opcional
Clone o repositório e entre na pasta do experimento para gerar o conjunto piloto.

Bash
git clone [https://github.com/MizaelGbb/fuzzer-tests.git](https://github.com/MizaelGbb/fuzzer-tests.git)
cd fuzzer-tests/fuzz4all/fuzz4all

rm -rf outputs/cjson_piloto && python Fuzz4All/fuzz.py \
  --config config/cjson_autoprompt.yaml main_with_config \
  --folder outputs/cjson_piloto \
  --batch_size 5 \
  --model_name gemini/gemini-3.5-flash-lite \
  --target "$PWD/scripts/run_cjson.sh"
Ainda dentro de fuzz4all/fuzz4all, avalie os arquivos .fuzz gerados com scripts/run_cjson.sh e meça a cobertura de código ao final.

Bash
SCRIPT="scripts/run_cjson.sh"
ok=0; comp_err=0; crash_err=0; timeout_err=0

for f in outputs/cjson_piloto/*.fuzz; do
  "$SCRIPT" "$f" 2>/tmp/cjson_last_err.txt
  rc=$?
  case $rc in
    0)   ((ok++)) ;;
    1)   ((comp_err++)) ;;
    99)  ((crash_err++)); echo "CRASH ($f):"; cat /tmp/cjson_last_err.txt ;;
    124) ((timeout_err++)); echo "TIMEOUT: $f" ;;
  esac
done

echo "OK: $ok \vert{} Erro compilacao (1):$comp_err | Crash/Sanitizer (99): $crash_err \vert{} Timeout (124):$timeout_err"
bash scripts/measure_coverage.sh
EOF
