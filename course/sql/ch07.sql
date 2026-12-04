-- =========================================================
-- 第7章 SQL で売上を分析する
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① 月別の売上推移（DATE_TRUNC で月単位にまとめる）
SELECT DATE_TRUNC('month', ORDER_TS)::DATE AS "月",
       COUNT(*)                            AS "注文数",
       SUM(TOTAL_AMOUNT)                   AS "売上"
FROM ORDERS
GROUP BY 1
ORDER BY 1;

-- ② 2026年の店舗別売上ランキング（JOIN で店舗名を付ける）
SELECT s.STORE_NAME                AS "店舗",
       s.REGION                    AS "地域",
       s.STORE_TYPE                AS "業態",
       COUNT(*)                    AS "注文数",
       SUM(o.TOTAL_AMOUNT)         AS "売上",
       ROUND(AVG(o.TOTAL_AMOUNT))  AS "客単価"
FROM ORDERS o
JOIN STORES s ON o.STORE_ID = s.STORE_ID
WHERE o.ORDER_TS >= '2026-01-01'
GROUP BY 1, 2, 3
ORDER BY "売上" DESC
LIMIT 10;

-- ③ 時間帯別の注文数（HOUR 関数）
SELECT HOUR(ORDER_TS) AS "時", COUNT(*) AS "注文数"
FROM ORDERS
GROUP BY 1
ORDER BY 1;

-- ④ カテゴリ別の売上と粗利（同じ SELECT 内で別名を再利用できる）
SELECT p.CATEGORY                                            AS "カテゴリ",
       SUM(i.QUANTITY)                                       AS "販売数",
       SUM(i.QUANTITY * i.UNIT_PRICE - i.DISCOUNT)           AS "売上",
       SUM(i.QUANTITY * (i.UNIT_PRICE - p.COST) - i.DISCOUNT) AS "粗利",
       ROUND("粗利" / "売上" * 100, 1)                        AS "粗利率%"
FROM ORDER_ITEMS i
JOIN PRODUCTS p ON i.PRODUCT_ID = p.PRODUCT_ID
GROUP BY 1
ORDER BY "売上" DESC;

-- ⑤ 店舗ごとの人気商品トップ3（ウィンドウ関数 RANK ＋ QUALIFY）
SELECT s.STORE_NAME      AS "店舗",
       p.PRODUCT_NAME    AS "商品",
       SUM(i.QUANTITY)   AS "販売数",
       RANK() OVER (PARTITION BY s.STORE_NAME ORDER BY SUM(i.QUANTITY) DESC) AS "順位"
FROM ORDER_ITEMS i
JOIN ORDERS   o ON i.ORDER_ID   = o.ORDER_ID
JOIN STORES   s ON o.STORE_ID   = s.STORE_ID
JOIN PRODUCTS p ON i.PRODUCT_ID = p.PRODUCT_ID
WHERE o.ORDER_TS >= '2026-10-01'
GROUP BY 1, 2
QUALIFY "順位" <= 3
ORDER BY 1, 4;

-- ⑥ 前年同月比（CTE ＋ LAG）
WITH monthly AS (
  SELECT DATE_TRUNC('month', ORDER_TS)::DATE AS MONTH,
         SUM(TOTAL_AMOUNT)                   AS SALES
  FROM ORDERS
  GROUP BY 1
)
SELECT MONTH                                       AS "月",
       SALES                                       AS "売上",
       LAG(SALES, 12) OVER (ORDER BY MONTH)        AS "前年同月",
       ROUND((SALES / NULLIF("前年同月", 0) - 1) * 100, 1) AS "前年比%"
FROM monthly
ORDER BY MONTH;

-- ⑦ 会員と非会員、チャネル別の客単価（IFF）
SELECT IFF(CUSTOMER_ID IS NULL, '非会員', '会員') AS "区分",
       CHANNEL                                     AS "チャネル",
       COUNT(*)                                    AS "注文数",
       ROUND(AVG(TOTAL_AMOUNT))                    AS "客単価"
FROM ORDERS
GROUP BY 1, 2
ORDER BY 1, 2;

-- ⑧ 何度も使う JOIN 結果を、分析用テーブルとして保存（CTAS）
CREATE OR REPLACE TABLE SAKURA_COFFEE.ANALYTICS.FCT_SALES
  COMMENT = '売上明細ファクト（注文明細×注文×店舗×商品）'
AS
SELECT i.ORDER_ID, i.LINE_NO,
       o.ORDER_TS, o.ORDER_TS::DATE AS ORDER_DATE,
       o.STORE_ID, s.STORE_NAME, s.REGION, s.STORE_TYPE,
       o.CUSTOMER_ID, o.CHANNEL,
       i.PRODUCT_ID, p.PRODUCT_NAME, p.CATEGORY,
       i.QUANTITY, i.UNIT_PRICE, i.DISCOUNT,
       i.QUANTITY * i.UNIT_PRICE - i.DISCOUNT                AS SALES_AMOUNT,
       i.QUANTITY * (i.UNIT_PRICE - p.COST) - i.DISCOUNT     AS GROSS_PROFIT
FROM ORDER_ITEMS i
JOIN ORDERS   o ON i.ORDER_ID   = o.ORDER_ID
JOIN STORES   s ON o.STORE_ID   = s.STORE_ID
JOIN PRODUCTS p ON i.PRODUCT_ID = p.PRODUCT_ID;

SELECT COUNT(*) AS ROWS_IN_FCT_SALES FROM SAKURA_COFFEE.ANALYTICS.FCT_SALES;
