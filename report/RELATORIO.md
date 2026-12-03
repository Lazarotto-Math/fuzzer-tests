# Relatório Comparativo de Fuzzing no `cJSON`: Fuzz4All vs. LibFuzzer

**Biblioteca alvo:** `cJSON` v1.7.19 (`cJSON/cJSON.c` e `cJSON/cJSON.h`)  
**Compilador e sanitizers:** `Ubuntu clang 18.1.3`, `-g -O1 -fsanitize=address,undefined`  
**Instrumentação de cobertura:** `llvm-profdata 18.1.3` + `llvm-cov 18.1.3` (`-fprofile-instr-generate -fcoverage-mapping`)  
**Ambiente reprodutível:** Container Docker `cjson-fuzz-bench` (`ubuntu:24.04`)

---

## 1. Resumo Executivo

Este relatório apresenta uma comparação experimental entre **Fuzz4All** (geração de programas de teste em C guiada por LLM via API Gemini `gemini-3.5-flash-lite`) e **LibFuzzer** (fuzzing guiado por cobertura baseado em mutação de entradas) sobre a biblioteca **`cJSON` v1.7.19**, ambos avaliados sob orçamento temporal equivalente (~3 minutos de execução) com `AddressSanitizer` (ASan), `UndefinedBehaviorSanitizer` (UBSan) e *timeout* de 2 segundos por execução.

### Principais resultados comprovados

- **Produtividade e velocidade de execução**: o **LibFuzzer** executou **4.519.209** entradas em `184s` (~24,5 mil exec/s; corpus final de 659 entradas), enquanto o **Fuzz4All** gerou **60 programas C** em `172s` (mais `209s` de compilação e avaliação com sanitizers), atingindo **88,33% de compilação válida** (53/60 programas compilados e executados com sucesso).
- **Cobertura de código em `cJSON.c` (`llvm-cov`)**: o **Fuzz4All superou o LibFuzzer em todas as quatro métricas**, com destaque expressivo em **funções (+28,32 pp)** e **regiões (+9,26 pp)**:
  - **Linhas**: Fuzz4All **45,96%** (1053/2291) vs. LibFuzzer **41,95%** (961/2291) → **+4,02 pp**
  - **Regiões**: Fuzz4All **55,91%** (918/1642) vs. LibFuzzer **46,65%** (766/1642) → **+9,26 pp**
  - **Funções**: Fuzz4All **55,75%** (63/113) vs. LibFuzzer **27,43%** (31/113) → **+28,32 pp**
  - **Branches**: Fuzz4All **45,35%** (478/1054) vs. LibFuzzer **44,50%** (469/1054) → **+0,85 pp**
- **Complementaridade comprovada**: enquanto o **Fuzz4All** atingiu **36 funções exclusivas** (construção, consulta, mutação, duplicação, comparação e impressão pré-alocada da API), o **LibFuzzer** atingiu **4 funções exclusivas** de casos extremos do parser/minificador (`parse_hex4`, `utf16_literal_to_utf8`, `skip_oneline_comment` e `skip_multiline_comment`). Juntas, as duas abordagens cobrem **67/113 funções (59,29%)**.
- **Falhas, crashes e bugs reais**: **nenhuma das ferramentas disparou *crash*, alerta de ASan/UBSan (`99`) ou *timeout* (`124`)** na versão madura `cJSON 1.7.19` durante a rodada oficial.

---

## 2. Metodologia Experimental

### 2.1 Configuração do Alvo e Ambiente
- **Alvo**: `cJSON` v1.7.19 (`2.291` linhas instrumentáveis, `1.642` regiões, `113` funções e `1.054` *branches* em `cJSON.c`).
- **Compilação com sanitizers**: ambos os fluxos utilizam `clang 18.1.3` com `-g -O1 -fsanitize=address,undefined` (adicionando `-fsanitize=fuzzer` para o LibFuzzer).
- **Limite por execução**: `2s` em ambos (`timeout 2s` em `scripts/run_cjson.sh` e `-timeout=2` em `scripts/run_libfuzzer.sh`).
- **Coleta padronizada de cobertura**:
  - **LibFuzzer**: o corpus final (659 entradas) foi reexecutado com `-runs=0` em binário instrumentado (`cjson_libfuzzer_cov`), gerando `cJSON/libfuzzer.profdata`.
  - **Fuzz4All**: os 53 programas compiláveis foram executados contra `libcjson_cov.so` (instrumentada isoladamente para evitar conflito de escrita nos `.profraw`), consolidados em `fuzz4all.profdata` via `llvm-profdata merge -sparse`.
  - Ambos os perfis foram avaliados exclusivamente sobre `/workspace/cJSON/cJSON.c` via `llvm-cov report` e `llvm-cov export`.

### 2.2 Orçamento e Parâmetros das Rodadas Oficiais

| Parâmetro | Fuzz4All | LibFuzzer |
| --- | --- | --- |
| Script de execução | `Fuzz4All/fuzz.py` + `scripts/evaluate_fuzz4all.sh` | `scripts/run_libfuzzer.sh --time 180` |
| Modelo / Engine | `gemini/gemini-3.5-flash-lite` (`temperature=1.0`, `batch_size=5`, `prompt_strategy=2`) | LibFuzzer (`-fork=1`, entropic schedule, seed `1962392014`) |
| Entradas / Referência | `config/documentation/c/cjson.md` + autoprompting | 14 sementes (`cJSON/fuzzing/inputs/`) + dicionário (`json.dict`, 37 entradas) |
| Orçamento configurado | 60 programas `.fuzz` | `180s` (`-max_total_time=180`) |
| Duração real (geração/fuzzing) | `172s` (geração) + `209s` (avaliação ASan/UBSan) | `184s` |
| Timeout por unidade | `2s` | `2s` |

### 2.3 Ameaças à Validade e Diferença de Superfície de API
Uma distinção metodológica central deve ser considerada na interpretação dos resultados:
- O harness oficial do LibFuzzer ([cjson_read_fuzzer.c](../cJSON/fuzzing/cjson_read_fuzzer.c)) exercita **apenas leitura, impressão e minificação** (`cJSON_ParseWithOpts`, `cJSON_Print`, `cJSON_PrintUnformatted`, `cJSON_PrintBuffered`, `cJSON_Minify` e `cJSON_Delete`), utilizando os 4 primeiros bytes da entrada como *flags*.
- O **Fuzz4All** não depende de harness fixo: ele gera programas C autônomos (`int main(void)`) que invocam livremente toda a superfície da API documentada em `cjson.md` (criação, mutação, busca, duplicação, comparação e impressão pré-alocada), mas ao custo de latência da API do LLM, compilação individual por arquivo e taxa não nula de erros de compilação.

---

## 3. Resultados Quantitativos Comprovados

### 3.1 Execução, Validade e Ocorrências de Falha

| Métrica | Fuzz4All | LibFuzzer |
| --- | --- | --- |
| Tempo real de geração / fuzzing | `172s` | `184s` |
| Tempo de avaliação com ASan/UBSan | `209s` (compilação + execução dos 60 `.fuzz`) | Incluso nos `184s` |
| Casos gerados / Execuções totais | `60` programas C | `4.519.209` execuções (~24.560 exec/s) |
| Corpus final retido | `53` programas válidos | `659` entradas (a partir de 14 sementes) |
| Taxa de compilação válida | `53/60` (`88,33%`) | N/A (binário único) |
| Execuções OK (`0`) | `53` (`88,33%` do total; `100%` dos compiláveis) | `4.519.209` (`100%`) |
| Erros de compilação (`1`) | `7` (`11,67%`) | `0` |
| Crashes / Alertas ASan/UBSan (`99`) | `0` | `0` |
| Timeouts 2s (`124`) | `0` | `0` |
| OOMs / Memory Leaks | `0` | `0` |
| Bugs reais confirmados no `cJSON` | `0` | `0` |

> **Observação comparativa com o piloto inicial**: na execução piloto anterior do Fuzz4All (30 programas), foram registrados 24 OK (80,0%), 3 erros de compilação (10,0%) e 3 timeouts (10,0%). Na rodada oficial (60 programas), com a integração corrigida do `target.py`/`C.py` e autoprompting ativo via `gemini-3.5-flash-lite`, a taxa de programas válidos subiu para **88,33%** (53/60) com **0 timeouts**.

### 3.2 Cobertura de Código em `cJSON.c` (`llvm-cov`)

Dados extraídos diretamente de `report/coverage_comparison.md` (gerado por `scripts/compare_coverage.py` a partir dos JSONs oficiais do `llvm-cov`):

| Métrica (`llvm-cov`) | Fuzz4All | LibFuzzer | Diferença (F4A − LF) |
| --- | --- | --- | --- |
| **Linhas** | `1053 / 2291` (**45,96%**) | `961 / 2291` (**41,95%**) | **+4,02 pp** |
| **Regiões** | `918 / 1642` (**55,91%**) | `766 / 1642` (**46,65%**) | **+9,26 pp** |
| **Funções** | `63 / 113` (**55,75%**) | `31 / 113` (**27,43%**) | **+28,32 pp** |
| **Branches** | `478 / 1054` (**45,35%**) | `469 / 1054` (**44,50%**) | **+0,85 pp** |

### 3.3 Cobertura por Função e Complementaridade (`cJSON.c`)

- **Total de funções em `cJSON.c`**: `113`
- **Cobertas por ambos**: `27` (`23,89%`)
- **Exclusivas do Fuzz4All**: `36` (`31,86%`)
- **Exclusivas do LibFuzzer**: `4` (`3,54%`)
- **União (Fuzz4All ∪ LibFuzzer)**: `67 / 113` (**59,29%**)
- **Não cobertas por nenhum**: `46` (`40,71%` — majoritariamente variantes auxiliares como `cJSON_CreateIntArray`, `cJSON_CreateFloatArray`, `cJSON_AddRawToObject`, `cJSON_InsertItemInArray`, `cJSON_InitHooks`, etc.)

**Funções cobertas apenas pelo Fuzz4All (36):**  
`add_item_to_array`, `add_item_to_object`, `cJSON_strdup`, `case_insensitive_strcmp`, `get_array_item`, `get_object_item`, `replace_item_in_object`, `suffix_object`, `cJSON_AddBoolToObject`, `cJSON_AddItemToArray`, `cJSON_AddItemToObject`, `cJSON_AddStringToObject`, `cJSON_Compare`, `cJSON_CreateBool`, `cJSON_CreateNumber`, `cJSON_CreateString`, `cJSON_DeleteItemFromObject`, `cJSON_DetachItemFromObject`, `cJSON_DetachItemViaPointer`, `cJSON_Duplicate`, `cJSON_Duplicate_rec`, `cJSON_GetArrayItem`, `cJSON_GetArraySize`, `cJSON_GetObjectItem`, `cJSON_GetObjectItemCaseSensitive`, `cJSON_IsArray`, `cJSON_IsNumber`, `cJSON_IsString`, `cJSON_Parse`, `cJSON_ParseWithLength`, `cJSON_PrintPreallocated`, `cJSON_ReplaceItemInObject`, `cJSON_ReplaceItemInObjectCaseSensitive`, `cJSON_ReplaceItemViaPointer`, `cJSON_SetNumberHelper`, `cJSON_SetValuestring`.

**Funções cobertas apenas pelo LibFuzzer (4):**  
`parse_hex4`, `utf16_literal_to_utf8`, `skip_oneline_comment`, `skip_multiline_comment`.

**Análise crítica dessa diferença:**
1. O **Fuzz4All** domina a **largura de API** (*API breadth*): em apenas 53 programas válidos, acionou todo o ciclo de vida de manipulação de árvores JSON (criação, consulta, substituição, remoção, clonagem e comparação), explicando o salto de `+28,32 pp` em funções.
2. O **LibFuzzer** domina a **profundidade de entrada** (*input depth*): mesmo restrito ao harness de leitura/impressão/minificação, suas 4,5 milhões de mutações alcançaram praticamente a mesma cobertura de *branches* (`44,50%` vs. `45,35%`) e atingiram caminhos complexos de decodificação de escapes Unicode UTF-16 (`\uXXXX` e pares substitutos em `parse_hex4` / `utf16_literal_to_utf8`) e remoção de comentários (`//` e `/* ... */` em `cJSON_Minify`) que os programas sintéticos do LLM não exploraram.

---

## 4. Triagem de Falhas, Crashes e Erros de Compilação

### 4.1 Crashes, Sanitizers (`99`) e Timeouts (`124`)

| Origem | Crashes / ASan / UBSan (`99`) | Timeouts 2s (`124`) | Bugs reais confirmados no `cJSON` |
| --- | :---: | :---: | :---: |
| Fuzz4All (60 programas) | `0` | `0` | `0` |
| LibFuzzer (4.519.209 execuções) | `0` | `0` | `0` |

A ausência de crashes na `cJSON v1.7.19` é coerente com o fato de a biblioteca ser continuamente testada no **OSS-Fuzz** há anos com o próprio harness `cjson_read_fuzzer.c`. Nenhum artefato de crash ou timeout foi gerado em `findings/fuzz4all_raw/` ou `outputs/libfuzzer_baseline/artifacts/`.

### 4.2 Diagnóstico dos 7 Erros de Compilação do Fuzz4All (`11,67%`)

A inspeção direta das mensagens do `clang` nos 7 arquivos que retornaram código `1` revelou padrões claros de geração do LLM (`temperature=1.0`):

| Arquivo | Erro reportado pelo `clang` | Categoria |
| --- | --- | --- |
| `0.fuzz` | `use of undeclared identifier 'c1JSON_True'` | Alucinação de constante booleana (`cJSON_True`) |
| `11.fuzz` | `use of undeclared identifier 'cBool'` | Alucinação de tipo booleano (`cJSON_bool`) |
| `30.fuzz` | `use of undeclared identifier 'c1true'`, `'c1bool'` | Alucinação de tipo/constante booleana |
| `31.fuzz` | `call to undeclared library function 'cbrt'` | Falta de `#include <math.h>` |
| `35.fuzz` | `use of undeclared identifier 'c1stTrue'` | Alucinação de constante booleana (`cJSON_True`) |
| `55.fuzz` | `use of undeclared identifier 'c_boolean'` | Alucinação de tipo booleano (`cJSON_bool`) |
| `59.fuzz` | `use of undeclared identifier 'c_boolean'` | Alucinação de tipo booleano (`cJSON_bool`) |

**Achado relevante**: **6 dos 7 erros de compilação (85,7%)** foram pequenas distorções de nomes de tipos/constantes booleanas do `cJSON` (`cJSON_bool`, `cJSON_True`) decorrentes da alta temperatura (`temperature=1.0`). Nenhum erro foi estrutural grave de sintaxe C.

---

## 5. Conclusões, Limitações e Próximos Passos

### Conclusões
1. **As abordagens são fortemente complementares**: o **Fuzz4All** atingiu maior cobertura global em `cJSON.c` (**55,75% funções**, **55,91% regiões**, **45,96% linhas**, **45,35% branches**) sem exigir escrita manual de novos harnesses, enquanto o **LibFuzzer** alcançou profundidade muito superior na superfície do parser/minificador (**4,5 milhões de execuções** em 3 minutos, cobrindo decodificação UTF-16 e comentários que o LLM não atingiu).
2. **Custo por execução e escalabilidade**: o LibFuzzer tem custo computacional marginal próximo de zero após a compilação (~24,5 mil exec/s), ao passo que o Fuzz4All depende de chamadas à API do LLM e compilação individual por caso de teste (`172s` de geração + `209s` de avaliação para 60 programas), mas compensa em produtividade para cobrir rapidamente funções diversas da API.
3. **Robustez da biblioteca alvo**: a `cJSON v1.7.19` manteve zero alertas de ASan/UBSan e zero timeouts em ambas as abordagens sob o orçamento testado.

### Limitações Observadas
- O harness oficial do LibFuzzer (`cjson_read_fuzzer.c`) não cobre APIs de criação, mutação, duplicação e comparação, o que limita seu teto de cobertura de funções frente ao Fuzz4All.
- O experimento foi executado em uma rodada de ~3 minutos por ferramenta; campanhas de longa duração (horas) podem ampliar ainda mais a cobertura de *branches* e expor falhas raras.
- A temperatura `1.0` no Fuzz4All aumentou a diversidade, mas causou 6 erros triviais de nomenclatura de tipos booleanos (`c_boolean`, `cBool`, `c1JSON_True`).

### Próximos Passos Recomendados
1. **Abordagem híbrida**: usar o Fuzz4All para gerar novos harnesses ou sementes ricas de API e alimentar o LibFuzzer para exploração profunda em alta velocidade.
2. **Ajuste de prompt/temperatura no Fuzz4All**: incluir explicitamente `cJSON_bool`, `cJSON_True`, `cJSON_False` nas regras de `cjson.md` e testar `temperature=0.7` com validação *on-the-fly* (`otf: True`) para elevar a compilação válida acima de 95% e incentivar casos extremos de UTF-16 e comentários.
3. **Teste de regressão em versão vulnerável histórica**: repetir o mesmo pipeline em uma versão anterior do `cJSON` com CVEs conhecidos para medir comparativamente o tempo até detecção (*time-to-bug*) de cada ferramenta.
