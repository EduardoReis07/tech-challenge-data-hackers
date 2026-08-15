FROM jupyter/pyspark-notebook:latest

USER root

# Libs extras que o roteiro exige: DuckDB (simula o Athena localmente)
# + pandas/matplotlib/seaborn para os primeiros gráficos + pyarrow para Parquet
RUN pip install --no-cache-dir \
    duckdb \
    pandas \
    matplotlib \
    seaborn \
    pyarrow \
    chardet \
    openpyxl

# Volta pro usuário padrão da imagem (boa prática de segurança)
USER ${NB_UID}

WORKDIR /home/jovyan/work
