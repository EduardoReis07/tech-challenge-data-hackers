<div align="center">

# State of Data Brasil — Tech Challenge

### Diagnóstico do mercado brasileiro de Dados, Analytics e IA para apoiar a expansão de área de uma Instituição Financeira

![Python](https://img.shields.io/badge/Python-3.11-blue?logo=python&logoColor=white)
![PySpark](https://img.shields.io/badge/PySpark-Spark_3.x-E25A1C?logo=apachespark&logoColor=white)
![DuckDB](https://img.shields.io/badge/DuckDB-local_Athena-FFF000?logo=duckdb&logoColor=black)
![Jupyter](https://img.shields.io/badge/Jupyter-Notebook-F37626?logo=jupyter&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)

![AWS S3](https://img.shields.io/badge/AWS-S3-569A31?logo=amazons3&logoColor=white)
![AWS Glue](https://img.shields.io/badge/AWS-Glue-8C4FFF?logo=amazonaws&logoColor=white)
![Athena](https://img.shields.io/badge/AWS-Athena-8C4FFF?logo=amazonaws&logoColor=white)
![Draw.io](https://img.shields.io/badge/Draw.io-Arquitetura-F08705?logo=diagramsdotnet&logoColor=white)
![Status](https://img.shields.io/badge/status-em_desenvolvimento-yellow)

</div>

---

## Guia rápido de navegação
</div>

Este README funciona como o **hub técnico do projeto**. Resume o cenário, a estratégia
e aponta onde cada parte da entrega pode ser encontrada.

1. **Cenário e problema de negócio:** [abaixo](#cenário-e-problema-de-negócio)
2. **Perguntas que o projeto responde:** [abaixo](#perguntas-de-negócio)
3. **Estratégia da solução (camadas, protótipo local → AWS):** [abaixo](#estratégia-da-solução)
4. **Roteiro completo, fase a fase:** [`docs/roteiro-tech-challenge.md`](docs/roteiro-tech-challenge.md)
5. **Setup do ambiente local (Docker/Jupyter/PySpark):** [`docs/SETUP.md`](docs/SETUP.md)
6. **Estrutura do repositório:** [abaixo](#estrutura-do-repositório)

---

## Cenário e problema de negócio

Este projeto simula um trabalho real de consultoria: atuamos como **especialistas em
Big Data & Analytics** de uma consultoria estratégica de dados, contratada por uma
**Instituição Financeira de grande porte** que quer expandir sua área de Dados,
Analytics e Inteligência Artificial.

Antes de investir em contratação, capacitação e tecnologia, o cliente precisa entender
**como está o mercado brasileiro de profissionais de dados hoje** — quem são esses
profissionais, quais tecnologias dominam, como o mercado remunera por senioridade e
região, e o quanto IA já está sendo adotada no dia a dia.

A fonte escolhida é a pesquisa **State of Data Brasil** (Data Hackers + Bain), que reúne
desde 2021 dados sobre formação, experiência, remuneração, tecnologias, modelo de
trabalho e adoção de IA dos profissionais de dados no Brasil — mas, como em qualquer
projeto real de Analytics, **os dados chegam brutos** e precisam passar por um pipeline
completo de ingestão, tratamento e disponibilização antes de virarem resposta de negócio.

**O desafio, portanto, tem duas frentes que precisam se conectar:**

- Construir um **pipeline de engenharia de dados em nuvem** (ingestão → camadas →
  catalogação → consulta analítica).
- Produzir uma **análise executiva com storytelling** que responda, com evidências, às
  perguntas estratégicas do cliente.

### Perguntas de negócio

O material executivo final precisa responder:

- Como está estruturado o mercado brasileiro de Dados?
- Quais perfis profissionais são mais valorizados pelo mercado?
- Qual é o cenário de diversidade de gênero nas carreiras de dados?
- Quais tecnologias apresentam maior adoção entre os profissionais?
- Qual é o índice de adoção de Inteligência Artificial e seu impacto?
- Existem diferenças relevantes entre regiões, senioridades ou modelos de trabalho?
- Quais oportunidades e desafios existem para empresas que querem investir em Dados e IA?

### Escopo de dados

Usamos as **3 edições mais recentes** disponíveis da pesquisa (mínimo exigido pelo
desafio):

| Edição   | Papel               |
| ---------- | ------------------- |
| 2023–2024 | escopo obrigatório |
| 2024–2025 | escopo obrigatório |
| 2025–2026 | escopo obrigatório |

---

## Estratégia da solução

### Arquitetura de dados em camadas

```
S3 (raw) → Bronze → Silver → Gold → Glue Data Catalog → Athena → consumo analítico
```

- **Bronze** — dado bruto, exatamente como veio do CSV (sem remover colunas, sem tratar
  nulos). Só ganha metadados de ingestão (ano da pesquisa, data de carga, arquivo
  origem) e é convertido para Parquet particionado por `ano=`, garantindo
  rastreabilidade até a fonte.
- **Silver** — reconciliação entre as edições: schema unificado via mapeamento
  de-para, tratamento de nulos, padronização de categorias e correção de tipos.
- **Gold** — tabelas agregadas já no formato que responde às perguntas de negócio
  (ex: remuneração por senioridade, adoção de IA por região).

O diagrama completo da arquitetura AWS (Draw.io) faz parte do material executivo final.

### Por que prototipar local antes da AWS

Em vez de desenvolver direto no AWS Academy Lab — que tem horas limitadas — a estratégia
é **validar tudo localmente primeiro e migrar depois**:

- **PySpark local** (`jupyter/pyspark-notebook` via Docker) prototipa as transformações
  Bronze → Silver → Gold. Esse código roda quase 1:1 quando migrado para Glue Jobs
  (que também executa PySpark por baixo).
- **DuckDB** consulta os Parquets locais simulando o comportamento do Athena — que não é
  um banco tradicional, e sim um motor de consulta direto sobre arquivos no S3. Por
  isso, propositalmente, **não montamos** um banco relacional (tipo Postgres) local:
  isso não refletiria como o Athena funciona de verdade.

Essa abordagem evita gastar as horas limitadas do AWS Academy Lab testando lógica de
tratamento, e faz a migração para a nuvem (Fase 3) ser majoritariamente uma troca de
paths locais por paths `s3://`.

### Status atual

- [X] Levantamento dos 3 CSVs da pesquisa
- [X] Setup do ambiente local (Docker + Jupyter + PySpark)
- [X] Inspeção estrutural dos CSVs (colunas, tipos, nulos, encoding) — `notebooks/00_inspecao_csvs.ipynb`
- [ ] Planilha de-para entre as edições
- [ ] Jobs Bronze → Silver → Gold (protótipo local)
- [ ] Validação das queries no DuckDB
- [ ] Migração para S3 + Glue Jobs + Glue Crawler
- [ ] Validação no Athena
- [ ] Diagrama de arquitetura (Draw.io)
- [ ] Material executivo (PPT/PDF) com DataViz e storytelling

Roteiro fase a fase completo em [`docs/roteiro-tech-challenge.md`](docs/roteiro-tech-challenge.md).

---

## Estrutura do repositório

```
.
├── README.md                          → você está aqui
├── docker-compose.yml
├── Dockerfile
├── docs/
│   ├── roteiro-tech-challenge.md      → roteiro fase a fase do desafio
│   └── SETUP.md                       → como subir o ambiente local
├── notebooks/
│   └── 00_inspecao_csvs.ipynb         → Fase 1: inspeção estrutural dos CSVs
├── src/                                → funções PySpark reutilizáveis entre notebooks
├── reports/                            → artefatos de análise (ex: inventário de colunas)
└── data/
    ├── raw/                            → os 3 CSVs originais do State of Data
    ├── bronze/                         → Parquet particionado por ano=, sem tratamento
    ├── silver/                         → schema unificado, nulos tratados
    └── gold/                           → tabelas agregadas para as perguntas de negócio
```

---

## Como rodar

```bash
# 1. coloque os 3 CSVs em data/raw/
# 2. suba o ambiente
docker compose up --build
# 3. abra http://localhost:8888
```

Instruções detalhadas (volumes, permissões, caminhos dentro do container) em
[`docs/SETUP.md`](docs/SETUP.md).

---

## Entregáveis obrigatórios do desafio

1. Material executivo (PPT/PDF) com DataViz e Storytelling
2. Diagrama de arquitetura AWS (Draw.io), incluído no material executivo
3. Scripts/notebooks organizados (Spark/PySpark e/ou SQL), cobrindo ingestão,
   tratamento, transformação, catalogação e consultas analíticas
