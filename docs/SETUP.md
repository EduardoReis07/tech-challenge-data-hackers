# Setup local — PySpark + Jupyter

> Este documento é referenciado pelo [README principal](../README.md). Todos os comandos
> abaixo assumem que você está na **raiz do repositório**, não em `docs/`.

## Estrutura do projeto

```
project/
├── Dockerfile
├── docker-compose.yml
├── notebooks/        → seus .ipynb (00_inspecao, Bronze, Silver, Gold, exploração)
├── src/               → funções PySpark reutilizáveis (.py), fáceis de importar nos notebooks
├── reports/           → artefatos de análise (ex: inventario_colunas.xlsx) — não é dado de pipeline
└── data/
    ├── raw/            → os 3 CSVs originais do State of Data
    ├── bronze/         → parquet particionado por ano=, sem tratamento
    ├── silver/         → schema unificado, nulos tratados
    └── gold/            → tabelas agregadas para responder as perguntas de negócio
```

### `notebooks/00_inspecao_csvs.ipynb`

Notebook de execução única (Fase 1 do roteiro): lê os 3 CSVs de `data/raw/`, detecta
encoding/separador de cada um, infere tipo semântico de cada coluna (numérico, data,
categórica, texto livre), calcula % de nulos e gera `reports/inventario_colunas.xlsx`
— a base pronta pra você montar a planilha de-para (Fase 1, passo 2).

Como as funções não são reaproveitadas em outro lugar do pipeline, ficaram todas dentro
do próprio notebook em vez de um módulo em `src/`.

**Por que volumes e não copiar o código pra dentro da imagem?**
Se você usasse `COPY` no Dockerfile pra colocar os notebooks dentro da imagem, qualquer
edição feita lá dentro (ou fora) exigiria rebuild pra sincronizar, e você perderia o trabalho
ao remover o container. Com **bind mount** (o `volumes:` do compose), a pasta do seu host e a
pasta dentro do container são literalmente a mesma coisa — o que você salva no Jupyter aparece
no seu `notebooks/` local instantaneamente, e vice-versa. Isso é o que se recomenda para
desenvolvimento (imagem fica genérica/reutilizável; só os dados e o código mudam).

O `Dockerfile` aqui só existe pra adicionar `duckdb` e as libs de gráfico por cima da imagem
oficial — se você não precisasse de nada além do que já vem em `jupyter/pyspark-notebook`,
nem precisaria de Dockerfile, bastaria apontar `image: jupyter/pyspark-notebook:latest`
direto no compose.

## Como usar

1. Coloque os 3 CSVs baixados dentro de `data/raw/`.

2. Suba o container (primeira vez builda a imagem):
```bash
docker compose up --build
```

Nas próximas vezes, só:
```bash
docker compose up
```

3. Abra `http://localhost:8888` no navegador (sem token, é ambiente local).

4. Dentro do Jupyter, seus notebooks salvos em `notebooks/` já estão persistidos no host —
   pode fechar o container, subir de novo depois, que continua tudo lá.

5. Pra rodar em background e liberar o terminal:
```bash
docker compose up -d
```

6. Pra derrubar:
```bash
docker compose down
```

## Caminhos dentro do container

Como os volumes mapeiam para dentro de `/home/jovyan/work/`, dentro dos notebooks você
referencia os dados assim:

```python
# Ler os CSVs raw
df = spark.read.option("header", True).csv("data/raw/Final Dataset - State of Data 2025-2026 - Kaggle.csv")

# Gravar Bronze particionado por ano
df.write.mode("overwrite").partitionBy("ano").parquet("data/bronze/")

# Ler no DuckDB pra simular Athena
import duckdb
duckdb.sql("SELECT * FROM read_parquet('data/gold/**/*.parquet') LIMIT 10").show()
```

Funções reutilizáveis (ex: o mapeamento de-para, funções de padronização de categoria)
podem morar em `src/transformacoes.py` e serem importadas no notebook com:

```python
import sys
sys.path.append("../src")  # se o notebook estiver em notebooks/
from transformacoes import padronizar_senioridade
```

## Migração futura pra AWS (Fase 3 do roteiro)

O código PySpark escrito aqui roda quase 1:1 como Glue Job — a diferença principal é trocar
os paths locais (`data/bronze/`) por paths S3 (`s3://seu-bucket/bronze/`) e usar
`glueContext` no lugar da `SparkSession` pura. Vale já escrever as funções de transformação
de forma que recebam o path como parâmetro, pra facilitar essa troca depois.
