-- =========================================================
-- 第6章 ステージと COPY INTO で売上データを一括ロード
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① ファイル形式：gzip 圧縮された CSV（1行目はヘッダー）
CREATE OR REPLACE FILE FORMAT CSV_GZ
  TYPE = CSV
  COMPRESSION = GZIP
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE
  COMMENT = 'gzip圧縮・ヘッダー付きCSV';

-- ② 内部ステージ：Snowflake の中にある「ファイル置き場」
CREATE OR REPLACE STAGE SALES_STAGE
  DIRECTORY = (ENABLE = TRUE)
  FILE_FORMAT = CSV_GZ
  COMMENT = 'POS売上ファイルの置き場';

-- ③ （画面でファイルをアップロードした後）ステージの中身を確認
LIST @SALES_STAGE;

-- ④ ロードする前に、ファイルの中身を直接のぞく（$1, $2 ... は列番号）
SELECT METADATA$FILENAME AS FILE_NAME, $1, $2, $3, $4, $5, $6, $7
FROM @SALES_STAGE/orders/orders_202501.csv.gz
LIMIT 5;

-- ⑤ 注文ヘッダーをロード（まずは既定の ON_ERROR = ABORT_STATEMENT）
COPY INTO ORDERS
FROM @SALES_STAGE/orders/
PATTERN = '.*orders_.*[.]csv[.]gz';
--   → 不正な行があるとエラーで止まる！

-- ⑥ どこが悪いのか、ロードせずにエラーだけ確認する
COPY INTO ORDERS
FROM @SALES_STAGE/orders/
PATTERN = '.*orders_.*[.]csv[.]gz'
VALIDATION_MODE = RETURN_ERRORS;

-- ⑦ 不正な行はスキップして、それ以外をロードする
COPY INTO ORDERS
FROM @SALES_STAGE/orders/
PATTERN = '.*orders_.*[.]csv[.]gz'
ON_ERROR = CONTINUE;

-- ⑧ 注文明細もロード
COPY INTO ORDER_ITEMS
FROM @SALES_STAGE/order_items/
PATTERN = '.*order_items_.*[.]csv[.]gz';

-- ⑨ もう一度 COPY してもダブらない（ロード済みファイルは自動でスキップ）
COPY INTO ORDER_ITEMS
FROM @SALES_STAGE/order_items/
PATTERN = '.*order_items_.*[.]csv[.]gz';

-- ⑩ 件数とロード履歴を確認
SELECT (SELECT COUNT(*) FROM ORDERS)      AS ORDERS_ROWS,
       (SELECT COUNT(*) FROM ORDER_ITEMS) AS ORDER_ITEMS_ROWS;

SELECT FILE_NAME, STATUS, ROW_COUNT, ROW_PARSED, FIRST_ERROR_MESSAGE
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
       TABLE_NAME => 'ORDERS',
       START_TIME => DATEADD(hour, -1, CURRENT_TIMESTAMP())))
ORDER BY FILE_NAME;
