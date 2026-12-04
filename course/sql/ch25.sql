-- =========================================================
-- 第25章 セマンティックビューと Cortex Analyst
-- ①〜④ すべてトライアルアカウントで動く（④ の Cortex Analyst はワークスペースの Playground で試す）
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① セマンティックビュー：テーブルの「意味」（つながり・指標・言い換え）を定義する
CREATE OR REPLACE SEMANTIC VIEW SV_SALES
  TABLES (
    sales    AS SAKURA_COFFEE.ANALYTICS.FCT_SALES PRIMARY KEY (ORDER_ID, LINE_NO)
             WITH SYNONYMS ('売上明細') COMMENT = '売上明細（1行＝注文の1商品）',
    stores   AS SAKURA_COFFEE.RAW.STORES          PRIMARY KEY (STORE_ID)
             WITH SYNONYMS ('店舗', '店') COMMENT = '店舗マスタ',
    products AS SAKURA_COFFEE.RAW.PRODUCTS        PRIMARY KEY (PRODUCT_ID)
             WITH SYNONYMS ('商品', 'メニュー') COMMENT = '商品マスタ'
  )
  RELATIONSHIPS (
    sales_to_stores   AS sales (STORE_ID)   REFERENCES stores,
    sales_to_products AS sales (PRODUCT_ID) REFERENCES products
  )
  FACTS (
    sales.sales_amount AS SALES_AMOUNT  COMMENT = '売上金額（円・税抜）',
    sales.gross_profit AS GROSS_PROFIT  COMMENT = '粗利（円）',
    sales.quantity     AS QUANTITY      COMMENT = '数量'
  )
  DIMENSIONS (
    sales.order_date    AS ORDER_DATE                        WITH SYNONYMS ('日付', '注文日'),
    sales.order_month   AS DATE_TRUNC('month', ORDER_DATE)   WITH SYNONYMS ('月', '年月'),
    sales.channel       AS CHANNEL                           WITH SYNONYMS ('販売チャネル', '注文方法'),
    stores.store_name   AS STORE_NAME                        WITH SYNONYMS ('店舗名', '店名'),
    stores.region       AS REGION                            WITH SYNONYMS ('地域', 'エリア'),
    stores.store_type   AS STORE_TYPE                        WITH SYNONYMS ('立地', '店舗タイプ'),
    products.product_name AS PRODUCT_NAME                    WITH SYNONYMS ('商品名', 'ドリンク名'),
    products.category   AS CATEGORY                          WITH SYNONYMS ('カテゴリ', '商品分類')
  )
  METRICS (
    sales.total_sales     AS SUM(sales.sales_amount)
                          WITH SYNONYMS ('売上', '売上高') COMMENT = '売上合計（円）',
    sales.order_count     AS COUNT(DISTINCT ORDER_ID)
                          WITH SYNONYMS ('注文数', '客数') COMMENT = '注文の件数',
    sales.avg_order_value AS SUM(sales.sales_amount) / NULLIF(COUNT(DISTINCT ORDER_ID), 0)
                          WITH SYNONYMS ('客単価') COMMENT = '1注文あたりの売上（円）',
    sales.gross_margin    AS SUM(sales.gross_profit) / NULLIF(SUM(sales.sales_amount), 0)
                          WITH SYNONYMS ('粗利率') COMMENT = '粗利 ÷ 売上'
  )
  COMMENT = 'さくらコーヒーの売上分析用セマンティックビュー（Cortex Analyst 用）';

-- 定義の中身を確認
DESCRIBE SEMANTIC VIEW SV_SALES;

-- ② セマンティックビューに SQL で問い合わせる：JOIN も GROUP BY も書かなくてよい
SELECT *
FROM SEMANTIC_VIEW(
       SV_SALES
       DIMENSIONS stores.region, stores.store_name
       METRICS    sales.total_sales, sales.order_count, sales.avg_order_value
       WHERE      sales.order_month = '2026-11-01'
     )
ORDER BY total_sales DESC
LIMIT 10;

-- ③ ガバナンスはそのまま効く：大宮駅店の店長として同じ問い合わせをすると…
GRANT SELECT ON SEMANTIC VIEW SV_SALES TO ROLE SC_STORE_MANAGER;
GRANT USAGE ON SCHEMA SAKURA_COFFEE.RAW TO ROLE SC_STORE_MANAGER;
GRANT SELECT ON TABLE SAKURA_COFFEE.RAW.STORES   TO ROLE SC_STORE_MANAGER;
GRANT SELECT ON TABLE SAKURA_COFFEE.RAW.PRODUCTS TO ROLE SC_STORE_MANAGER;

USE ROLE SC_MANAGER_S012;
USE SECONDARY ROLES NONE;
SELECT *
FROM SEMANTIC_VIEW(
       SAKURA_COFFEE.ANALYTICS.SV_SALES
       DIMENSIONS stores.store_name, sales.order_month
       METRICS    sales.total_sales, sales.order_count
       WHERE      sales.order_month >= '2026-06-01'
     )
ORDER BY order_month;

USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;

-- ④ Cortex Analyst（ワークスペースで SV_SALES.sv.yaml を開き、プレイグラウンドで日本語の質問をする）
--    「大宮駅店の…」と聞くと、STORE_NAME = '大宮駅店' という条件になり 0 行になってしまった。
--    → ユーザーが使う言葉（短い店名）の次元を足して、セマンティックビューを作り直す
CREATE OR REPLACE SEMANTIC VIEW SV_SALES
  TABLES (
    sales    AS SAKURA_COFFEE.ANALYTICS.FCT_SALES PRIMARY KEY (ORDER_ID, LINE_NO)
             WITH SYNONYMS ('売上明細') COMMENT = '売上明細（1行＝注文の1商品）',
    stores   AS SAKURA_COFFEE.RAW.STORES          PRIMARY KEY (STORE_ID)
             WITH SYNONYMS ('店舗', '店') COMMENT = '店舗マスタ',
    products AS SAKURA_COFFEE.RAW.PRODUCTS        PRIMARY KEY (PRODUCT_ID)
             WITH SYNONYMS ('商品', 'メニュー') COMMENT = '商品マスタ'
  )
  RELATIONSHIPS (
    sales_to_stores   AS sales (STORE_ID)   REFERENCES stores,
    sales_to_products AS sales (PRODUCT_ID) REFERENCES products
  )
  FACTS (
    sales.sales_amount AS SALES_AMOUNT  COMMENT = '売上金額（円・税抜）',
    sales.gross_profit AS GROSS_PROFIT  COMMENT = '粗利（円）',
    sales.quantity     AS QUANTITY      COMMENT = '数量'
  )
  DIMENSIONS (
    sales.order_date    AS ORDER_DATE                        WITH SYNONYMS ('日付', '注文日'),
    sales.order_month   AS DATE_TRUNC('month', ORDER_DATE)   WITH SYNONYMS ('月', '年月'),
    sales.channel       AS CHANNEL                           WITH SYNONYMS ('販売チャネル', '注文方法'),
    stores.store_name   AS STORE_NAME                        WITH SYNONYMS ('正式店舗名')
                        COMMENT = '「さくらコーヒー 〇〇店」の形の正式名',
    stores.store_short_name AS REPLACE(STORE_NAME, 'さくらコーヒー ', '')   -- ★追加：ブランド名を除いた店名
                        WITH SYNONYMS ('店舗名', '店名', '店舗')
                        COMMENT = '「大宮駅店」のような短い店名。ユーザーの質問で店を指定するときはこちらを使う',
    stores.region       AS REGION                            WITH SYNONYMS ('地域', 'エリア'),
    stores.store_type   AS STORE_TYPE                        WITH SYNONYMS ('立地', '店舗タイプ'),
    products.product_name AS PRODUCT_NAME                    WITH SYNONYMS ('商品名', 'ドリンク名'),
    products.category   AS CATEGORY                          WITH SYNONYMS ('カテゴリ', '商品分類')
  )
  METRICS (
    sales.total_sales     AS SUM(sales.sales_amount)
                          WITH SYNONYMS ('売上', '売上高') COMMENT = '売上合計（円）',
    sales.order_count     AS COUNT(DISTINCT ORDER_ID)
                          WITH SYNONYMS ('注文数', '客数') COMMENT = '注文の件数',
    sales.avg_order_value AS SUM(sales.sales_amount) / NULLIF(COUNT(DISTINCT ORDER_ID), 0)
                          WITH SYNONYMS ('客単価') COMMENT = '1注文あたりの売上（円）',
    sales.gross_margin    AS SUM(sales.gross_profit) / NULLIF(SUM(sales.sales_amount), 0)
                          WITH SYNONYMS ('粗利率') COMMENT = '粗利 ÷ 売上'
  )
  COMMENT = 'さくらコーヒーの売上分析用セマンティックビュー（Cortex Analyst 用）';

-- 作り直すと権限も消えるので、付け直す
GRANT SELECT ON SEMANTIC VIEW SV_SALES TO ROLE SC_STORE_MANAGER;
