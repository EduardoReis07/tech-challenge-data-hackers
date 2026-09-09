# Dicionário de dados — Camada Silver

Gerado a partir de `notebooks/02_transformacao.ipynb`. Três tabelas, todas
particionadas por `ano` (inteiro: 2023, 2024, 2025). `silver_perfil_profissional`
(múltipla escolha de cargo/perfil) ainda não está implementada — ver nota no final.

## `silver_respondentes`

Grão: um registro por respondente por edição.

| Coluna | Tipo | Descrição | Nulo |
|---|---|---|---|
| `id_respondente` | string | Identificador único do respondente na edição. | Não deve ocorrer. |
| `genero` | string | Gênero autodeclarado. Consistente entre as 3 edições. | Possível (não obrigatório no formulário). |
| `senioridade` | string | Nível de senioridade. 2025-2026 tem uma categoria a mais (`Especialista/Staff+`) que as edições anteriores não têm. Use esta coluna para descrever a estrutura de **uma** edição isolada (ex.: pirâmide de senioridade); para comparar entre edições, use `senioridade_comparavel`. | Estrutural: nulo quando `situacao_trabalho` indica desempregado/estudante/acadêmico. |
| `senioridade_comparavel` | string | `senioridade` com qualquer valor contendo `"Especialista"` reagrupado em `"Sênior"`, para permitir comparação direta entre as 3 edições (ex.: evolução de mediana salarial por senioridade ao longo do tempo). | Mesmo padrão de `senioridade`. |
| `situacao_trabalho` | string | Situação de trabalho atual. Rótulos consistentes entre as 3 edições. | Raro. |
| `faixa_salarial` | string | Faixa de remuneração mensal (13 faixas fixas). Valores fora do catálogo original foram corrigidos (erro de digitação na fonte). | Estrutural: nulo para quem não está empregado. |
| `faixa_salarial_ponto_medio` | int | Ponto médio numérico da faixa. **Estimativa**, não o salário real — usar com essa ressalva em médias/medianas. Faixa aberta superior (`Acima de R$ 40.001/mês`) usa valor arbitrário. | Segue os nulos de `faixa_salarial`. |
| `cargo_atual` | string | `COALESCE(Cargo Atual, Cargo como Gestor)`. O questionário roteia cargo para dois campos por resposta a `atua_como_gestor`: quem responde "não" preenche `Cargo Atual`; quem responde "sim" preenche `Cargo como Gestor` (ex.: "Gerente/Head", "Diretor/VP", "Sócio ou C-level") em vez de `Cargo Atual`. Sem o coalesce, `cargo_atual` fica nulo para 100% dos gestores nas 3 edições. A pesquisa também mudou a taxonomia de `Cargo Atual` entre 2023-2024 e as edições seguintes — 3 opções existiam só em 2023-2024 (`Economista`, `Analista de Inteligência de Mercado`, `DBA/Administrador de Banco de Dados`). A reconciliação do desmembramento `Engenheiro de Dados`/`Arquiteto de Dados` (opção única em 2023-2024, separada a partir de 2024-2025) é feita na camada Gold (`03_criacao_camada_gold.ipynb`, seção 2.1). | Estrutural, para quem não está empregado na área. `senioridade` continua nula para gestores mesmo após o coalesce — a pesquisa não pergunta nível de senioridade a quem se identifica como gestor, então gestores ainda não sobrevivem ao filtro de `gold_estrutura_mercado` (ver notas no `consultas_gold.sql`). |
| `atua_como_gestor` | boolean | Se a pessoa atua como gestor. Padronizado para booleano (fonte tinha `"0"/"1"` em 2023-2024/2025-2026 e `"TRUE"/"FALSE"` em 2024-2025). Também define o roteamento de `ai_generativa_prioridade` e das perguntas de adoção de IA na origem: gestores respondem a versão da seção 3, os demais a versão da seção 4 (ver `silver_adocao_ia`). | Possível. |
| `uf_onde_mora` | string | UF de residência (sigla). Rótulos consistentes entre as 3 edições. | Possível. |
| `regiao_onde_mora` | string | Região de residência. Rótulos consistentes entre as 3 edições. | Possível. |
| `vive_no_brasil` | string | Se o respondente vive no Brasil. | Possível. |
| `modelo_trabalho_atual` | string | Modelo de trabalho atual (remoto/híbrido/presencial). Rótulos consistentes entre as 3 edições. | Possível. |
| `modelo_trabalho_ideal` | string | Modelo de trabalho considerado ideal pelo respondente. Rótulos consistentes entre as 3 edições. | Possível. |
| `ai_generativa_prioridade` | string | Nível de prioridade da IA generativa/LLM na empresa, na visão do gestor (5 categorias, incluindo "não sei opinar"). Redação da opção "Mais ou menos" foi unificada entre edições (mesma resposta, texto diferente na fonte). | Estrutural: alta proporção de nulo (~80%) — só gestores respondem. |
| `usa_ia_individual` | boolean | Se o respondente usa alguma solução de IA Generativa/Copilot no trabalho (gratuita, paga, paga pela empresa, ou estilo Copilot), independente do cargo. `true` se qualquer uma dessas 4 formas de uso estiver marcada, `false` se só a opção "não uso" estiver marcada. | `null` quando a pergunta não foi exibida ao respondente (mesma lógica de pulo de `ai_generativa_prioridade`, população complementar). |
| `ai_resultados_negocio_llm` | string | Se a empresa já está tendo resultado de negócio com projetos de IA Generativa/LLM, na visão do gestor (5 categorias, de "ainda não começamos" a "em produção gerando resultado"). | Só existe em 2025-2026 — `null` nas outras 2 edições (pergunta não existia na fonte, não é dado faltando). |
| `edicao` | string | Edição da pesquisa por extenso (`"2023-2024"` etc.), preservada do particionamento do Bronze. | Não ocorre. |
| `ano` | int | Ano de referência da edição (2023/2024/2025), derivado de `edicao`. Coluna de partição. | Não ocorre. |

## `silver_tecnologias`

Grão: um registro por respondente/edição/tecnologia **selecionada** (resultado de unpivot
das colunas binárias — só aparecem linhas onde a opção foi marcada).

| Coluna | Tipo | Descrição |
|---|---|---|
| `id_respondente` | string | Identificador do respondente. |
| `ano` | int | Ano de referência. Coluna de partição. |
| `pergunta_mae` | string | Pergunta de origem (ex: "Quais das linguagens listadas abaixo você utiliza no trabalho?"). |
| `tecnologia` | string | Rótulo legível da opção selecionada (ex: "Python", "Azure (Microsoft)"), normalizado — sem o prefixo de código de pergunta que 2024-2025/2025-2026 trazem na fonte (ex: fonte `"4.g.10_Datomic"` → coluna `"Datomic"`). Sem essa normalização o mesmo valor de `tecnologia` não bate entre edições e comparações ano a ano (evolução, o que mais cresceu/caiu) não encontram correspondência. |

Cobre 10 grupos de múltipla escolha do tema Tecnologias (linguagens, cloud, BI, ETL,
bancos de dados/fontes de dados). Uma pessoa aparece em múltiplas linhas por
`pergunta_mae` quando seleciona mais de uma opção.

## `silver_adocao_ia`

Grão: um registro por respondente/edição/opção **selecionada**, mesmo padrão de
`silver_tecnologias`.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id_respondente` | string | Identificador do respondente. |
| `ano` | int | Ano de referência. Coluna de partição. |
| `pergunta_mae` | string | `"Tipo de uso de IA Generativa/LLM na empresa"` ou `"Motivos para não usar IA Generativa/LLM na empresa"`. |
| `opcao_selecionada` | string | Rótulo legível da opção marcada, normalizado (mesmo tratamento de prefixo de `silver_tecnologias`). |

`"Tipo de uso..."` combina duas perguntas de origem que são mutuamente exclusivas por
respondente na fonte: a versão do gestor (seção 3) e a versão geral (seção 4),
roteadas por `atua_como_gestor` — mesma pergunta, mesmas 8 opções, dois públicos.
`"Motivos para não usar..."` só é perguntada a gestores, sem par na seção geral —
ausência de linha para um não-gestor não é erro, é lógica de pulo do formulário.

## `silver_perfil_profissional` — não implementada

`notebooks/02_transformacao.ipynb` (seção "Escopo e próximos passos") confirma que os
grupos de múltipla escolha de "Cargo / Perfil Profissional" ainda não foram incluídos.
Não é necessária para responder "quais perfis profissionais são mais valorizados" com
os dados atuais — `gold_estrutura_mercado` já cobre isso via `cargo_atual` +
`senioridade` + `faixa_salarial_ponto_medio` (ver `notebooks/06_visualizacao_perfis_valorizados.ipynb`).
Seguiria o mesmo padrão de `silver_tecnologias`/`silver_adocao_ia` quando implementada.

## `gold_adocao_ia` e `gold_adocao_ia_detalhe`

Geradas em `03_criacao_camada_gold.ipynb`. `gold_adocao_ia`: métricas de valor único
(`ai_generativa_prioridade`, `usa_ia_individual`, `ai_resultados_negocio_llm`) em
formato longo (`ano`, `metrica`, `categoria`, `qtd`, `total_respondeu`, `pct`) —
categorias originais preservadas, sem simplificação para binário. População:
`silver_respondentes` excluindo desempregados, sem o filtro das 6 dimensões centrais
de `gold_estrutura_mercado` — esse filtro zeraria as métricas de visão do gestor
(gestores não sobrevivem a ele, ver nota de `cargo_atual` acima).
`gold_adocao_ia_detalhe`: tipo de uso e motivos de não uso, mesmo formato de
`gold_tecnologias_adocao`.

## Notas gerais

- As 3 tabelas são geradas por `notebooks/02_transformacao.ipynb`, que só lê
  `data/bronze/` — nenhuma delas depende da planilha de-para em tempo de execução.
- Nenhum nulo é preenchido automaticamente em nenhuma tabela. A distinção entre "não
  aplicável" (lógica de pulo do formulário) e "não informado" (resposta genuinamente
  ausente) deve ser feita na camada Gold, cruzando com `situacao_trabalho` e
  `atua_como_gestor` quando relevante.
