# Fuzzing Comparativo no `cJSON`: Fuzz4All vs. LibFuzzer

Experimento científico comparando duas abordagens de *fuzzing* na biblioteca em C **`cJSON` (v1.7.19)**:

- **Fuzz4All (LLM)**: gera programas C completos chamando a API do `cJSON` via API do **Gemini** (interface compatível com OpenAI).
- **LibFuzzer (linha de base)**: executa *fuzzing* guiado por cobertura por mutação de entradas sobre o harness oficial `cJSON/fuzzing/cjson_read_fuzzer.c`.

Todos os testes são compilados com `clang` + **`AddressSanitizer`** e **`UndefinedBehaviorSanitizer`** (`-fsanitize=address,undefined`), usando o mesmo *timeout* de **2 segundos por execução** e a mesma métrica padronizada de cobertura via **`llvm-cov`** em `cJSON.c`.

---

## Estrutura do repositório

```text
fuzzer-tests/
├── Dockerfile                              # Ambiente Linux reprodutível (clang 18, llvm-cov, LibFuzzer, Python)
├── cJSON/                                  # Biblioteca alvo (v1.7.19) + harness, sementes e dicionário JSON
│   ├── cJSON.c / cJSON.h
│   └── fuzzing/
│       ├── cjson_read_fuzzer.c             # Harness do LibFuzzer
│       ├── inputs/                         # 14 sementes iniciais
│       └── json.dict                       # Dicionário de tokens JSON
├── fuzz4all/fuzz4all/                      # Framework Fuzz4All + scripts do experimento
│   ├── config/
│   │   ├── cjson_autoprompt.yaml           # Configuração do Fuzz4All (modelo, nº de programas, batch_size)
│   │   └── documentation/c/cjson.md        # Documentação da API fornecida ao LLM
│   ├── Fuzz4All/                           # Código Python do Fuzz4All (com suporte a Gemini e target C)
│   └── scripts/
│       ├── run_libfuzzer.sh                # 1) Compila e roda a linha de base LibFuzzer + perfil de cobertura
│       ├── run_cjson.sh                    # Oráculo: compila um .fuzz com ASan+UBSan, roda (2s) e classifica
│       ├── evaluate_fuzz4all.sh            # 2) Avalia todos os .fuzz, gera CSV/resumo e separa crashes/timeouts
│       ├── measure_coverage.sh             # 3) Mede cobertura (llvm-cov) do Fuzz4All e LibFuzzer lado a lado
│       └── compare_coverage.py             # 4) Gera tabela Markdown + funções exclusivas de cada fuzzer
├── findings/                               # Camada separada para triagem de crashes, timeouts e bugs reais
│   └── README.md                           # Regras de triagem (bug real no cJSON vs. erro de uso da API)
└── report/
    └── RELATORIO.md                        # Template do relatório científico final
```

---

## Pré-requisitos

1. **Docker** instalado e em execução (Docker Desktop no Windows/macOS ou Docker Engine no Linux).
   - Não é necessário instalar `clang`, `llvm`, WSL ou dependências Python na sua máquina — tudo roda dentro do container.
2. **Chave da API do Gemini** (`GEMINI_API_KEY`) — necessária apenas para rodar a etapa do **Fuzz4All**.

---

## Passo a passo para executar o experimento

### Passo 1 — Clonar o repositório e construir a imagem Docker

Execute na raiz do repositório (só precisa rodar o `docker build` uma vez):

```bash
git clone https://github.com/MizaelGbb/fuzzer-tests.git
cd fuzzer-tests
docker build -t cjson-fuzz-bench .
```

> A imagem instala `clang 18`, `llvm-cov`, `llvm-profdata`, `libclang-rt-18-dev` (ASan, UBSan e LibFuzzer) e as dependências Python do Fuzz4All.

---

### Passo 2 — Executar a linha de base com LibFuzzer

Escolha o tempo da execução em segundos com `--time` (ex.: `300` para 5 minutos).

**Linux / macOS (Bash):**
```bash
docker run --rm -v "$PWD:/workspace" cjson-fuzz-bench \
  bash /workspace/fuzz4all/fuzz4all/scripts/run_libfuzzer.sh --time 300
```

**Windows (PowerShell):**
```powershell
docker run --rm -v "${PWD}:/workspace" cjson-fuzz-bench `
  bash /workspace/fuzz4all/fuzz4all/scripts/run_libfuzzer.sh --time 300
```

**O que esse comando faz automaticamente:**
- Compila dois binários a partir de `cJSON.c` + `cjson_read_fuzzer.c` com `-fsanitize=fuzzer,address,undefined`.
- Executa o LibFuzzer com as 14 sementes iniciais, dicionário `json.dict`, *timeout* de 2s por entrada e modo `-fork=1` (continua até o fim do orçamento mesmo encontrando falhas).
- Salva logs, corpus final, artefatos (`crash-*`, `timeout-*`, `leak-*`, `oom-*`) e resumo em `fuzz4all/fuzz4all/outputs/libfuzzer_baseline/`.
- Gera o perfil de cobertura em `cJSON/libfuzzer.profdata` e imprime um resumo imediato do `llvm-cov`.

---

### Passo 3 — Executar a geração de testes com Fuzz4All (Gemini)

Antes de rodar, ajuste (se quiser) a quantidade de programas em `fuzz4all/fuzz4all/config/cjson_autoprompt.yaml` (campo `fuzzing.num`, padrão `30`).

Defina sua `GEMINI_API_KEY` e execute:

**Linux / macOS (Bash):**
```bash
export GEMINI_API_KEY="sua_chave_aqui"

docker run --rm -e GEMINI_API_KEY -e PYTHONPATH=. \
  -v "$PWD:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench \
  bash -c 'rm -rf outputs/cjson_run && python3 Fuzz4All/fuzz.py \
    --config config/cjson_autoprompt.yaml main_with_config \
    --folder outputs/cjson_run \
    --batch_size 5 \
    --model_name gemini/gemini-3.5-flash-lite \
    --target "$PWD/scripts/run_cjson.sh"'
```

**Windows (PowerShell):**
```powershell
$env:GEMINI_API_KEY="sua_chave_aqui"

docker run --rm -e GEMINI_API_KEY -e PYTHONPATH=. `
  -v "${PWD}:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench `
  bash -c 'rm -rf outputs/cjson_run && python3 Fuzz4All/fuzz.py \
    --config config/cjson_autoprompt.yaml main_with_config \
    --folder outputs/cjson_run \
    --batch_size 5 \
    --model_name gemini/gemini-3.5-flash-lite \
    --target "$PWD/scripts/run_cjson.sh"'
```

> Os programas gerados ficam salvos como `0.fuzz`, `1.fuzz`, ... em `fuzz4all/fuzz4all/outputs/cjson_run/`.

---

### Passo 4 — Avaliar os programas do Fuzz4All e separar falhas para triagem

Este script compila e executa todos os `.fuzz` via `scripts/run_cjson.sh` (com ASan + UBSan e *timeout* de 2s), gera estatísticas em CSV/TXT e copia qualquer *crash* ou *timeout* para a pasta separada `findings/`.

**Linux / macOS (Bash):**
```bash
docker run --rm -v "$PWD:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench \
  bash scripts/evaluate_fuzz4all.sh --in outputs/cjson_run
```

**Windows (PowerShell):**
```powershell
docker run --rm -v "${PWD}:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench `
  bash scripts/evaluate_fuzz4all.sh --in outputs/cjson_run
```

#### Significado dos códigos de saída (`run_cjson.sh`)

| Código | Status | Significado | Ação automática |
| :---: | --- | --- | --- |
| `0` | `OK` | Compilou e executou sem erros em < 2s | Contabilizado em `results.csv` |
| `1` | `COMPILE_ERROR` | Código C gerado pelo LLM não compilou | Contabilizado em `results.csv` |
| `99` | `CRASH_OR_SANITIZER` | *Crash* ou alerta de ASan/UBSan | `.c` + log ASan/UBSan copiados para `findings/fuzz4all_raw/crashes/` |
| `124` | `TIMEOUT` | Execução ultrapassou 2 segundos | `.c` copiado para `findings/fuzz4all_raw/timeouts/` |

---

### Passo 5 — Medir e comparar a cobertura de código (`llvm-cov`)

Rode o script de cobertura apontando `FUZZ4ALL_OUT` para a pasta gerada no Passo 3 e `WORK_DIR` para uma pasta persistente dentro de `outputs/`:

**Linux / macOS (Bash):**
```bash
docker run --rm \
  -e FUZZ4ALL_OUT=/workspace/fuzz4all/fuzz4all/outputs/cjson_run \
  -e WORK_DIR=/workspace/fuzz4all/fuzz4all/outputs/coverage_eval \
  -v "$PWD:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench \
  bash scripts/measure_coverage.sh
```

**Windows (PowerShell):**
```powershell
docker run --rm `
  -e FUZZ4ALL_OUT=/workspace/fuzz4all/fuzz4all/outputs/cjson_run `
  -e WORK_DIR=/workspace/fuzz4all/fuzz4all/outputs/coverage_eval `
  -v "${PWD}:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench `
  bash scripts/measure_coverage.sh
```

Em seguida, gere a tabela comparativa em Markdown (linhas, regiões, funções, *branches* e funções cobertas exclusivamente por cada ferramenta):

```bash
docker run --rm -v "$PWD:/workspace" -w /workspace/fuzz4all/fuzz4all cjson-fuzz-bench \
  python3 scripts/compare_coverage.py \
    --fuzz4all-summary outputs/coverage_eval/fuzz4all_coverage.json \
    --libfuzzer-summary outputs/coverage_eval/libfuzzer_coverage.json \
    --fuzz4all-full outputs/coverage_eval/fuzz4all_coverage_full.json \
    --libfuzzer-full outputs/coverage_eval/libfuzzer_coverage_full.json \
    --out /workspace/report/coverage_comparison.md
```

> Os relatórios visuais em HTML linha a linha ficam em `fuzz4all/fuzz4all/outputs/coverage_eval/html_fuzz4all/index.html` e `html_libfuzzer/index.html`.

---

### Passo 6 — Triagem de bugs e consolidação no relatório

1. Inspecione os arquivos coletados em `findings/fuzz4all_raw/` e `fuzz4all/fuzz4all/outputs/libfuzzer_baseline/artifacts/`.
2. Siga os critérios de [findings/README.md](findings/README.md) para separar **bugs reais no `cJSON`** de **erros de uso da API gerados pelo LLM**.
3. Mova apenas reprodutores confirmados (com comando de reprodução, log do sanitizer e análise de causa raiz) para `findings/confirmed_bugs/`.
4. Consolide as tabelas, métricas e conclusões em [report/RELATORIO.md](report/RELATORIO.md).

---

## Boas práticas do grupo (Git e Pull Requests)

- **Não versionar saídas temporárias ou chaves**: `.gitignore` já ignora `outputs/`, `corpus/`, `crashes/`, `*.profraw`, `*.profdata`, `*.log`, binários compilados e arquivos `.env`/`*key*`.
- **O que deve ir para o Git**: scripts, `Dockerfile`, documentação, reprodutores triados em `findings/` e o relatório final em `report/`.
- **Não alterar `scripts/run_cjson.sh`** durante a triagem — mantenha o oráculo intacto para preservar a comparabilidade entre rodadas.
