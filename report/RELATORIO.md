# Relatório Comparativo de Fuzzing no `cJSON`: Fuzz4All vs. LibFuzzer

> **Status**: Estrutura pronta — aguardando execução oficial dos experimentos para preenchimento com evidências comprovadas.

---

## 1. Resumo Executivo

Este relatório apresenta uma comparação científica entre **Fuzz4All** (geração de programas de teste em C guiada por LLM via API Gemini) e **LibFuzzer** (fuzzing guiado por cobertura baseado em mutação de entradas) aplicados à biblioteca **`cJSON` v1.7.19**. Ambas as abordagens foram compiladas com `clang` sob `AddressSanitizer` e `UndefinedBehaviorSanitizer` (`-fsanitize=address,undefined`) e avaliadas quanto a taxa de compilação/execução, *crashes*/alertas de sanitizers, *timeouts*, cobertura de código (`llvm-cov`) e triagem de bugs reais.

---

## 2. Metodologia Experimental

### 2.1 Biblioteca Alvo e Ambiente
- **Alvo**: `cJSON` v1.7.19 (`cJSON/cJSON.c` e `cJSON/cJSON.h`).
- **Compilador e Sanitizers**: `clang` (ambiente Docker `ubuntu:24.04`), `-g -O1 -fsanitize=address,undefined` (com `-fsanitize=fuzzer` adicional para o LibFuzzer).
- **Instrumentação de Cobertura**: `-fprofile-instr-generate -fcoverage-mapping` consolidada via `llvm-profdata` e `llvm-cov` exclusivamente sobre `cJSON.c`.
- **Timeout por execução**: 2 segundos em ambos os fluxos (`timeout 2s` no `run_cjson.sh` e `-timeout=2` no `run_libfuzzer.sh`).

### 2.2 Definição do Orçamento e Configuração
- **Fuzz4All**:
  - Modelo LLM: `[A PREENCHER]`
  - Configuração: `config/cjson_autoprompt.yaml` + `config/documentation/c/cjson.md`
  - Orçamento executado: `[A PREENCHER — nº de programas e tempo real de relógio]`
- **LibFuzzer**:
  - Harness: `cJSON/fuzzing/cjson_read_fuzzer.c`
  - Sementes iniciais: 14 entradas em `cJSON/fuzzing/inputs/` + dicionário `cJSON/fuzzing/json.dict`
  - Orçamento executado: `[A PREENCHER — tempo equivalente de relógio]`

### 2.3 Ameaças à Validade e Diferença de Superfície de API
- O harness oficial do LibFuzzer (`cjson_read_fuzzer.c`) exercita exclusivamente o núcleo de leitura, impressão e minificação (`cJSON_ParseWithOpts`, `cJSON_Print*`, `cJSON_Minify`).
- O Fuzz4All gera programas C completos capazes de acionar funções adicionais da API (`cJSON_Create*`, `cJSON_AddItem*`, `cJSON_Detach*`, `cJSON_Replace*`, `cJSON_Duplicate`, `cJSON_Compare`), porém com maior custo por caso de teste (latência da API do LLM + compilação por arquivo) e risco de gerar código inválido ou com erros de uso da API.

---

## 3. Resultados Quantitativos Comprovados

### 3.1 Execução, Validade e Falhas

| Métrica | Fuzz4All | LibFuzzer |
| --- | --- | --- |
| Duração real (s) | `[A PREENCHER]` | `[A PREENCHER]` |
| Casos gerados / Execuções totais | `[A PREENCHER]` | `[A PREENCHER]` |
| Taxa de compilação válida | `[A PREENCHER]` | N/A (binário único) |
| Execuções OK (`0`) | `[A PREENCHER]` | `[A PREENCHER]` |
| Crashes / Alertas ASan/UBSan (`99`) | `[A PREENCHER]` | `[A PREENCHER]` |
| Timeouts 2s (`124`) | `[A PREENCHER]` | `[A PREENCHER]` |
| Bugs reais confirmados no `cJSON` | `[A PREENCHER]` | `[A PREENCHER]` |

### 3.2 Cobertura de Código em `cJSON.c` (`llvm-cov`)

> _Preenchido automaticamente por `scripts/compare_coverage.py` após a execução de `measure_coverage.sh`._

| Métrica (`llvm-cov`) | Fuzz4All | LibFuzzer | Diferença (F4A - LF) |
| --- | --- | --- | --- |
| Linhas | `[A PREENCHER]` | `[A PREENCHER]` | `[A PREENCHER]` |
| Regiões | `[A PREENCHER]` | `[A PREENCHER]` | `[A PREENCHER]` |
| Funções | `[A PREENCHER]` | `[A PREENCHER]` | `[A PREENCHER]` |
| Branches | `[A PREENCHER]` | `[A PREENCHER]` | `[A PREENCHER]` |

---

## 4. Triagem de Falhas, Crashes e Timeouts

Todas as ocorrências brutas estão arquivadas em `findings/` com reprodutores e logs completos dos sanitizers.

| ID | Origem | Tipo (`99`/`124`) | Classificação | Resumo / Causa Raiz | Reprodutor |
| --- | --- | --- | --- | --- | --- |
| `[A PREENCHER]` | — | — | — | — | — |

---

## 5. Conclusões, Limitações e Próximos Passos

- **Conclusões principais**: `[A PREENCHER COM BASE NOS DADOS]`
- **Limitações observadas**: `[A PREENCHER]`
- **Próximos passos**: `[A PREENCHER]`
