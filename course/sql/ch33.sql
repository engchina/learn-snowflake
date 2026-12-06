-- =========================================================
-- 第33章 半構造化データとスキーマの変化：届くデータの形が変わっても止まらない
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① 準備：POS ベンダーから届く Parquet ファイルを再現する（テーブルからステージへ書き出す）
CREATE OR REPLACE STAGE POS_STAGE COMMENT = '第33章：POS ベンダーから届く Parquet ファイル';
CREATE OR REPLACE FILE FORMAT PARQUET_FF TYPE = PARQUET;

--    11/29 分：古いバージョンの POS（支払い方法の列がない）
COPY INTO @POS_STAGE/2026-11-29/orders
FROM (
  SELECT ORDER_ID, ORDER_TS, STORE_ID, CUSTOMER_ID, CHANNEL, TOTAL_AMOUNT
  FROM ORDERS
  WHERE ORDER_TS::DATE = '2026-11-29'
)
FILE_FORMAT = (FORMAT_NAME = PARQUET_FF)
HEADER = TRUE;            -- 列名を Parquet に書き込む（付けないと _COL_0, _COL_1 …）

LIST @POS_STAGE;

-- ② ファイルの中の列と型を調べる（INFER_SCHEMA）
SELECT COLUMN_NAME, TYPE, NULLABLE, EXPRESSION
FROM TABLE(INFER_SCHEMA(LOCATION => '@POS_STAGE/2026-11-29/', FILE_FORMAT => 'PARQUET_FF'));

-- ③ 調べた列でテーブルを作り（USING TEMPLATE）、スキーマの自動変更を有効にする
CREATE OR REPLACE TABLE POS_ORDERS
  ENABLE_SCHEMA_EVOLUTION = TRUE
USING TEMPLATE (
  SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*)) WITHIN GROUP (ORDER BY ORDER_ID)
  FROM TABLE(INFER_SCHEMA(LOCATION => '@POS_STAGE/2026-11-29/', FILE_FORMAT => 'PARQUET_FF'))
);

COPY INTO POS_ORDERS
FROM @POS_STAGE
FILE_FORMAT = (FORMAT_NAME = PARQUET_FF)
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE;   -- 列の順番ではなく、列名で当てはめる

-- ④ 11/30 分：POS がバージョンアップして「支払い方法」の列が増えた
COPY INTO @POS_STAGE/2026-11-30/orders
FROM (
  SELECT ORDER_ID, ORDER_TS, STORE_ID, CUSTOMER_ID, CHANNEL, PAYMENT_METHOD, TOTAL_AMOUNT
  FROM ORDERS
  WHERE ORDER_TS::DATE = '2026-11-30'
)
FILE_FORMAT = (FORMAT_NAME = PARQUET_FF)
HEADER = TRUE;

--    いつもと同じ COPY を流すだけ（テーブルの定義は変えない）
COPY INTO POS_ORDERS
FROM @POS_STAGE
FILE_FORMAT = (FORMAT_NAME = PARQUET_FF)
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE;

--    列が増えている？
SELECT COLUMN_NAME, DATA_TYPE, SCHEMA_EVOLUTION_RECORD
FROM SAKURA_COFFEE.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'RAW' AND TABLE_NAME = 'POS_ORDERS'
ORDER BY ORDINAL_POSITION;

SELECT ORDER_TS::DATE AS "日付", COUNT(*) AS "注文数", COUNT(PAYMENT_METHOD) AS "支払い方法が入っている"
FROM POS_ORDERS
GROUP BY 1
ORDER BY 1;

-- ⑤ JSON の形を調べる：注文1件を1つの JSON にまとめた表を作る
CREATE OR REPLACE TABLE ORDER_DOCS
COMMENT = '第33章：注文を JSON ドキュメントにしたもの（アプリの API から届く想定）'
AS
SELECT OBJECT_CONSTRUCT(
         'order_id',    o.ORDER_ID,
         'ordered_at',  o.ORDER_TS,
         'store',       OBJECT_CONSTRUCT('id', o.STORE_ID, 'channel', o.CHANNEL),
         'customer_id', o.CUSTOMER_ID,                 -- 会員でない注文は NULL → キーごと省かれる
         'items',       ARRAY_AGG(OBJECT_CONSTRUCT('product_id', i.PRODUCT_ID, 'qty', i.QUANTITY, 'price', i.UNIT_PRICE))
                          WITHIN GROUP (ORDER BY i.LINE_NO)
       ) AS DOC
FROM ORDERS o
JOIN ORDER_ITEMS i ON i.ORDER_ID = o.ORDER_ID
WHERE o.ORDER_TS::DATE = '2026-11-30'
GROUP BY o.ORDER_ID, o.ORDER_TS, o.STORE_ID, o.CHANNEL, o.CUSTOMER_ID;

SELECT DOC FROM ORDER_DOCS LIMIT 3;

--    どんなキーが、どんな型で、何件に入っているか（RECURSIVE で入れ子の奥まで展開）
SELECT REGEXP_REPLACE(f.PATH, '\\[[0-9]+\\]', '[]') AS "パス",
       TYPEOF(f.VALUE)                              AS "型",
       COUNT(*)                                     AS "出現数"
FROM ORDER_DOCS,
     LATERAL FLATTEN(INPUT => DOC, RECURSIVE => TRUE) f
GROUP BY 1, 2
ORDER BY 1;

-- ⑥ 構造化型：VARIANT ではなく、キーと型が決まった OBJECT / ARRAY の列にする
CREATE OR REPLACE TABLE ORDER_DOCS_TYPED (
  DOC OBJECT(
    order_id    VARCHAR,
    ordered_at  TIMESTAMP_NTZ,
    store       OBJECT(id VARCHAR, channel VARCHAR),
    customer_id VARCHAR,
    items       ARRAY(OBJECT(product_id VARCHAR, qty NUMBER, price NUMBER))
  )
);

--    そのまま型を付けて入れると…？
INSERT INTO ORDER_DOCS_TYPED
SELECT DOC::OBJECT(
         order_id    VARCHAR,
         ordered_at  TIMESTAMP_NTZ,
         store       OBJECT(id VARCHAR, channel VARCHAR),
         customer_id VARCHAR,
         items       ARRAY(OBJECT(product_id VARCHAR, qty NUMBER, price NUMBER)))
FROM ORDER_DOCS;

--    customer_id のキーがない注文には、値が JSON の null のキーを足してから型を付ける
INSERT INTO ORDER_DOCS_TYPED
SELECT OBJECT_INSERT(DOC, 'customer_id', COALESCE(DOC:customer_id, PARSE_JSON('null')), TRUE)
       ::OBJECT(
         order_id    VARCHAR,
         ordered_at  TIMESTAMP_NTZ,
         store       OBJECT(id VARCHAR, channel VARCHAR),
         customer_id VARCHAR,
         items       ARRAY(OBJECT(product_id VARCHAR, qty NUMBER, price NUMBER)))
FROM ORDER_DOCS;

--    同じ式でも、返ってくる型が違う
SELECT SYSTEM$TYPEOF(v.DOC:items[0]:qty) AS "VARIANT の列から",
       SYSTEM$TYPEOF(t.DOC:items[0]:qty) AS "構造化型の列から"
FROM (SELECT DOC FROM ORDER_DOCS LIMIT 1) v,
     (SELECT DOC FROM ORDER_DOCS_TYPED LIMIT 1) t;

--    型に合わない値は、入れる時点ではじかれる
INSERT INTO ORDER_DOCS_TYPED
SELECT PARSE_JSON('{"order_id":"X001","ordered_at":"2026-12-01 09:00:00","store":{"id":"S001","channel":"店頭"},"customer_id":null,
                    "items":[{"product_id":"P001","qty":"ふたつ","price":380}]}')
       ::OBJECT(order_id VARCHAR, ordered_at TIMESTAMP_NTZ, store OBJECT(id VARCHAR, channel VARCHAR),
                customer_id VARCHAR, items ARRAY(OBJECT(product_id VARCHAR, qty NUMBER, price NUMBER)));
