-- =========================================================
-- 第5章 ローカルファイルをアップロードしてテーブルにする
-- （STORES / PRODUCTS / CUSTOMERS は画面からロード済みの前提）
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① 件数を確認（ファイルの行数と一致する？）
SELECT 'STORES'    AS "テーブル", COUNT(*) AS "件数" FROM STORES
UNION ALL
SELECT 'PRODUCTS',                COUNT(*)          FROM PRODUCTS
UNION ALL
SELECT 'CUSTOMERS',               COUNT(*)          FROM CUSTOMERS;

-- ② 画面が自動で推論したデータ型を確認
DESCRIBE TABLE PRODUCTS;

-- ③ 中身を見る
SELECT * FROM STORES ORDER BY STORE_ID LIMIT 10;

-- ④ 画面で作ったテーブルにも説明（コメント）を付けておく
COMMENT ON TABLE STORES    IS '店舗マスタ（全国32店舗）';
COMMENT ON TABLE PRODUCTS  IS '商品マスタ（価格・原価は税抜・円）';
COMMENT ON TABLE CUSTOMERS IS '会員マスタ（さくらメンバーズ）※個人情報を含む';

-- ⑤ 最初の分析：地域ごとの店舗数と席数
SELECT REGION      AS "地域",
       COUNT(*)    AS "店舗数",
       SUM(SEATS)  AS "総席数"
FROM STORES
GROUP BY REGION
ORDER BY "店舗数" DESC;
