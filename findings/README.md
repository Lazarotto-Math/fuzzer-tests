# Triagem de Falhas, Crashes e Timeouts (`findings/`)

Esta pasta isola **em camada separada** todos os programas, entradas, logs de sanitizers (ASan/UBSan) e análises de causa raiz coletados durante o experimento comparativo entre **Fuzz4All** e **LibFuzzer** no `cJSON` (v1.7.19), sem alterar os scripts base nem misturar com saídas temporárias (`outputs/`).

## Estrutura

- `findings/fuzz4all_raw/` — Artefatos brutos copiados automaticamente pelo `evaluate_fuzz4all.sh`:
  - `crashes/`: arquivos `.c` e logs `.asan_ubsan.log` que retornaram código `99`.
  - `timeouts/`: arquivos `.c` que excederam o limite de 2s (`124`).
- `findings/libfuzzer_raw/` — Artefatos (`crash-*`, `timeout-*`, `leak-*`, `oom-*`) e logs de reprodução do LibFuzzer.
- `findings/confirmed_bugs/` — Apenas falhas **confirmadas na biblioteca `cJSON`** após triagem manual, com reprodutor mínimo, comando exato de compilação/execução e análise de causa raiz.

## Critérios de Triagem

Cada ocorrência deve ser classificada em uma das categorias abaixo:

1. **Bug real no `cJSON`**: falha de memória, UB, crash ou comportamento inválido disparado respeitando o contrato da API do `cJSON`.
2. **Erro de uso da API / teste gerado (falso positivo do LLM)**: ex. `double free` no código gerado, buffer menor que o tamanho passado, ponteiro `NULL` desreferenciado no `main()`, etc.
3. **Timeout esperado / complexidade**: loop infinito no teste gerado ou entrada sintética com aninhamento/processamento acima de 2s.
