-- =========================================================
-- 第12章 ビューで分析レイヤーを設計する
-- =========================================================
USE ROLE SC_ANALYST;                 -- アナリストとして作業（第11章のロール）
USE SECONDARY ROLES NONE;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① 通常のビュー：店舗別・日別の売上（店長が一番よく見る形）
CREATE OR REPLACE VIEW V_STORE_DAILY_SALES
  COMMENT = '店舗別・日別の売上（店長向け）'
AS
SELECT ORDER_DATE,
       STORE_ID,
       STORE_NAME,
       REGION,
       COUNT(DISTINCT ORDER_ID)                         AS ORDERS,
       SUM(SALES_AMOUNT)                                AS SALES,
       SUM(GROSS_PROFIT)                                AS GROSS_PROFIT,
       ROUND(SUM(SALES_AMOUNT) / COUNT(DISTINCT ORDER_ID)) AS AVG_TICKET
FROM FCT_SALES
GROUP BY 1, 2, 3, 4;

-- ビューはテーブルと同じように SELECT できる
SELECT *
FROM V_STORE_DAILY_SALES
WHERE STORE_NAME LIKE '%大宮%'
ORDER BY ORDER_DATE DESC
LIMIT 7;

-- ② ビューは「SQL に名前を付けたもの」。中身（定義）を確認できる
SELECT GET_DDL('VIEW', 'V_STORE_DAILY_SALES');

-- ③ セキュアビュー：会員ランク・年代別の売上（個人情報は出さない・定義も非公開）
CREATE OR REPLACE SECURE VIEW V_MEMBER_SEGMENT_SALES
  COMMENT = '会員ランク・年代別の売上（個人を特定する列なし）'
AS
SELECT f.ORDER_DATE,
       f.STORE_ID,
       f.STORE_NAME,
       c.MEMBER_RANK,
       c.GENDER,
       FLOOR(DATEDIFF(year, c.BIRTH_DATE, f.ORDER_DATE) / 10) * 10 AS AGE_GROUP,
       COUNT(DISTINCT f.ORDER_ID) AS ORDERS,
       SUM(f.SALES_AMOUNT)        AS SALES
FROM FCT_SALES f
JOIN SAKURA_COFFEE.RAW.CUSTOMERS c ON f.CUSTOMER_ID = c.CUSTOMER_ID
GROUP BY 1, 2, 3, 4, 5, 6;

-- ④ 店長ロールで使ってみる
USE ROLE SC_STORE_MANAGER;
USE SECONDARY ROLES NONE;

-- RAW.CUSTOMERS の権限はないのに、ビュー経由なら集計結果は見られる（ビューは所有者の権限で動く）
SELECT MEMBER_RANK            AS "会員ランク",
       AGE_GROUP || '代'      AS "年代",
       SUM(SALES)             AS "2026年の売上"
FROM V_MEMBER_SEGMENT_SALES
WHERE ORDER_DATE >= '2026-01-01'
GROUP BY 1, 2
ORDER BY 1, 2;

-- セキュアビューの定義は、所有者以外には見えない
SELECT GET_DDL('VIEW', 'SAKURA_COFFEE.ANALYTICS.V_MEMBER_SEGMENT_SALES');

-- ⑤ マテリアライズドビュー：結果を保存しておき、元テーブルの変更に合わせて自動更新
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
CREATE OR REPLACE MATERIALIZED VIEW MV_MONTHLY_STORE_SALES
  COMMENT = '店舗別・月別の売上（事前集計）'
AS
SELECT DATE_TRUNC('month', ORDER_DATE) AS MONTH,
       STORE_ID,
       SUM(SALES_AMOUNT)               AS SALES,
       COUNT(*)                        AS ITEM_LINES
FROM FCT_SALES
GROUP BY 1, 2;

GRANT SELECT ON MATERIALIZED VIEW MV_MONTHLY_STORE_SALES TO ROLE SC_STORE_MANAGER;

SELECT * FROM MV_MONTHLY_STORE_SALES WHERE STORE_ID = 'S012' ORDER BY MONTH DESC LIMIT 6;

-- ⑥ スキーマ内のビューの一覧
SHOW VIEWS IN SCHEMA SAKURA_COFFEE.ANALYTICS
  ->> SELECT "name", "is_secure", "is_materialized", "owner", "comment" FROM $1;
