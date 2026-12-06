-- =========================================================
-- 第49章 文書から AI でデータを取り出す：AI_PARSE_DOCUMENT・AI_EXTRACT で納品書を表にする
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.AI;

-- ① 納品書を置くステージ（サーバー側の暗号化・ディレクトリテーブルあり）
CREATE OR REPLACE STAGE DELIVERY_NOTE_STAGE
  DIRECTORY  = (ENABLE = TRUE)
  ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
  COMMENT    = '第49章：仕入先から届いた納品書（PDF）';

--    （画面で data/output/documents/ の4ファイルを DELIVERY_NOTE_STAGE にアップロードした後）
ALTER STAGE DELIVERY_NOTE_STAGE REFRESH;
SELECT RELATIVE_PATH, SIZE FROM DIRECTORY(@DELIVERY_NOTE_STAGE) ORDER BY 1;

-- ② AI_PARSE_DOCUMENT：文書を文字にする（LAYOUT モードは、表を Markdown の表にする）
--    結果は長い文章なので、1行ずつに分けて表示する
SELECT l.INDEX AS LINE_NO, l.VALUE AS LINE
FROM TABLE(SPLIT_TO_TABLE(
       AI_PARSE_DOCUMENT(
         TO_FILE('@DELIVERY_NOTE_STAGE', 'yamanoue_YM-2611-031.pdf'),
         {'mode': 'LAYOUT'}):content::STRING,
       CHR(10))) l;

-- ③ AI_EXTRACT：決めた項目と明細の表を、すべての納品書から取り出す
CREATE OR REPLACE TABLE DELIVERY_NOTES_RAW AS
SELECT RELATIVE_PATH AS FILE_NAME,
       AI_EXTRACT(
         file => TO_FILE('@DELIVERY_NOTE_STAGE', RELATIVE_PATH),
         responseFormat => {'schema': {'type': 'object', 'properties': {
           'note_no':       {'type': 'string', 'description': '納品書の番号（伝票番号）'},
           'supplier':      {'type': 'string', 'description': '納品書を発行した会社の名前'},
           'store':         {'type': 'string', 'description': 'お届け先（宛先）の店舗名'},
           'delivery_date': {'type': 'string', 'description': '納品日（YYYY-MM-DD の形で）'},
           'total':         {'type': 'string', 'description': '税込の合計金額（数字だけ）'},
           'items': {'type': 'object', 'description': '明細の表',
                     'column_ordering': ['name', 'qty_kg', 'unit_price', 'amount'],
                     'properties': {
                       'name':       {'type': 'array', 'description': '品名・商品名'},
                       'qty_kg':     {'type': 'array', 'description': '数量（kg）'},
                       'unit_price': {'type': 'array', 'description': '単価（円）'},
                       'amount':     {'type': 'array', 'description': '金額（円）'}}}}}}
       ) AS EXTRACTED
FROM DIRECTORY(@DELIVERY_NOTE_STAGE);

SELECT FILE_NAME,
       EXTRACTED:error                          AS ERROR,
       EXTRACTED:response:note_no::STRING       AS NOTE_NO,
       EXTRACTED:response:store::STRING         AS STORE,
       EXTRACTED:response:delivery_date::STRING AS DELIVERY_DATE,
       EXTRACTED:response:total::STRING         AS TOTAL,
       EXTRACTED:response:items                 AS ITEMS
FROM DELIVERY_NOTES_RAW
ORDER BY FILE_NAME;

-- ④ 型をそろえて、納品書の表にする（店名から店舗 ID を引く）
CREATE OR REPLACE TABLE DELIVERY_NOTES AS
SELECT r.EXTRACTED:response:note_no::STRING                                         AS NOTE_NO,
       r.EXTRACTED:response:supplier::STRING                                        AS SUPPLIER,
       s.STORE_ID,
       TRY_TO_DATE(r.EXTRACTED:response:delivery_date::STRING)                      AS DELIVERY_DATE,
       TRY_TO_NUMBER(TRANSLATE(r.EXTRACTED:response:total::STRING, ',¥円', ''))     AS TOTAL_YEN,
       r.FILE_NAME
FROM DELIVERY_NOTES_RAW r
LEFT JOIN SAKURA_COFFEE.RAW.STORES s
  ON CONTAINS(r.EXTRACTED:response:store::STRING, REPLACE(s.STORE_NAME, 'さくらコーヒー ', ''));

--    明細の表：列ごとの配列を、行番号（INDEX）でそろえて1行ずつにする
CREATE OR REPLACE TABLE DELIVERY_NOTE_ITEMS AS
SELECT r.EXTRACTED:response:note_no::STRING                                                     AS NOTE_NO,
       n.INDEX + 1                                                                              AS LINE_NO,
       n.VALUE::STRING                                                                          AS ITEM_NAME,
       TRY_TO_NUMBER(r.EXTRACTED:response:items:qty_kg[n.INDEX]::STRING)                        AS QTY_KG,
       TRY_TO_NUMBER(TRANSLATE(r.EXTRACTED:response:items:unit_price[n.INDEX]::STRING, ',¥円', '')) AS UNIT_PRICE,
       TRY_TO_NUMBER(TRANSLATE(r.EXTRACTED:response:items:amount[n.INDEX]::STRING, ',¥円', ''))     AS AMOUNT
FROM DELIVERY_NOTES_RAW r,
     LATERAL FLATTEN(r.EXTRACTED:response:items:name) n;

SELECT d.NOTE_NO, d.SUPPLIER, d.STORE_ID, d.DELIVERY_DATE, i.LINE_NO, i.ITEM_NAME, i.QTY_KG, i.UNIT_PRICE, i.AMOUNT
FROM DELIVERY_NOTES d
JOIN DELIVERY_NOTE_ITEMS i ON i.NOTE_NO = d.NOTE_NO
ORDER BY d.NOTE_NO, i.LINE_NO;

-- ⑤ AI が読んだ数字を、計算で確かめる（数量 × 単価 ＝ 金額、明細の合計 × 1.08 ＝ 合計）
SELECT d.NOTE_NO, d.STORE_ID, d.TOTAL_YEN,
       SUM(i.AMOUNT)                                   AS ITEMS_SUBTOTAL,
       FLOOR(SUM(i.AMOUNT) * 1.08)                     AS EXPECTED_TOTAL,
       COUNT_IF(i.QTY_KG * i.UNIT_PRICE <> i.AMOUNT)   AS BAD_LINES,
       IFF(d.TOTAL_YEN = FLOOR(SUM(i.AMOUNT) * 1.08)
           AND COUNT_IF(i.QTY_KG * i.UNIT_PRICE <> i.AMOUNT) = 0, 'OK', '要確認') AS CHECK_RESULT
FROM DELIVERY_NOTES d
JOIN DELIVERY_NOTE_ITEMS i ON i.NOTE_NO = d.NOTE_NO
GROUP BY d.NOTE_NO, d.STORE_ID, d.TOTAL_YEN
ORDER BY d.NOTE_NO;

-- ⑥ 自信の低い値を見つける：scores => TRUE で、項目ごとの確からしさ（0〜1）も返す
SELECT RELATIVE_PATH,
       r:response:total::STRING           AS TOTAL,
       r:scoring:scores:total:score::FLOAT AS TOTAL_SCORE
FROM (SELECT RELATIVE_PATH,
             AI_EXTRACT(file => TO_FILE('@DELIVERY_NOTE_STAGE', RELATIVE_PATH),
                        responseFormat => {'total': '税込の合計金額は？'},
                        scores => TRUE) AS r
      FROM DIRECTORY(@DELIVERY_NOTE_STAGE))
ORDER BY RELATIVE_PATH;
