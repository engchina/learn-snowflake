-- =========================================================
-- 第30章 総仕上げ：振り返り・コストの確認・片付け
-- =========================================================
USE ROLE ACCOUNTADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;

-- ① 大宮駅店カルテ：30章で作ったデータをつなげて、ひとつの答えにする
--    売上（第7章）× 口コミの星（第23章）を月ごとに並べる
WITH sales AS (
  SELECT DATE_TRUNC('month', ORDER_TS)::DATE AS MONTH,
         COUNT(*)            AS ORDERS,
         SUM(TOTAL_AMOUNT)   AS SALES
  FROM SAKURA_COFFEE.RAW.ORDERS
  WHERE STORE_ID = 'S012' AND ORDER_TS < '2026-12-01'
  GROUP BY 1
),
reviews AS (
  SELECT DATE_TRUNC('month', REVIEW_DATE) AS MONTH,
         ROUND(AVG(RATING), 2)            AS AVG_RATING,
         COUNT(*)                         AS REVIEWS
  FROM SAKURA_COFFEE.RAW.REVIEWS
  WHERE STORE_ID = 'S012'
  GROUP BY 1
)
SELECT s.MONTH        AS "月",
       s.ORDERS       AS "注文数",
       s.SALES        AS "売上",
       r.AVG_RATING   AS "口コミの星",
       r.REVIEWS      AS "口コミ件数"
FROM sales s
LEFT JOIN reviews r USING (MONTH)
WHERE s.MONTH >= '2026-01-01'
ORDER BY 1;

-- ② 作ったものを振り返る：スキーマごとのテーブル・ビューの数
SELECT TABLE_SCHEMA AS "スキーマ", TABLE_TYPE AS "種類", COUNT(*) AS "数"
FROM SAKURA_COFFEE.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA <> 'INFORMATION_SCHEMA'
GROUP BY 1, 2
ORDER BY 1, 2;

-- ③ いくら使った？：サービスの種類ごとのクレジット（この講座を始めてから）
--    ACCOUNT_USAGE は数時間遅れて反映される
SELECT SERVICE_TYPE                     AS "サービス",
       ROUND(SUM(CREDITS_USED), 2)      AS "クレジット"
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_DAILY_HISTORY
WHERE USAGE_DATE >= '2026-12-01'
GROUP BY 1
HAVING SUM(CREDITS_USED) > 0
ORDER BY 2 DESC;

-- ④ 片付け（その1）：自動で動き続けるものを止める（あとで再開できる）
ALTER TASK IF EXISTS SAKURA_COFFEE.RAW.LOAD_FCT_SALES SUSPEND;                       -- 第13章のタスク
ALTER DYNAMIC TABLE IF EXISTS SAKURA_COFFEE.ANALYTICS.DT_STORE_DAILY SUSPEND;        -- 第14章
ALTER DYNAMIC TABLE IF EXISTS SAKURA_COFFEE.ANALYTICS.DT_SALES_LINES SUSPEND;
ALTER CORTEX SEARCH SERVICE IF EXISTS SAKURA_COFFEE.AI.MANUAL_SEARCH SUSPEND;         -- 第24章（有料アカウントで作った場合。索引の保持にもクレジットがかかる）
ALTER TABLE SAKURA_COFFEE.RAW.ORDERS SET DATA_METRIC_SCHEDULE = '';                   -- 第22章の DMF の定期測定（空文字で停止。UNSET は既定の 60 分ごとに戻るだけ）

-- タスクが止まっていることを確認（->> で SHOW の結果から必要な列だけを選ぶ）
SHOW TASKS IN DATABASE SAKURA_COFFEE
  ->> SELECT "name", "state", "schedule" FROM $1;

-- 最後にウェアハウスを今すぐ止めて確認する
-- （SHOW はメタデータだけを見るのでウェアハウスを起こさない。上の ->> SELECT は起こす）
ALTER WAREHOUSE SAKURA_WH SUSPEND;
SHOW WAREHOUSES LIKE 'SAKURA_WH';

-- ⑤ 片付け（その2）：すべて削除して最初からやり直したいとき（元に戻せないので、必要なときだけ実行）
-- DROP DATABASE SAKURA_COFFEE;          -- 7日以内なら UNDROP DATABASE SAKURA_COFFEE; で復元できる（第10章）
-- DROP WAREHOUSE SAKURA_WH;
-- DROP RESOURCE MONITOR SAKURA_RM;
-- DROP ROLE SC_MANAGER_S012; DROP ROLE SC_STORE_MANAGER; DROP ROLE SC_ANALYST;
-- DROP ROLE SC_ENGINEER; DROP ROLE SC_GOVERNANCE_ADMIN;
-- DROP API INTEGRATION GITHUB_SAKURA;
