-- =========================================================
-- 第8章 チャートとダッシュボードで可視化する
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① 月別・地域別の売上推移（折れ線グラフ用）
SELECT DATE_TRUNC('month', ORDER_DATE) AS "月",
       REGION                          AS "地域",
       SUM(SALES_AMOUNT)               AS "売上"
FROM FCT_SALES
GROUP BY 1, 2
ORDER BY 1, 2;

-- ② 時間帯別の注文数（棒グラフ用）
SELECT HOUR(ORDER_TS)              AS "時",
       COUNT(DISTINCT ORDER_ID)    AS "注文数"
FROM FCT_SALES
GROUP BY 1
ORDER BY 1;

-- ③ カテゴリ別の売上構成（2026年）
SELECT CATEGORY           AS "カテゴリ",
       SUM(SALES_AMOUNT)  AS "売上"
FROM FCT_SALES
WHERE ORDER_DATE >= '2026-01-01'
GROUP BY 1
ORDER BY 2 DESC;

-- ④ 店舗別：今年と去年の 4〜11月の売上を比べる（気になる店はある？）
SELECT STORE_NAME AS "店舗",
       SUM(IFF(ORDER_DATE BETWEEN '2025-04-01' AND '2025-11-30', SALES_AMOUNT, 0)) AS "2025年4-11月",
       SUM(IFF(ORDER_DATE BETWEEN '2026-04-01' AND '2026-11-30', SALES_AMOUNT, 0)) AS "2026年4-11月",
       ROUND(("2026年4-11月" / NULLIF("2025年4-11月", 0) - 1) * 100, 1)           AS "前年比%"
FROM FCT_SALES
GROUP BY 1
HAVING "2025年4-11月" > 0
ORDER BY "前年比%"
LIMIT 10;
