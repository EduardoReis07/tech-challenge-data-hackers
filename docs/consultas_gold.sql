-- =========================================================================
-- CONSULTAS ATHENA - CAMADA GOLD
-- State of Data Brasil | banco: state_of_data_gold
--
-- PRE-REQUISITOS
--   1. job-03-gold executado com sucesso
--   2. crawler-gold-state-of-data executado (Tables changed = 2)
--   3. Athena > Settings > Manage > Location of query result:
--      s3://datalake-stateofdata-5385569/athena-results/
--   4. Database selecionado no painel esquerdo: state_of_data_gold
--
-- AS DUAS TABELAS
--   gold_estrutura_mercado    1 linha por respondente/edicao.
--                             Todas as colunas da silver_respondentes,
--                             populacao filtrada (sem desempregados, sem
--                             nulo nas 6 dimensoes centrais).
--   gold_tecnologias_adocao   1 linha por tecnologia/edicao, ja agregada.
--                             NAO tem id_respondente - para cruzar tecnologia
--                             com perfil, use silver_tecnologias.
--
-- ano e INTEIRO (2023, 2024, 2025) e e coluna de particao.
-- Filtre por ele sempre que possivel: reduz o volume lido e o custo.
-- NUNCA use CAST(ano AS VARCHAR) no WHERE - isso anula a particao.
--
-- ano=2025 == edicao "2025-2026" (a mais recente). Os nomes de particao vem do
-- ANO_NUMERICO mapeado no notebook 02_transformacao.ipynb: 2023-2024 -> 2023,
-- 2024-2025 -> 2024, 2025-2026 -> 2025. Vale deixar isso explicito na apresentacao,
-- "ano=2025" sozinho nao deixa obvio que e a edicao 2025-2026.
-- =========================================================================
--
-- NOTAS DE VALIDACAO
--   1. BLOCO 2.5 usa "senioridade_comparavel", nao "senioridade" bruta, na comparacao
--      entre edicoes. A edicao 2025-2026 criou a categoria extra "Especialista/Staff+",
--      que nao existe em 2023-2024/2024-2025. Comparar a mediana de "Senior" ano a ano
--      com a coluna bruta sub-representa esse grupo em 2025-2026 e faz parecer queda de
--      remuneracao que e so reclassificacao de rotulo. Os demais blocos que usam
--      "senioridade" olham 1 unica edicao (ano = 2025) e nao tem esse problema - a
--      categoria nova ali e informacao real, nao ruido.
--   2. BLOCO 3 (tecnologias) depende de job-02/job-03 terem sido rodados com a
--      normalizacao de rotulo de "silver_tecnologias" (02_transformacao.ipynb, secao
--      6.1): rotulos de 2024-2025/2025-2026 preservam o codigo da pergunta de origem
--      na fonte (ex.: "4.g.10_Datomic"), 2023-2024 nao ("Datomic") - sem normalizar, a
--      mesma tecnologia nunca bate entre edicoes e os blocos 3.3/3.4/3.5 (evolucao,
--      o que mais cresceu/caiu, tecnologias novas) retornam vazio ou incompleto pra
--      qualquer pergunta fora de 2023-2024, sem erro visivel.
--   3. BLOCO 4 (diversidade de genero) usa gold_estrutura_mercado, que exclui
--      desempregados e qualquer linha com nulo em cargo/senioridade/regiao/modelo de
--      trabalho/faixa salarial/porte de empresa. Correto para "estrutura de mercado";
--      para "diversidade de genero" especificamente, decisao de negocio em aberto se a
--      populacao certa nao seria silver_respondentes (sem esse filtro) - excluir quem
--      esta sem cargo/senioridade definidos pode mascarar parte do cenario.
--   4. BLOCO 5 (adocao de IA) usa gold_adocao_ia e gold_adocao_ia_detalhe (novas
--      tabelas), nao gold_estrutura_mercado - gestores tem 100% de nulo em
--      cargo_atual/senioridade (respondem "Cargo como Gestor", nao "Cargo Atual"; a
--      pesquisa nao pergunta senioridade a quem se identifica como gestor) e nunca
--      sobrevivem ao filtro das 6 dimensoes centrais de gold_estrutura_mercado -
--      usar essa tabela zeraria o bloco de IA inteiro. Categorias originais mantidas
--      sem simplificar para binario (decisao de negocio).
--   5. gold_estrutura_mercado (usada nos blocos 1, 2, 4, 6, 7) exclui 100% dos
--      gestores pelo mesmo gap do item 4 - mesmo com cargo_atual corrigido
--      (02_transformacao.ipynb, secao 4.0), nenhum gestor tem senioridade
--      preenchida, entao nenhum sobrevive ao filtro das 6 dimensoes. Bloco 2 (perfis
--      mais valorizados) e bloco 6.3 (remoto paga mais) nao representam cargos de
--      gestao hoje. Decisao em aberto: se vale excluir "senioridade" da lista de
--      dimensoes obrigatorias quando atua_como_gestor for verdadeiro.
-- =========================================================================


-- =========================================================================
-- BLOCO 0 - CONHECER A BASE (rode estas primeiro)
-- =========================================================================

-- 0.1 Quantos respondentes sobraram em cada edicao.
SELECT ano, COUNT(*) AS respondentes
FROM gold_estrutura_mercado
GROUP BY ano
ORDER BY ano;


-- 0.2 Taxa de retencao Silver -> Gold.
-- Este e O numero a citar na apresentacao quando perguntarem sobre a base.
SELECT
    g.ano,
    s.respondentes AS silver,
    g.respondentes AS gold,
    ROUND(100.0 * g.respondentes / s.respondentes, 1) AS pct_retido
FROM (SELECT ano, COUNT(*) AS respondentes
      FROM gold_estrutura_mercado GROUP BY ano) g
JOIN (SELECT ano, COUNT(*) AS respondentes
      FROM state_of_data_silver.silver_respondentes GROUP BY ano) s
  ON g.ano = s.ano
ORDER BY g.ano;


-- 0.3 Quais perguntas-mae de tecnologia existem em cada edicao.
-- RODE ANTES DO BLOCO 3: o texto exato e o filtro das consultas seguintes.
SELECT ano, pergunta_mae, COUNT(*) AS tecnologias_listadas
FROM gold_tecnologias_adocao
GROUP BY ano, pergunta_mae
ORDER BY ano, pergunta_mae;


-- =========================================================================
-- BLOCO 1 - COMO ESTA ESTRUTURADO O MERCADO
-- =========================================================================

-- 1.1 Distribuicao de cargos na edicao mais recente.
SELECT
    cargo_atual,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM gold_estrutura_mercado
WHERE ano = 2025
GROUP BY cargo_atual
ORDER BY profissionais DESC;


-- 1.2 Evolucao de cada cargo entre as edicoes, em % da base do ano.
-- Comparar percentual, nunca absoluto: as edicoes tem tamanhos diferentes.
SELECT
    cargo_atual,
    ROUND(100.0 * SUM(CASE WHEN ano = 2023 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2023 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2023,
    ROUND(100.0 * SUM(CASE WHEN ano = 2024 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2024 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2024,
    ROUND(100.0 * SUM(CASE WHEN ano = 2025 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2025 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2025
FROM gold_estrutura_mercado
GROUP BY cargo_atual
ORDER BY pct_2025 DESC;


-- 1.3 Piramide de senioridade por edicao.
SELECT
    ano,
    senioridade,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY ano), 1) AS pct_no_ano
FROM gold_estrutura_mercado
GROUP BY ano, senioridade
ORDER BY ano, profissionais DESC;


-- 1.4 Concentracao geografica e porte de empresa, edicao recente.
SELECT
    regiao_onde_mora,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct,
    ROUND(AVG(faixa_salarial_ponto_medio), 0) AS media_salarial_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
GROUP BY regiao_onde_mora
ORDER BY profissionais DESC;


-- 1.5 Setor de atuacao das empresas.
SELECT
    setor,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM gold_estrutura_mercado
WHERE ano = 2025
GROUP BY setor
ORDER BY profissionais DESC
LIMIT 20;


-- =========================================================================
-- BLOCO 2 - PERFIS MAIS VALORIZADOS
--
-- ATENCAO: faixa_salarial_ponto_medio e ESTIMATIVA do centro de cada faixa.
-- A ultima faixa e aberta ("acima de R$ 40.001") e foi cravada em 45.000.
-- Serve para comparar grupos entre si. Nao serve para afirmar "o salario
-- medio do mercado e X".
--
-- Use APPROX_PERCENTILE(coluna, 0.5) - a mediana nao e puxada pela faixa
-- aberta como a media e.
--
-- gold_estrutura_mercado nao inclui cargos de gestao hoje (ver item 5 das notas de
-- validacao, topo do arquivo) - "mais valorizado" abaixo e sobre trilha individual
-- contribuidora, nao inclui Gerente/Head/Diretor/C-level.
-- =========================================================================

-- 2.1 Mediana salarial estimada por cargo, edicao recente.
SELECT
    cargo_atual,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY cargo_atual
HAVING COUNT(*) >= 30          -- descarta grupos pequenos demais
ORDER BY mediana_estimada DESC;


-- 2.2 Cargo x senioridade: onde estao as maiores medianas.
SELECT
    cargo_atual,
    senioridade,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY cargo_atual, senioridade
HAVING COUNT(*) >= 30
ORDER BY mediana_estimada DESC
LIMIT 25;


-- 2.3 Efeito do porte da empresa sobre a remuneracao.
SELECT
    numero_de_funcionarios,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY numero_de_funcionarios
HAVING COUNT(*) >= 30
ORDER BY mediana_estimada DESC;


-- 2.4 Gestao paga mais? (visao incondicional, NAO controlada por senioridade)
-- CORRIGIDO: gold_estrutura_mercado exige senioridade preenchida, e 100% dos gestores
-- tem senioridade nula - a versao anterior desta query nunca retornava nenhuma linha
-- com atua_como_gestor = true. Le silver_respondentes direto, mesmo padrao do bloco 5.2.
SELECT
    atua_como_gestor,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM state_of_data_silver.silver_respondentes
WHERE ano = 2025
  AND situacao_trabalho NOT IN ('Desempregado, buscando recolocação', 'Desempregado e não estou buscando recolocação')
  AND atua_como_gestor IS NOT NULL
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY atua_como_gestor
HAVING COUNT(*) >= 30
ORDER BY atua_como_gestor;


-- 2.5 A mediana por senioridade subiu ou caiu entre as edicoes?
-- CORRIGIDO: usa senioridade_comparavel, nao senioridade bruta. A edicao 2025-2026
-- criou a categoria extra "Especialista/Staff+" (nao existe em 2023-2024/2024-2025) -
-- comparando pela coluna bruta, o grupo "Senior" de 2025-2026 fica artificialmente
-- menor (parte migrou de rotulo pra categoria nova), fazendo a mediana parecer cair
-- mesmo sem queda real de remuneracao. senioridade_comparavel reagrupa
-- "Especialista/Staff+" em "Senior" para as 3 edicoes ficarem comparaveis.
-- Valores nominais, sem correcao pela inflacao - diga isso na apresentacao.
SELECT
    senioridade_comparavel,
    APPROX_PERCENTILE(CASE WHEN ano = 2023 THEN faixa_salarial_ponto_medio END, 0.5) AS mediana_2023,
    APPROX_PERCENTILE(CASE WHEN ano = 2024 THEN faixa_salarial_ponto_medio END, 0.5) AS mediana_2024,
    APPROX_PERCENTILE(CASE WHEN ano = 2025 THEN faixa_salarial_ponto_medio END, 0.5) AS mediana_2025
FROM gold_estrutura_mercado
WHERE faixa_salarial_ponto_medio IS NOT NULL
GROUP BY senioridade_comparavel
ORDER BY senioridade_comparavel;


-- =========================================================================
-- BLOCO 3 - TECNOLOGIAS COM MAIOR ADOCAO
-- =========================================================================

-- 3.1 Top 20 tecnologias por adocao na edicao recente.
SELECT
    pergunta_mae,
    tecnologia,
    qtd_selecionou,
    total_respondentes,
    pct_adocao
FROM gold_tecnologias_adocao
WHERE ano = 2025
ORDER BY pct_adocao DESC
LIMIT 20;


-- 3.2 Ranking dentro de cada categoria - top 5 por pergunta-mae.
SELECT pergunta_mae, tecnologia, pct_adocao
FROM (
    SELECT
        pergunta_mae,
        tecnologia,
        pct_adocao,
        ROW_NUMBER() OVER (PARTITION BY pergunta_mae ORDER BY pct_adocao DESC) AS posicao
    FROM gold_tecnologias_adocao
    WHERE ano = 2025
)
WHERE posicao <= 5
ORDER BY pergunta_mae, pct_adocao DESC;


-- 3.3 Evolucao de uma categoria nas tres edicoes.
-- Troque 'cloud' por outro termo visto na consulta 0.3.
SELECT
    tecnologia,
    MAX(CASE WHEN ano = 2023 THEN pct_adocao END) AS pct_2023,
    MAX(CASE WHEN ano = 2024 THEN pct_adocao END) AS pct_2024,
    MAX(CASE WHEN ano = 2025 THEN pct_adocao END) AS pct_2025
FROM gold_tecnologias_adocao
WHERE LOWER(pergunta_mae) LIKE '%cloud%'
GROUP BY tecnologia
ORDER BY pct_2025 DESC NULLS LAST;


-- 3.4 O que mais cresceu e o que mais caiu entre 2023 e 2025.
-- O INNER JOIN garante que so entram tecnologias presentes nas duas pontas.
SELECT
    a.pergunta_mae,
    a.tecnologia,
    a.pct_adocao                          AS pct_2023,
    b.pct_adocao                          AS pct_2025,
    ROUND(b.pct_adocao - a.pct_adocao, 1) AS variacao_pp
FROM gold_tecnologias_adocao a
JOIN gold_tecnologias_adocao b
  ON a.tecnologia   = b.tecnologia
 AND a.pergunta_mae = b.pergunta_mae
WHERE a.ano = 2023
  AND b.ano = 2025
ORDER BY variacao_pp DESC;


-- 3.5 Tecnologias que so aparecem na edicao mais recente.
-- Sinaliza o que entrou no questionario - e no mercado - recentemente.
SELECT b.pergunta_mae, b.tecnologia, b.pct_adocao
FROM gold_tecnologias_adocao b
LEFT JOIN gold_tecnologias_adocao a
  ON a.tecnologia = b.tecnologia
 AND a.ano = 2023
WHERE b.ano = 2025
  AND a.tecnologia IS NULL
ORDER BY b.pct_adocao DESC;


-- =========================================================================
-- BLOCO 4 - DIVERSIDADE DE GENERO
--
-- Comparar salario por genero SEM controlar senioridade produz numero
-- enganoso: se um grupo esta concentrado em niveis juniores, a diferenca
-- aparece mesmo que nao haja diferenca dentro de cada nivel.
-- Sempre controle por senioridade.
-- =========================================================================

-- 4.1 Composicao de genero por edicao.
SELECT
    ano,
    genero,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY ano), 1) AS pct_no_ano
FROM gold_estrutura_mercado
WHERE genero IS NOT NULL
GROUP BY ano, genero
ORDER BY ano, profissionais DESC;


-- 4.2 Genero por nivel de senioridade - onde esta a base e onde esta o topo.
SELECT
    senioridade,
    genero,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY senioridade), 1) AS pct_no_nivel
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND genero IN ('Masculino', 'Feminino')
GROUP BY senioridade, genero
ORDER BY senioridade, profissionais DESC;


-- 4.3 Mediana salarial por genero, controlando senioridade.
SELECT
    senioridade,
    genero,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND genero IN ('Masculino', 'Feminino')
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY senioridade, genero
HAVING COUNT(*) >= 30
ORDER BY senioridade, genero;


-- 4.4 Genero em posicao de gestao.
-- CORRIGIDO: mesmo motivo do bloco 2.4 - gold_estrutura_mercado nunca tem
-- atua_como_gestor = true (senioridade sempre nula pra esse grupo, dropada pelo
-- filtro das 6 dimensoes). Le silver_respondentes direto.
SELECT
    genero,
    atua_como_gestor,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY genero), 1) AS pct_no_genero
FROM state_of_data_silver.silver_respondentes
WHERE ano = 2025
  AND situacao_trabalho NOT IN ('Desempregado, buscando recolocação', 'Desempregado e não estou buscando recolocação')
  AND genero IN ('Masculino', 'Feminino')
  AND atua_como_gestor IS NOT NULL
GROUP BY genero, atua_como_gestor
ORDER BY genero, atua_como_gestor;


-- =========================================================================
-- BLOCO 5 - ADOCAO DE IA
--
-- gold_adocao_ia: metricas de valor unico (prioridade, uso individual, resultado de
-- negocio), formato longo, categorias originais preservadas. gold_adocao_ia_detalhe:
-- tipo de uso e motivos de nao usar, mesmo padrao de gold_tecnologias_adocao. Ver
-- 03_criacao_camada_gold.ipynb, secoes 4 e 5.
-- =========================================================================

-- 5.1 IA generativa como prioridade, por edicao - 5 categorias originais, sem
-- simplificar para binario. Base = so gestores responderam (ver total_respondentes).
SELECT
    ano,
    categoria AS ai_generativa_prioridade,
    qtd AS respondentes,
    total_respondeu,
    pct AS pct_no_ano
FROM gold_adocao_ia
WHERE metrica = 'Prioridade de IA Generativa na empresa (visão do gestor)'
ORDER BY ano, respondentes DESC;


-- 5.1b Uso individual de IA/Copilot no trabalho, por edicao - base = nao-gestores.
SELECT
    ano,
    categoria AS usa_ia_individual,
    qtd AS respondentes,
    total_respondeu,
    pct AS pct_no_ano
FROM gold_adocao_ia
WHERE metrica = 'Usa IA Generativa/Copilot individualmente no trabalho'
ORDER BY ano, respondentes DESC;


-- 5.1c Resultado de negocio com LLMs - so existe em 2025-2026, nao comparavel com
-- edicoes anteriores. Reportar como categoria solta nessa unica edicao.
SELECT
    categoria AS resultado_negocio_llm,
    qtd AS respondentes,
    total_respondeu,
    pct
FROM gold_adocao_ia
WHERE metrica = 'Resultado de negócio com LLMs (visão do gestor, só 2025-2026)'
ORDER BY pct DESC;


-- 5.2 Prioridade de IA por porte de empresa - quem esta puxando a adocao.
-- Consulta direto em silver_respondentes, nao em gold_estrutura_mercado: gestores tem
-- 100% de nulo em cargo_atual/senioridade (respondem "Cargo como Gestor" em vez de
-- "Cargo Atual", e a pesquisa nao pergunta senioridade a quem se identifica como
-- gestor) e por isso nunca sobrevivem ao filtro das 6 dimensoes centrais de
-- gold_estrutura_mercado - usar essa tabela aqui zeraria o bloco inteiro.
-- numero_de_funcionarios nao depende de cargo/senioridade, entao fica intacto.
SELECT
    numero_de_funcionarios,
    ai_generativa_prioridade,
    COUNT(*) AS respondentes,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY numero_de_funcionarios), 1) AS pct_no_porte
FROM state_of_data_silver.silver_respondentes
WHERE ano = 2025
  AND ai_generativa_prioridade IS NOT NULL
GROUP BY numero_de_funcionarios, ai_generativa_prioridade
ORDER BY numero_de_funcionarios, respondentes DESC;


-- 5.3 Prioridade de IA por setor. Mesmo motivo do bloco 5.2: silver_respondentes, nao
-- gold_estrutura_mercado.
SELECT
    setor,
    COUNT(*) AS respondentes,
    ai_generativa_prioridade,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY setor), 1) AS pct_no_setor
FROM state_of_data_silver.silver_respondentes
WHERE ano = 2025
  AND ai_generativa_prioridade IS NOT NULL
  AND setor IS NOT NULL
GROUP BY setor, ai_generativa_prioridade
HAVING COUNT(*) >= 20
ORDER BY setor, respondentes DESC;


-- 5.4 Tipo de uso de IA Generativa/LLM na empresa - multipla escolha, edicao mais
-- recente. Uma pessoa pode aparecer em mais de uma linha.
SELECT
    opcao_selecionada,
    qtd_selecionou,
    total_respondentes,
    pct_adocao
FROM gold_adocao_ia_detalhe
WHERE pergunta_mae = 'Tipo de uso de IA Generativa/LLM na empresa'
  AND ano = 2025
ORDER BY pct_adocao DESC;


-- 5.5 Motivos para nao usar IA Generativa/LLM na empresa - so gestores respondem.
SELECT
    opcao_selecionada,
    qtd_selecionou,
    total_respondentes,
    pct_adocao
FROM gold_adocao_ia_detalhe
WHERE pergunta_mae = 'Motivos para não usar IA Generativa/LLM na empresa'
  AND ano = 2025
ORDER BY pct_adocao DESC;


-- =========================================================================
-- BLOCO 6 - DIFERENCAS POR REGIAO, SENIORIDADE E MODELO DE TRABALHO
-- =========================================================================

-- 6.1 Modelo de trabalho ao longo das edicoes.
SELECT
    modelo_trabalho_atual,
    ROUND(100.0 * SUM(CASE WHEN ano = 2023 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2023 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2023,
    ROUND(100.0 * SUM(CASE WHEN ano = 2024 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2024 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2024,
    ROUND(100.0 * SUM(CASE WHEN ano = 2025 THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN ano = 2025 THEN 1 ELSE 0 END)) OVER (), 1) AS pct_2025
FROM gold_estrutura_mercado
GROUP BY modelo_trabalho_atual
ORDER BY pct_2025 DESC;


-- 6.2 O que as pessoas tem x o que gostariam de ter.
-- A diagonal e quem esta satisfeito; fora dela, o desalinhamento.
SELECT
    modelo_trabalho_atual,
    modelo_trabalho_ideal,
    COUNT(*) AS profissionais,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY modelo_trabalho_atual), 1) AS pct_no_atual
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND modelo_trabalho_ideal IS NOT NULL
GROUP BY modelo_trabalho_atual, modelo_trabalho_ideal
ORDER BY modelo_trabalho_atual, profissionais DESC;


-- 6.3 Remoto paga mais? Controlando por senioridade.
SELECT
    senioridade,
    modelo_trabalho_atual,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY senioridade, modelo_trabalho_atual
HAVING COUNT(*) >= 30
ORDER BY senioridade, mediana_estimada DESC;


-- 6.4 Regiao x senioridade x salario, tudo numa tabela.
SELECT
    regiao_onde_mora,
    senioridade,
    COUNT(*) AS profissionais,
    APPROX_PERCENTILE(faixa_salarial_ponto_medio, 0.5) AS mediana_estimada
FROM gold_estrutura_mercado
WHERE ano = 2025
  AND faixa_salarial_ponto_medio IS NOT NULL
GROUP BY regiao_onde_mora, senioridade
HAVING COUNT(*) >= 30
ORDER BY regiao_onde_mora, mediana_estimada DESC;


-- =========================================================================
-- BLOCO 7 - CRUZAR TECNOLOGIA COM PERFIL
--
-- gold_tecnologias_adocao ja vem agregada e nao tem id_respondente.
-- Para cruzar tecnologia com salario ou cargo, use silver_tecnologias,
-- que preserva o grao por respondente.
-- =========================================================================

-- 7.1 Stack de quem ganha mais x de quem ganha menos.
WITH faixas AS (
    SELECT
        id_respondente,
        ano,
        CASE
            WHEN faixa_salarial_ponto_medio >= 16000 THEN 'acima_16k'
            WHEN faixa_salarial_ponto_medio <=  6000 THEN 'ate_6k'
        END AS grupo_salarial
    FROM gold_estrutura_mercado
    WHERE ano = 2025
      AND faixa_salarial_ponto_medio IS NOT NULL
)
SELECT
    t.tecnologia,
    SUM(CASE WHEN f.grupo_salarial = 'acima_16k' THEN 1 ELSE 0 END) AS n_alta,
    SUM(CASE WHEN f.grupo_salarial = 'ate_6k'    THEN 1 ELSE 0 END) AS n_baixa
FROM state_of_data_silver.silver_tecnologias t
JOIN faixas f
  ON t.id_respondente = f.id_respondente
 AND t.ano = f.ano
WHERE f.grupo_salarial IS NOT NULL
GROUP BY t.tecnologia
HAVING SUM(CASE WHEN f.grupo_salarial = 'acima_16k' THEN 1 ELSE 0 END) >= 20
ORDER BY n_alta DESC
LIMIT 25;


-- 7.2 Tecnologias mais usadas por cargo.
SELECT
    g.cargo_atual,
    t.tecnologia,
    COUNT(*) AS profissionais
FROM state_of_data_silver.silver_tecnologias t
JOIN gold_estrutura_mercado g
  ON t.id_respondente = g.id_respondente
 AND t.ano = g.ano
WHERE g.ano = 2025
GROUP BY g.cargo_atual, t.tecnologia
HAVING COUNT(*) >= 20
ORDER BY g.cargo_atual, profissionais DESC;
