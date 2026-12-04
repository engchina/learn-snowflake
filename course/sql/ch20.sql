-- =========================================================
-- 第20章 データ共有とマーケットプレイス
-- （事前に Marketplace で「The Weather Network For Business: Frostbyte」を
--   データベース名 WEATHER_FROSTBYTE で取得しておく）
-- =========================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE SAKURA_WH;

-- ① 取得した共有データを見る（コピーではなく、提供元のデータを直接参照している）
SELECT CITY_NAME, DATE_VALID_STD,
       ROUND((AVG_TEMPERATURE_AIR_2M_F - 32) * 5 / 9, 1) AS AVG_TEMP_C
FROM WEATHER_FROSTBYTE.ONPOINT_ID.HISTORY_DAY
WHERE COUNTRY = 'JP' AND CITY_NAME = 'Tokyo'
ORDER BY DATE_VALID_STD DESC
LIMIT 10;

-- ② 東京の日別平均気温 × 東京都内の店舗のアイス／ホット比率
WITH weather AS (
  SELECT DATE_VALID_STD AS D,
         ROUND((AVG(AVG_TEMPERATURE_AIR_2M_F) - 32) * 5 / 9, 1) AS TEMP_C
  FROM WEATHER_FROSTBYTE.ONPOINT_ID.HISTORY_DAY
  WHERE COUNTRY = 'JP' AND CITY_NAME = 'Tokyo'
    AND DATE_VALID_STD BETWEEN '2025-01-01' AND '2026-11-30'
  GROUP BY 1
),
sales AS (
  SELECT f.ORDER_DATE AS D,
         SUM(IFF(p.TEMPERATURE = 'ICED', f.QUANTITY, 0)) AS ICED,
         SUM(IFF(p.TEMPERATURE = 'HOT',  f.QUANTITY, 0)) AS HOT
  FROM SAKURA_COFFEE.ANALYTICS.FCT_SALES f
  JOIN SAKURA_COFFEE.RAW.PRODUCTS p ON f.PRODUCT_ID = p.PRODUCT_ID
  JOIN SAKURA_COFFEE.RAW.STORES   s ON f.STORE_ID   = s.STORE_ID
  WHERE s.PREFECTURE = '東京都'
  GROUP BY 1
)
SELECT FLOOR(w.TEMP_C / 5) * 5                         AS "気温帯（℃〜）",
       COUNT(*)                                        AS "日数",
       ROUND(AVG(s.ICED / (s.ICED + s.HOT)) * 100, 1)  AS "アイス比率%"
FROM weather w
JOIN sales s ON w.D = s.D
GROUP BY 1
ORDER BY 1;

-- ③ プロバイダーとして共有する：仕入れ先（ハル珈琲商会）向けに「豆の月別販売数」だけを公開
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

CREATE OR REPLACE SECURE VIEW V_SHARE_BEAN_SALES
  COMMENT = '仕入れ先共有用：コーヒー豆の月別・地域別販売数（個人・店舗は特定しない）'
AS
SELECT DATE_TRUNC('month', ORDER_DATE) AS MONTH,
       REGION,
       PRODUCT_NAME,
       SUM(QUANTITY)                   AS UNITS
FROM SAKURA_COFFEE.ANALYTICS.FCT_SALES
WHERE CATEGORY = 'コーヒー豆'
GROUP BY 1, 2, 3;

CREATE OR REPLACE SHARE SAKURA_TO_HARU_COFFEE
  COMMENT = 'ハル珈琲商会向け：コーヒー豆の販売実績';

GRANT USAGE  ON DATABASE SAKURA_COFFEE                          TO SHARE SAKURA_TO_HARU_COFFEE;
GRANT USAGE  ON SCHEMA   SAKURA_COFFEE.ANALYTICS                TO SHARE SAKURA_TO_HARU_COFFEE;
GRANT SELECT ON VIEW     SAKURA_COFFEE.ANALYTICS.V_SHARE_BEAN_SALES TO SHARE SAKURA_TO_HARU_COFFEE;

-- 共有の中身を確認
SHOW GRANTS TO SHARE SAKURA_TO_HARU_COFFEE;

-- 相手のアカウントを追加すると共有が始まる（相手の「組織名.アカウント名」が必要）
-- ALTER SHARE SAKURA_TO_HARU_COFFEE ADD ACCOUNTS = HARU_ORG.HARU_ACCOUNT;

-- 相手側（コンシューマー）での受け取り方
-- CREATE DATABASE SAKURA_BEANS FROM SHARE <プロバイダー組織>.<アカウント>.SAKURA_TO_HARU_COFFEE;
