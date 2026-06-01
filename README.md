# Análise de Vendas com SQL · CTE + Window Functions

Análise das vendas de um e-commerce brasileiro (**Olist**) feita **inteira em SQL** —
sem exportar nada para planilha. Demonstra **CTEs** e **window functions**
(`SUM() OVER`, `RANK()`, `LAG()`).

## Resultado em uma linha
**96 mil pedidos · R$ 13,2 milhões em receita · ticket médio R$ 152**. A categoria
**health_beauty** lidera (9,3%), as 5 maiores somam ~40% da receita, e **SP responde
por 38%** do faturamento.

## O que tem aqui
| Arquivo | O que é |
|---|---|
| [`analise_de_vendas.sql`](analise_de_vendas.sql) | 5 análises completas: exploração, receita por categoria com concentração, sazonalidade (MoM com `LAG()`), top estados e dia da semana. Resultados reais embutidos em cada query. |

## Como executar
1. Baixe o dataset Olist (link abaixo) e descompacte.
2. Crie um SQLite e importe os CSVs:
   ```bash
   sqlite3 olist.db
   ```
   ```sql
   .mode csv
   .import olist_orders_dataset.csv             orders
   .import olist_order_items_dataset.csv        items
   .import olist_products_dataset.csv           products
   .import product_category_name_translation.csv cat
   .import olist_customers_dataset.csv          customers

   .read analise_de_vendas.sql
   ```

## Conceitos SQL exercitados
`SELECT`, `JOIN`, `LEFT JOIN`, `GROUP BY`, `ORDER BY`, `LIMIT` ·
**CTE** (`WITH`) · **Window functions**: `SUM() OVER ()`, `SUM() OVER (ORDER BY …)`
(soma acumulada), `RANK()`, `LAG()` (variação mês a mês) · funções de data
(`strftime`) · agregação condicional (`CASE WHEN`).

## Fonte dos dados
- Dataset: [Brazilian E-commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

## Autor
**Jair Pereira da Silva Júnior** — Data Analyst
[GitHub](https://github.com/Jair-pc) · [LinkedIn](https://www.linkedin.com/in/jairengdados/)
