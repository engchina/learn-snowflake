-- =========================================================
-- 第46章 セマンティックビューを設計する：派生指標・ウィンドウ指標・非加算・非公開・AI への指示
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① 在庫のような「足してはいけない」数字：コーヒー豆の残量（毎日、閉店時に記録）
CREATE OR REPLACE TABLE BEAN_STOCK AS
SELECT s.STORE_ID,
       DATEADD('day', d.SEQ, '2026-11-24'::DATE)                          AS STOCK_DATE,
       5 + MOD(ABS(HASH(s.STORE_ID, d.SEQ)), 26)                          AS BEANS_KG
FROM SAKURA_COFFEE.RAW.STORES s
CROSS JOIN (SELECT SEQ4() AS SEQ FROM TABLE(GENERATOR(ROWCOUNT => 7))) d;

-- ② 設計を詰めたセマンティックビュー
CREATE OR REPLACE SEMANTIC VIEW SV_SALES_PRO
  TABLES (
    sales  AS SAKURA_COFFEE.ANALYTICS.FCT_SALES  PRIMARY KEY (ORDER_ID, LINE_NO) COMMENT = '売上明細（1行＝注文の1商品）',
    stores AS SAKURA_COFFEE.RAW.STORES           PRIMARY KEY (STORE_ID)          COMMENT = '店舗マスタ',
    stock  AS SAKURA_COFFEE.ANALYTICS.BEAN_STOCK PRIMARY KEY (STORE_ID, STOCK_DATE) COMMENT = 'コーヒー豆の残量（毎日、閉店時に記録）'
  )
  RELATIONSHIPS (
    sales_to_stores AS sales (STORE_ID) REFERENCES stores,
    stock_to_stores AS stock (STORE_ID) REFERENCES stores
  )
  FACTS (
    sales.sales_amount         AS SALES_AMOUNT COMMENT = '売上金額（円）',
    PRIVATE sales.gross_profit AS GROSS_PROFIT COMMENT = '粗利（円）。金額そのものは見せず、粗利率の計算だけに使う',
    stock.beans_kg             AS BEANS_KG     COMMENT = '豆の残量（kg）'
  )
  DIMENSIONS (
    sales.order_date        AS ORDER_DATE                              WITH SYNONYMS ('日付', '注文日'),
    stores.store_short_name AS REPLACE(STORE_NAME, 'さくらコーヒー ', '') WITH SYNONYMS ('店名', '店舗'),
    stores.region           AS REGION                                  WITH SYNONYMS ('地域', 'エリア'),
    stock.stock_date        AS STOCK_DATE                              WITH SYNONYMS ('在庫の日付')
  )
  METRICS (
    sales.total_sales  AS SUM(sales.sales_amount)                        WITH SYNONYMS ('売上', '売上高'),
    sales.gross_margin AS SUM(sales.gross_profit) / NULLIF(SUM(sales.sales_amount), 0)
                       WITH SYNONYMS ('粗利率'),
    stores.store_count AS COUNT(DISTINCT STORE_ID)                       WITH SYNONYMS ('店舗数'),
    -- 派生指標：2つの表の指標を組み合わせる（表の名前を付けない）
    sales_per_store    AS sales.total_sales / NULLIF(stores.store_count, 0)
                       WITH SYNONYMS ('1店あたり売上'),
    -- ウィンドウ指標：直近7日の移動平均（日付の次元が必要）
    sales.sales_7d_avg AS AVG(sales.total_sales) OVER (
                         PARTITION BY EXCLUDING sales.order_date
                         ORDER BY sales.order_date
                         RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW)
                       WITH SYNONYMS ('7日移動平均'),
    -- 非加算の指標：日付の方向には足さず、最新の日の値を使う
    stock.beans_on_hand NON ADDITIVE BY (stock.stock_date) AS SUM(stock.beans_kg)
                       WITH SYNONYMS ('豆の在庫', '豆の残量') COMMENT = '最新の日の豆の残量（kg）'
  )
  COMMENT = 'さくらコーヒーの売上・在庫分析（第46章）'
  AI_SQL_GENERATION '金額は円の整数に丸める。「最近」「直近」と言われたら、データの最終日 2026-11-30 までの7日間とする。'
  AI_QUESTION_CATEGORIZATION 'お客様個人に関する質問（氏名・連絡先・購入履歴など）には答えず、本部の担当者に問い合わせるよう伝える。'
  AI_VERIFIED_QUERIES (
    vq_region_sales_nov AS (
      QUESTION '11月の地域別の売上は？'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT st.region, SUM(s.sales_amount) AS total_sales
           FROM sales AS s JOIN stores AS st ON s.store_id = st.store_id
           WHERE s.order_date BETWEEN ''2026-11-01'' AND ''2026-11-30''
           GROUP BY st.region ORDER BY total_sales DESC'
    )
  );

-- ③ 派生指標：地域ごとの「1店あたり売上」（11月）
SELECT *
FROM SEMANTIC_VIEW(
       SV_SALES_PRO
       DIMENSIONS stores.region
       METRICS    sales.total_sales, stores.store_count, sales_per_store
       WHERE      sales.order_date BETWEEN '2026-11-01' AND '2026-11-30'
     )
ORDER BY sales_per_store DESC;

-- ④ ウィンドウ指標：日ごとの売上と、7日移動平均
SELECT *
FROM SEMANTIC_VIEW(
       SV_SALES_PRO
       DIMENSIONS sales.order_date
       METRICS    sales.total_sales, sales.sales_7d_avg
       WHERE      sales.order_date >= '2026-11-01'
     )
ORDER BY order_date DESC
LIMIT 10;

-- ⑤ 非加算の指標：豆の在庫は「最新の日の値」。ふつうの SUM と比べる（SQL の AGG() でも問い合わせられる）
SELECT region,
       AGG(beans_on_hand) AS BEANS_ON_HAND_KG,
       SUM(beans_kg)      AS SUM_OF_7_DAYS_KG
FROM SV_SALES_PRO
GROUP BY region
ORDER BY region;

-- ⑥ 非公開（PRIVATE）の事実は、問い合わせに使えない
SELECT *
FROM SEMANTIC_VIEW(
       SV_SALES_PRO
       DIMENSIONS stores.region
       FACTS      sales.gross_profit
     );

--    非公開の事実を使った指標（粗利率）なら使える
SELECT *
FROM SEMANTIC_VIEW(
       SV_SALES_PRO
       DIMENSIONS stores.region
       METRICS    sales.gross_margin
     )
ORDER BY gross_margin DESC;

-- ⑦ Cortex Analyst への指示と、検証済みの質問が保存されたかを、YAML で確かめる（後半だけを1行ずつ表示）
WITH y AS (
  SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('SAKURA_COFFEE.ANALYTICS.SV_SALES_PRO') AS YAML
)
SELECT t.INDEX AS LINE_NO, t.VALUE AS YAML_LINE
FROM y, TABLE(SPLIT_TO_TABLE(SUBSTR(y.YAML, POSITION('module_custom_instructions' IN y.YAML)), '\n')) t
ORDER BY t.INDEX;
