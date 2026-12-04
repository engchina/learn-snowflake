-- =========================================================
-- 第2章 ワークスペースで初めての SQL
-- =========================================================

-- ① 今の自分の状況（コンテキスト）を確認する
SELECT CURRENT_ROLE()      AS "ロール",
       CURRENT_WAREHOUSE() AS "ウェアハウス",
       CURRENT_REGION()    AS "リージョン";

-- ② Snowflake は電卓にもなる（さくらブレンド 380円の税込価格）
SELECT 380                 AS "税抜価格",
       ROUND(380 * 1.10)   AS "店内飲食（10%）",
       ROUND(380 * 1.08)   AS "持ち帰り（8%）";

-- ③ 日付と時刻の関数
SELECT CURRENT_DATE()                       AS "今日",
       DAYNAME(CURRENT_DATE())              AS "曜日",
       DATEADD(day, 30, CURRENT_DATE())     AS "店長会議（30日後）";

-- ④ 最初から入っているサンプルデータを覗いてみる
SHOW DATABASES;

SELECT *
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.ORDERS
LIMIT 10;

-- ⑤ 集計してみる（注文ステータスごとの件数と金額）
SELECT O_ORDERSTATUS            AS "ステータス",
       COUNT(*)                 AS "件数",
       ROUND(SUM(O_TOTALPRICE)) AS "合計金額"
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.ORDERS
GROUP BY O_ORDERSTATUS
ORDER BY "件数" DESC;
