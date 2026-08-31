# Dicionário de dados — Camada Silver

Gerado a partir de `notebooks/02_transformacao.ipynb`. Três tabelas, todas particionadas
por `ano` (inteiro: 2023, 2024, 2025).

## `silver_respondentes`

Grão: um registro por respondente por edição.

| Coluna | Tipo | Descrição | Nulo |
|---|---|---|---|
| `id_respondente` | string | Identificador único do respondente na edição. | Não deve ocorrer. |
| `genero` | string | Gênero autodeclarado. Consistente entre as 3 edições. | Possível (não obrigatório no formulário). |
| `senioridade` | string | Nível de senioridade. 2025-2026 tem uma categoria a mais (`Especialista/Staff+`) que as edições anteriores não têm — ver `senioridade_comparavel`. | Estrutural: nulo quando `situacao_trabalho` indica desempregado/estudante/acadêmico. |
| `senioridade_comparavel` | string | `senioridade` com `Especialista/Staff+` reagrupado em `Sênior`, para permitir comparação direta entre as 3 edições. | Mesmo padrão de `senioridade`. |
| `situacao_trabalho` | string | Situação de trabalho atual. Rótulos consistentes entre as 3 edições. | Raro. |
| `faixa_salarial` | string | Faixa de remuneração mensal (13 faixas fixas). Valores fora do catálogo original foram corrigidos (erro de digitação na fonte). | Estrutural: nulo para quem não está empregado. |
| `faixa_salarial_ponto_medio` | int | Ponto médio numérico da faixa. **Estimativa**, não o salário real — usar com essa ressalva em médias/medianas. Faixa aberta superior (`Acima de R$ 40.001/mês`) usa valor arbitrário. | Segue os nulos de `faixa_salarial`. |
| `cargo_atual` | string | Cargo atual. A pesquisa mudou a taxonomia entre 2023-2024 e as edições seguintes (ver `cargo_atual_comparavel`) — 3 opções existiam só em 2023-2024 (`Economista`, `Analista de Inteligência de Mercado`, `DBA/Administrador de Banco de Dados`). | Estrutural, para quem não está empregado na área. |
| `cargo_atual_comparavel` | string | `cargo_atual` com as categorias `Engenheiro de Dados/Data Engineer/Data Architect` e `Arquiteto de Dados/Data Architect` (2024-2025/2025-2026) reagrupadas na categoria única de 2023-2024. As 3 opções exclusivas de 2023-2024 permanecem como estão — não têm equivalente nas edições seguintes. | Mesmo padrão de `cargo_atual`. |
| `funcao_atuacao` | string | Área de atuação (Ciência de Dados, Engenharia de Dados, Gestor, Análise de Dados etc.). Rótulos consistentes entre as 3 edições. | Possível. |
| `atua_como_gestor` | boolean | Se a pessoa atua como gestor. Padronizado para booleano (fonte tinha `"0"/"1"` em 2023-2024/2025-2026 e `"TRUE"/"FALSE"` em 2024-2025). | Possível. |
| `uf_onde_mora` | string | UF de residência (sigla). Rótulos consistentes entre as 3 edições. | Possível. |
| `regiao_onde_mora` | string | Região de residência. Rótulos consistentes entre as 3 edições. | Possível. |
| `vive_no_brasil` | string | Se o respondente vive no Brasil. | Possível. |
| `modelo_trabalho_atual` | string | Modelo de trabalho atual (remoto/híbrido/presencial). Rótulos consistentes entre as 3 edições. | Possível. |
| `modelo_trabalho_ideal` | string | Modelo de trabalho considerado ideal pelo respondente. Rótulos consistentes entre as 3 edições. | Possível. |
| `ai_generativa_prioridade` | string | Nível de prioridade da IA generativa/LLM na empresa. Redação da opção "Mais ou menos" foi unificada entre edições (mesma resposta, texto diferente na fonte). | Estrutural: alta proporção de nulo (~80%), não é dado faltando — pergunta não se aplica a quem não tem contexto para responder. |
| `edicao` | string | Edição da pesquisa por extenso (`"2023-2024"` etc.), preservada do particionamento do Bronze. | Não ocorre. |
| `ano` | int | Ano de referência da edição (2023/2024/2025), derivado de `edicao`. Coluna de partição. | Não ocorre. |

## `silver_tecnologias`

Grão: um registro por respondente/edição/tecnologia **selecionada** (resultado de unpivot
das colunas binárias — só aparecem linhas onde a opção foi marcada).

| Coluna | Tipo | Descrição |
|---|---|---|
| `id_respondente` | string | Identificador do respondente. |
| `ano` | int | Ano de referência. Coluna de partição. |
| `pergunta_mae` | string | Pergunta de origem (ex: "Quais das linguagens listadas abaixo você utiliza no trabalho?"). O texto da pergunta varia entre edições para o mesmo assunto — normalizar antes de agregar por tema se for comparar entre anos. |
| `tecnologia` | string | Rótulo legível da opção selecionada (ex: "Python", "Azure (Microsoft)"). |

Cobre 10 grupos de múltipla escolha do tema Tecnologias (linguagens, cloud, BI, ETL,
bancos de dados/fontes de dados). Uma pessoa aparece em múltiplas linhas por
`pergunta_mae` quando seleciona mais de uma opção.

## `silver_perfil_profissional`

Grão: um registro por respondente/edição/opção **selecionada**, mesmo padrão de
`silver_tecnologias`.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id_respondente` | string | Identificador do respondente. |
| `ano` | int | Ano de referência. Coluna de partição. |
| `pergunta_mae` | string | Pergunta de origem: papéis no time de dados, responsabilidades como gestor, ou desafios como gestor. Texto varia entre edições (2023-2024 usa a pergunta por extenso; 2024-2025/2025-2026 usam um slug curto) — normalizar antes de comparar entre anos. |
| `opcao_selecionada` | string | Rótulo legível da opção marcada. |

Só respondentes que atuam como gestor (ou que têm o papel correspondente) têm linhas nos
grupos de responsabilidades/desafios de gestor — ausência de linha não significa erro, é
lógica de pulo do formulário.

## Notas gerais

- Todas as 3 tabelas são geradas por `notebooks/02_transformacao.ipynb`, que só lê
  `data/bronze/` — nenhuma delas depende da planilha de-para em tempo de execução.
- Nenhum nulo é preenchido automaticamente em nenhuma tabela. A distinção entre "não
  aplicável" (lógica de pulo do formulário) e "não informado" (resposta genuinamente
  ausente) deve ser feita na camada Gold, cruzando com `situacao_trabalho` e
  `atua_como_gestor` quando relevante.
