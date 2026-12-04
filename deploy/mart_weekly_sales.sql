-- =========================================================
-- 第29章 デプロイ用スクリプト（Git リポジトリから EXECUTE IMMEDIATE FROM で実行する）
--   {{ env }} は実行時に USING (env => 'DEV') のように渡す（Jinja テンプレート）
-- =========================================================
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.{{ env }}_MART
  COMMENT = '{{ env }} 環境のデータマート（Git からデプロイ）';

-- 店舗 × 週の売上（シフト計画用）
CREATE OR REPLACE VIEW SAKURA_COFFEE.{{ env }}_MART.V_STORE_WEEKLY_SALES
  COMMENT = '店舗別・週別の売上（Git 管理）'
AS
SELECT DATE_TRUNC('week', o.ORDER_TS)::DATE AS WEEK_START,
       s.STORE_ID,
       s.STORE_NAME,
       COUNT(*)                           AS ORDERS,
       SUM(o.TOTAL_AMOUNT)                AS SALES,
       ROUND(SUM(o.TOTAL_AMOUNT) / COUNT(*)) AS AVG_TICKET   -- 客単価（v2 で追加）
FROM SAKURA_COFFEE.RAW.ORDERS o
JOIN SAKURA_COFFEE.RAW.STORES s ON o.STORE_ID = s.STORE_ID
GROUP BY ALL;
