# Roteiro — Tech Challenge (State of Data Brasil)

## Contexto do desafio
Consultoria de dados apoiando uma Instituição Financeira que quer expandir sua área de Dados, Analytics e IA. Base: pesquisa **State of Data Brasil** (Data Hackers + Bain).

**Escopo de dados definido:** 3 edições (mínimo obrigatório do desafio):
- 2023–2024
- 2024–2025
- 2025–2026

**Entregáveis obrigatórios:**
1. Material executivo (PPT/PDF) com DataViz + Storytelling
2. Diagrama de arquitetura AWS (Draw.io, incluído no material executivo)
3. Scripts/notebooks organizados (Spark/PySpark e/ou SQL)

**Ferramentas obrigatórias:** AWS Academy Lab, Draw.io, S3, Glue Jobs, camadas Bronze/Silver/Gold, Glue Notebook ou Athena, Spark.

---

## Decisões de arquitetura

### Camadas
- **Bronze**: dado bruto, como veio do CSV, sem remover colunas nem tratar nulos. Só adicionar metadados de ingestão (ano da pesquisa, data de carga, arquivo origem). Convertido para Parquet, particionado por `ano=`. Garante rastreabilidade até a fonte original.
- **Silver**: reconciliação entre os 4 anos (schema unificado via mapeamento de-para), tratamento de nulos, padronização de categorias, correção de tipos.
- **Gold**: tabelas agregadas já no formato que responde às perguntas de negócio (ex: remuneração por senioridade, adoção de IA por região).

### Protótipo local antes da AWS
Estratégia validada: **desenvolver e validar local primeiro, migrar depois.**
- **PySpark local** (`jupyter/pyspark-notebook` via Docker) para prototipar as transformações Bronze→Silver→Gold. Esse código migra quase 1:1 para Glue Jobs (que também roda PySpark).
- **DuckDB** para consultar os Parquets locais como se fosse Athena (Athena não é um banco tradicional — consulta arquivos direto no S3 via SQL, DuckDB simula esse comportamento localmente).
- Evita gastar as horas limitadas do AWS Academy Lab testando lógica de tratamento.
- **Não montar** um banco/data warehouse tipo Postgres — não reflete como o Athena funciona de verdade.

---

## Fase 1 — Entendimento e reconciliação

1. Confirmar os 4 arquivos CSV baixados (2022-23, 2023-24, 2024-25, 2025-26) e inspecionar estrutura de cada um (nº de colunas, nomes, tipos).
2. Montar planilha "de-para": para cada pergunta-chave do desafio, mapear a coluna correspondente em cada ano:
   - Gênero / diversidade
   - Senioridade
   - Tecnologias utilizadas
   - Remuneração
   - Região
   - Modelo de trabalho (remoto/híbrido/presencial)
   - Uso/adoção de IA
   - Cargo/perfil profissional
3. Definir escopo final de colunas — não é necessário usar 100% das perguntas de cada survey, só o que sustenta a narrativa.

## Fase 2 — Protótipo local (Docker)

4. Subir Jupyter + PySpark local; carregar os 4 CSVs como Bronze (Parquet particionado por `ano=`, sem alteração de conteúdo).
5. Escrever o job Silver: aplicar mapeamento de-para, unificar schema, tratar nulos, padronizar categorias.
6. Escrever os jobs Gold: uma ou mais tabelas agregadas por tema (ex: `gold_remuneracao_por_senioridade`, `gold_adocao_ia`, `gold_diversidade_genero`, `gold_tecnologias_por_regiao`).
7. Validar com DuckDB rodando as queries que responderão as perguntas do desafio.
8. Gerar primeiros gráficos (matplotlib/seaborn) para checar se os dados fazem sentido.

## Fase 3 — Migração para AWS

9. Subir os CSVs brutos no S3 (bucket/prefixo `bronze/`).
10. Recriar os jobs Silver/Gold como Glue Jobs (código PySpark já pronto do protótipo local).
11. Rodar Glue Crawler para catalogar Silver e Gold no Glue Data Catalog.
12. Validar as consultas no Athena (mesmas queries já testadas no DuckDB).

## Fase 4 — Entregáveis finais

13. Diagrama de arquitetura no Draw.io: S3 (Bronze/Silver/Gold) → Glue Jobs → Glue Data Catalog → Athena → consumo analítico.
14. Consolidar notebooks/scripts organizados: ingestão, tratamento, transformação, catalogação, consultas.
15. Montar material executivo (PPT/PDF) respondendo às 7 perguntas do desafio:
    - Como está estruturado o mercado brasileiro de Dados?
    - Quais perfis profissionais são mais valorizados?
    - Cenário de diversidade de gênero?
    - Tecnologias com maior adoção?
    - Índice de adoção de IA e impacto?
    - Diferenças por região, senioridade, modelo de trabalho?
    - Oportunidades e desafios para empresas que investem em Dados/IA?

---

## Pontos em aberto / próximos passos
- [ ] Validar estrutura real de cada um dos 4 CSVs (nomes de colunas, formato de nulos, encoding)
- [ ] Montar a planilha de-para (Fase 1, passo 2)
- [ ] Definir se as 4 bases têm volume/qualidade suficiente para tratamento igual, ou se alguma precisa de regra especial