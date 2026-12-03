# Andamento do Projeto — Fuzzing Comparativo no `cJSON`

## Ideia Principal

A ideia principal do projeto é realizar uma **comparação científica de fuzzing na biblioteca `cJSON` (v1.7.19)**, avaliando a geração de casos de teste por LLM via **Fuzz4All** (com API Gemini em interface compatível com OpenAI) contra a linha de base do **LibFuzzer**.

Tudo é compilado com `clang` usando `AddressSanitizer` e `UndefinedBehaviorSanitizer` (`-fsanitize=address,undefined`), sob o mesmo *timeout* de 2 segundos por execução e medição padronizada de cobertura via `llvm-cov`, comparando as duas abordagens quanto a taxa de compilação válida, *crashes* ou alertas de sanitizers, *timeouts*, cobertura de código e eventual identificação e triagem de bugs reais.

---

## O que já temos

- **Repositório estruturado e atualizado no GitHub**:
  - Repositório base (`https://github.com/MizaelGbb/fuzzer-tests.git`) e fork de trabalho (`https://github.com/Lazarotto-Math/fuzzer-tests.git`, commit `d8139ba — Fixing Bugs + Docker`), com `.gitignore` saneado (sem artefatos residuais e ignorando saídas temporárias, perfis `.profraw`/`.profdata`, binários compilados e chaves).
- **Código-fonte alvo e base de fuzzing**:
  - Pasta `cJSON/` com a biblioteca v1.7.19 em C, harness oficial `fuzzing/cjson_read_fuzzer.c`, dicionário `fuzzing/json.dict` e 14 sementes iniciais em `fuzzing/inputs/`.
- **Ambiente reprodutível via Docker (validado com smoke-check)**:
  - `Dockerfile` baseado em `ubuntu:24.04` contendo `clang 18.1.3`, `llvm-cov 18.1.3`, `llvm-profdata 18.1.3`, `libclang-rt-18-dev` (ASan, UBSan e LibFuzzer) e dependências Python do Fuzz4All (PyTorch CPU-only, `transformers`, `openai`, `rich`, `click`, `PyYAML`).
  - Smoke-check aprovado dentro do container `cjson-fuzz-bench`: compilação de `cJSON.c` + `cjson_read_fuzzer.c` com `-fsanitize=fuzzer,address,undefined -fprofile-instr-generate -fcoverage-mapping`, verificação sintática de todos os scripts e importação completa dos módulos do `Fuzz4All`.
- **Pipeline do Fuzz4All restaurado, corrigido e pronto para rodar**:
  - Pasta `fuzz4all/fuzz4all/Fuzz4All/target/` restaurada (havia sido ignorada anteriormente pela regra `target/` do `.gitignore` interno) e exceção `!Fuzz4All/target/` adicionada.
  - `Fuzz4All/target/target.py` e `Fuzz4All/target/C/C.py` integrados ao autoprompting via Gemini (`api_request.py`), ao wrapper `scripts/run_cjson.sh` (códigos `0`, `1`, `99` e `124`) e ao filtro da API `cJSON`.
  - Scripts `scripts/run_cjson.sh` (oráculo base intacto) e `scripts/evaluate_fuzz4all.sh` (avaliação em lote com geração de `results.csv`, `summary.txt` e cópia automática de crashes/timeouts para a camada de triagem).
  - Execução piloto já validada anteriormente (30 programas gerados: 24 OK, 3 erros de compilação e 3 timeouts).
- **Pipeline da linha de base com LibFuzzer pronto para rodar**:
  - Script `scripts/run_libfuzzer.sh` implementado para compilar os binários de fuzzing e de cobertura, executar o LibFuzzer com sementes + dicionário + `-timeout=2` + `-fork=1` (continuando até o fim do orçamento e salvando todos os artefatos) e gerar automaticamente `cJSON/libfuzzer.profdata`, `summary.txt` e relatório `llvm-cov`.
- **Fluxo padronizado de cobertura e comparação**:
  - `scripts/measure_coverage.sh` corrigido (bug da variável `$base` indefinida resolvido), agora gerando relatórios em texto, HTML, JSON resumido e JSON completo por função para ambos os fuzzers.
  - `scripts/compare_coverage.py` criado para cruzar os resultados do `llvm-cov` e gerar automaticamente a tabela comparativa em Markdown (linhas, regiões, funções, *branches* e funções exclusivas de cada ferramenta).
- **Camada de triagem, template de relatório e documentação para a equipe**:
  - Pasta `findings/` (`findings/README.md`) preparada para isolar reprodutores, logs de sanitizers e classificação de bugs reais vs. erros de uso da API.
  - Template `report/RELATORIO.md` estruturado para consolidar as evidências finais.
  - `README.md` reescrito de forma intuitiva, com passo a passo completo para Linux/macOS (Bash) e Windows (PowerShell), pronto para o Pull Request.

---

## O que falta para continuidade da equipe

### Roteiro de execução (etapas pendentes)

1. **Definir o orçamento oficial das execuções**
   - Estabelecer o tamanho da rodada oficial do **Fuzz4All** (quantidade de programas `.fuzz`, `batch_size` e modelo Gemini) e o tempo equivalente para o **LibFuzzer** (comparação justa por tempo de relógio).
2. **Executar a linha de base com LibFuzzer**
   - Rodar `scripts/run_libfuzzer.sh --time <orcamento>` dentro do container `cjson-fuzz-bench`, registrando execuções totais, exec/s, corpus final, crashes/timeouts e `cJSON/libfuzzer.profdata`.
3. **Executar a rodada oficial do Fuzz4All e classificar os resultados**
   - Gerar os programas `.fuzz` com `Fuzz4All/fuzz.py` usando `GEMINI_API_KEY`.
   - Rodar `scripts/evaluate_fuzz4all.sh` para consolidar `results.csv`, `summary.txt` e separar automaticamente qualquer ocorrência de código `99` (crash/sanitizer) ou `124` (timeout).
4. **Coletar e comparar a cobertura de código nos dois lados**
   - Executar `scripts/measure_coverage.sh` sobre as saídas oficiais e rodar `scripts/compare_coverage.py` para gerar a tabela comparativa e o mapa de funções exclusivas em `cJSON.c`.
5. **Investigar e registrar bugs reais (em camada separada `findings/`)**
   - Triar cada arquivo salvo em `findings/fuzz4all_raw/` e eventuais artefatos do LibFuzzer, separando **bugs reais no `cJSON`** de **erros de uso da API gerados pelo LLM** ou *timeouts* esperados.
   - Documentar reprodutores mínimos, logs completos de ASan/UBSan e análise de causa raiz em `findings/confirmed_bugs/` (isolando eventual patch em branch própria).
6. **Consolidar o relatório final e concluir a entrega**
   - Preencher `report/RELATORIO.md` com todas as métricas comprovadas, tabelas comparativas, análise da diferença de superfície de API entre os harnesses, triagem de falhas, limitações observadas e conclusões finais.
