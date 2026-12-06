-- =========================================================
-- 第44章 Cortex Search を本番で使う：属性の絞り込み・並べ替えの調整・更新と監視
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.AI;

-- ① 口コミの検索サービス：絞り込みに使う列を ATTRIBUTES に並べる
CREATE OR REPLACE CORTEX SEARCH SERVICE REVIEW_SEARCH
  ON REVIEW_TEXT
  ATTRIBUTES STORE_ID, RATING, REVIEW_DATE, LANGUAGE
  WAREHOUSE = SAKURA_WH
  TARGET_LAG = '1 hour'
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'
AS
SELECT REVIEW_ID, REVIEW_TEXT, STORE_ID, RATING, REVIEW_DATE, LANGUAGE
FROM SAKURA_COFFEE.RAW.REVIEWS;

-- ② 状態を確かめる：索引づくり（indexing）と検索の受け付け（serving）
DESCRIBE CORTEX SEARCH SERVICE REVIEW_SEARCH;
SELECT "name", "indexing_state", "serving_state", "source_data_num_rows", "embedding_model", "target_lag"
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

--    索引に入ったデータを、SQL でそのまま見られる
SELECT REVIEW_ID, STORE_ID, RATING, REVIEW_DATE, REVIEW_TEXT
FROM TABLE(CORTEX_SEARCH_DATA_SCAN(SERVICE_NAME => 'REVIEW_SEARCH'))
LIMIT 5;

-- ③ 絞り込みを組み合わせる：大宮駅店・星2以下・10月以降
SELECT r.VALUE:REVIEW_DATE::DATE AS REVIEW_DATE, r.VALUE:RATING::NUMBER AS RATING,
       r.VALUE:REVIEW_TEXT::STRING AS REVIEW_TEXT
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
       'SAKURA_COFFEE.AI.REVIEW_SEARCH',
       '{"query": "受け取りまで待たされた",
         "columns": ["REVIEW_DATE", "RATING", "REVIEW_TEXT"],
         "filter": {"@and": [
             {"@eq":  {"STORE_ID": "S012"}},
             {"@lte": {"RATING": 2}},
             {"@gte": {"REVIEW_DATE": "2026-10-01"}}
         ]},
         "limit": 5}'
     )):results)) r;

-- ④ 並べ替えを調整する：星の多い口コミ・新しい口コミを上に（numeric_boosts と time_decays）
SELECT r.VALUE:REVIEW_DATE::DATE AS REVIEW_DATE, r.VALUE:RATING::NUMBER AS RATING,
       r.VALUE:REVIEW_TEXT::STRING AS REVIEW_TEXT
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
       'SAKURA_COFFEE.AI.REVIEW_SEARCH',
       '{"query": "季節限定のドリンク",
         "columns": ["REVIEW_DATE", "RATING", "REVIEW_TEXT"],
         "filter": {"@eq": {"LANGUAGE": "ja"}},
         "scoring_config": {"functions": {
             "numeric_boosts": [{"column": "RATING", "weight": 1}],
             "time_decays":    [{"column": "REVIEW_DATE", "weight": 1, "limit_hours": 720}]
         }},
         "limit": 5}'
     )):results)) r;

-- ⑤ 元のテーブルが変わったら：TARGET_LAG を待たずに、すぐ反映する
INSERT INTO SAKURA_COFFEE.RAW.REVIEWS
VALUES ('R999901', 'S012', NULL, '2026-12-01', 5, 'ja',
        '受け取り棚ができて、モバイルオーダーがすぐ受け取れるようになりました！');

ALTER CORTEX SEARCH SERVICE REVIEW_SEARCH REFRESH;

SELECT r.VALUE:REVIEW_DATE::DATE AS REVIEW_DATE, r.VALUE:RATING::NUMBER AS RATING,
       r.VALUE:REVIEW_TEXT::STRING AS REVIEW_TEXT
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
       'SAKURA_COFFEE.AI.REVIEW_SEARCH',
       '{"query": "モバイルオーダーの受け取り",
         "columns": ["REVIEW_DATE", "RATING", "REVIEW_TEXT"],
         "filter": {"@and": [{"@eq": {"STORE_ID": "S012"}}, {"@gte": {"REVIEW_DATE": "2026-12-01"}}]},
         "limit": 3}'
     )):results)) r;

-- ⑥ 片付け：使わないときは、索引の更新を止める（検索は続けられる）
DELETE FROM SAKURA_COFFEE.RAW.REVIEWS WHERE REVIEW_ID = 'R999901';
ALTER CORTEX SEARCH SERVICE REVIEW_SEARCH REFRESH;
ALTER CORTEX SEARCH SERVICE REVIEW_SEARCH SUSPEND INDEXING;

--    状態を確かめる：索引の更新は止まり、検索は受け付けたまま
DESCRIBE CORTEX SEARCH SERVICE REVIEW_SEARCH;
SELECT "name", "indexing_state", "serving_state", "source_data_num_rows"
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
