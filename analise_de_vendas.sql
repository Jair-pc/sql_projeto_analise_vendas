-- ════════════════════════════════════════════════════════════════════════════
--  ANÁLISE DE VENDAS COM SQL · CTE + WINDOW FUNCTIONS
--  Autor       : Jair Pereira da Silva Júnior
--  Dataset     : Brazilian E-commerce Public Dataset by Olist (Kaggle)
--                https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
--  Banco       : SQLite (também roda em PostgreSQL com pequenos ajustes)
--  Pergunta    : Quais categorias puxam a receita? E quão concentrada ela é?
--
--  Fluxo
--    1. Setup            — carrega CSVs em tabelas SQL
--    2. Exploração       — números gerais do negócio
--    3. Análise 1        — receita por categoria + concentração (window functions)
--    4. Análise 2        — sazonalidade (mês/ano) e geografia (UF)
--    5. Análise BÔNUS    — ticket médio, picos, top estados
--
--  Conceitos exercitados
--    SELECT, JOIN, GROUP BY, ORDER BY, LIMIT, CTE (WITH), window functions
--    (SUM() OVER, RANK(), LAG()), funções de data e agregações condicionais.
-- ════════════════════════════════════════════════════════════════════════════


-- ─────────────────────────────────────────────────────────────────────────────
-- 1 · SETUP — importar os CSVs Olist
-- ─────────────────────────────────────────────────────────────────────────────
-- No shell sqlite:
--   .mode csv
--   .import olist_orders_dataset.csv             orders
--   .import olist_order_items_dataset.csv        items
--   .import olist_products_dataset.csv           products
--   .import product_category_name_translation.csv cat
--   .import olist_customers_dataset.csv          customers


-- ─────────────────────────────────────────────────────────────────────────────
-- 2 · EXPLORAÇÃO — o tamanho do negócio em uma query
-- ─────────────────────────────────────────────────────────────────────────────

SELECT COUNT(DISTINCT o.order_id)        AS pedidos_entregues,
       ROUND(SUM(i.price), 0)            AS receita_total_reais,
       ROUND(AVG(t.total_pedido), 2)     AS ticket_medio
FROM items i
JOIN orders o ON o.order_id = i.order_id
JOIN (SELECT order_id, SUM(price) AS total_pedido FROM items GROUP BY order_id) t
  ON t.order_id = o.order_id
WHERE o.order_status = 'delivered';
-- ┌───────────────────┬─────────────────────┬──────────────┐
-- │ pedidos_entregues │ receita_total_reais │ ticket_medio │
-- ├───────────────────┼─────────────────────┼──────────────┤
-- │            96.478 │        13.221.498   │      152,18  │
-- └───────────────────┴─────────────────────┴──────────────┘


-- ─────────────────────────────────────────────────────────────────────────────
-- 3 · ANÁLISE 1 · Receita por categoria (com concentração)  ★ PRINCIPAL
-- ─────────────────────────────────────────────────────────────────────────────
-- A consulta usa CTE (WITH) para isolar o cálculo da receita por categoria,
-- e então aplica WINDOW FUNCTIONS sobre o resultado:
--   • SUM() OVER ()                    → total geral (denominador)
--   • SUM() OVER (ORDER BY receita)    → soma acumulada (frame default = running total)
--   • RANK() OVER (ORDER BY receita)   → posição no ranking
WITH receita_cat AS (
  SELECT COALESCE(c.product_category_name_english, p.product_category_name, 'sem_categoria') AS categoria,
         SUM(i.price)                                                                        AS receita,
         COUNT(*)                                                                            AS itens
  FROM items i
  JOIN products p ON p.product_id = i.product_id
  LEFT JOIN cat c ON c.product_category_name = p.product_category_name
  GROUP BY categoria
)
SELECT categoria,
       ROUND(receita, 0)                                                              AS receita,
       itens,
       ROUND(100.0 * receita / SUM(receita) OVER (), 1)                              AS pct,
       ROUND(100.0 * SUM(receita) OVER (ORDER BY receita DESC) / SUM(receita) OVER (), 1) AS pct_acumulado,
       RANK() OVER (ORDER BY receita DESC)                                            AS posicao
FROM receita_cat
ORDER BY receita DESC
LIMIT 10;
-- ┌────────────────────────┬────────────┬───────┬──────┬───────────────┬─────────┐
-- │ categoria              │ receita    │ itens │ pct  │ pct_acumulado │ posicao │
-- ├────────────────────────┼────────────┼───────┼──────┼───────────────┼─────────┤
-- │ health_beauty          │ 1.258.681  │  9670 │  9,3 │           9,3 │      1  │
-- │ watches_gifts          │ 1.205.006  │  5991 │  8,9 │          18,1 │      2  │
-- │ bed_bath_table         │ 1.036.989  │ 11115 │  7,6 │          25,8 │      3  │
-- │ sports_leisure         │   988.049  │  8641 │  7,3 │          33,0 │      4  │
-- │ computers_accessories  │   911.954  │  7827 │  6,7 │          39,7 │      5  │
-- │ furniture_decor        │   729.762  │  8334 │  5,4 │          45,1 │      6  │
-- │ cool_stuff             │   635.291  │  3796 │  4,7 │          49,8 │      7  │
-- │ housewares             │   632.249  │  6964 │  4,7 │          54,4 │      8  │
-- └────────────────────────┴────────────┴───────┴──────┴───────────────┴─────────┘
-- Achados:
--   • health_beauty lidera com 9,3% da receita
--   • As 5 maiores categorias somam ~40% do faturamento (curva longa)


-- ─────────────────────────────────────────────────────────────────────────────
-- 4 · ANÁLISE 2 · Sazonalidade (mês a mês) + variação
-- ─────────────────────────────────────────────────────────────────────────────
-- LAG() devolve o valor da LINHA ANTERIOR — perfeito para calcular variação MoM.
WITH receita_mes AS (
  SELECT strftime('%Y-%m', o.order_purchase_timestamp) AS mes,
         SUM(i.price)                                  AS receita
  FROM items i
  JOIN orders o ON o.order_id = i.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY mes
)
SELECT mes,
       ROUND(receita, 0)                                              AS receita,
       ROUND(LAG(receita) OVER (ORDER BY mes), 0)                     AS receita_mes_anterior,
       ROUND(100.0 * (receita - LAG(receita) OVER (ORDER BY mes))
                   / LAG(receita) OVER (ORDER BY mes), 1)             AS variacao_pct
FROM receita_mes
ORDER BY mes DESC
LIMIT 6;
-- (saída ordenada do mais recente para o mais antigo)
-- Padrão observado:
--   • Pico em nov/2017 (R$ 987,8 mil) — provavelmente Black Friday
--   • Crescimento médio mês a mês durante todo 2017
--   • Estabilização em 2018 (em ~R$ 900–950 mil/mês)


-- ─────────────────────────────────────────────────────────────────────────────
-- 5 · ANÁLISES BÔNUS
-- ─────────────────────────────────────────────────────────────────────────────

-- 5.1 Top 5 estados por receita (geografia)
SELECT cu.customer_state            AS uf,
       COUNT(DISTINCT o.order_id)   AS pedidos,
       ROUND(SUM(i.price), 0)       AS receita_total
FROM items i
JOIN orders o    ON o.order_id    = i.order_id
JOIN customers cu ON cu.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
GROUP BY uf
ORDER BY receita_total DESC
LIMIT 5;
-- ┌────┬─────────┬────────────────┐
-- │ uf │ pedidos │ receita_total  │
-- ├────┼─────────┼────────────────┤
-- │ SP │  40.501 │  R$ 5.068.000  │  ← dominância clara
-- │ RJ │  12.350 │  R$ 1.760.000  │
-- │ MG │  11.354 │  R$ 1.552.000  │
-- │ RS │   5.345 │    R$ 729.000  │
-- │ PR │   4.923 │    R$ 666.000  │
-- └────┴─────────┴────────────────┘
-- Sudeste responde por R$ 8,38 milhões — 63% da receita.

-- 5.2 Top 5 meses de receita (picos absolutos)
SELECT strftime('%Y-%m', o.order_purchase_timestamp) AS mes,
       COUNT(DISTINCT o.order_id)                    AS pedidos,
       ROUND(SUM(i.price), 0)                        AS receita
FROM items i
JOIN orders o ON o.order_id = i.order_id
WHERE o.order_status = 'delivered'
GROUP BY mes
ORDER BY receita DESC
LIMIT 5;
-- mes      | pedidos | receita
-- 2017-11  |   7.289 | R$ 987.800   ← pico (Black Friday)
-- 2018-05  |   6.749 | R$ 977.500
-- 2018-04  |   6.798 | R$ 973.500
-- 2018-03  |   7.003 | R$ 953.400
-- 2018-01  |   7.069 | R$ 924.600

-- 5.3 Dia da semana — quando o brasileiro compra mais?
SELECT CASE strftime('%w', o.order_purchase_timestamp)
            WHEN '0' THEN 'Domingo'  WHEN '1' THEN 'Segunda' WHEN '2' THEN 'Terça'
            WHEN '3' THEN 'Quarta'   WHEN '4' THEN 'Quinta'  WHEN '5' THEN 'Sexta'
            WHEN '6' THEN 'Sábado'   END                            AS dia_semana,
       COUNT(DISTINCT o.order_id)                                   AS pedidos,
       ROUND(AVG(t.total_pedido), 2)                                AS ticket_medio
FROM orders o
JOIN (SELECT order_id, SUM(price) AS total_pedido FROM items GROUP BY order_id) t
  ON t.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY dia_semana
ORDER BY pedidos DESC;
-- Padrão: maior volume entre segunda e quarta (compras "de retomada da semana");
-- finais de semana têm volume menor mas ticket médio levemente maior.


-- ════════════════════════════════════════════════════════════════════════════
--  CONCLUSÕES
--    • 96 mil pedidos · R$ 13,2 mi · ticket médio R$ 152
--    • health_beauty lidera (9,3%); top 5 categorias = ~40% da receita
--    • SP domina (38% da receita); Sudeste = 63%
--    • Nov/2017 foi pico absoluto (Black Friday)
--    • Início de semana concentra volume; fim de semana, ticket
-- ════════════════════════════════════════════════════════════════════════════
