-- =========================================================
-- 第43章 埋め込みとベクトル検索：AI_EMBED・VECTOR 型・意味の近さで探す
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① 文章を「数字の並び（ベクトル）」にする
SELECT SYSTEM$TYPEOF(AI_EMBED('snowflake-arctic-embed-l-v2.0', 'レジが混んでいた'))                     AS TYPE,
       ARRAY_SLICE(AI_EMBED('snowflake-arctic-embed-l-v2.0', 'レジが混んでいた')::ARRAY, 0, 5)         AS FIRST_5;

-- ② 口コミ（重複を除く）をベクトルにして保存する
CREATE OR REPLACE TABLE REVIEW_VECTORS (
  REVIEW_TEXT STRING,
  LANGUAGE    STRING,
  EMBEDDING   VECTOR(FLOAT, 1024)
) AS
SELECT REVIEW_TEXT, ANY_VALUE(LANGUAGE),
       AI_EMBED('snowflake-arctic-embed-l-v2.0', REVIEW_TEXT)
FROM SAKURA_COFFEE.RAW.REVIEWS
GROUP BY REVIEW_TEXT;

SELECT COUNT(*) AS TEXTS, COUNT_IF(LANGUAGE = 'en') AS ENGLISH FROM REVIEW_VECTORS;

-- ③ キーワードで探すと…「ずいぶん待った」という言葉は、口コミに出てこない
SELECT REVIEW_TEXT
FROM REVIEW_VECTORS
WHERE REVIEW_TEXT ILIKE '%ずいぶん待った%';

--    意味の近さで探す：質問もベクトルにして、コサイン類似度の高い順に並べる
SET QUESTION = 'ドリンクを受け取るまで、ずいぶん待った';

SELECT REVIEW_TEXT,
       ROUND(VECTOR_COSINE_SIMILARITY(EMBEDDING,
             AI_EMBED('snowflake-arctic-embed-l-v2.0', $QUESTION)), 3) AS SIMILARITY
FROM REVIEW_VECTORS
ORDER BY SIMILARITY DESC
LIMIT 8;

-- ④ 言葉がちがっても見つかる：英語の口コミにいちばん近い日本語の口コミは？
WITH en AS (
  SELECT REVIEW_TEXT, EMBEDDING
  FROM REVIEW_VECTORS
  WHERE LANGUAGE = 'en'
  ORDER BY REVIEW_TEXT
  LIMIT 4
)
SELECT en.REVIEW_TEXT AS ENGLISH_REVIEW,
       ja.REVIEW_TEXT AS CLOSEST_JAPANESE,
       ROUND(VECTOR_COSINE_SIMILARITY(en.EMBEDDING, ja.EMBEDDING), 3) AS SIMILARITY
FROM en
JOIN REVIEW_VECTORS ja ON ja.LANGUAGE = 'ja'
QUALIFY ROW_NUMBER() OVER (PARTITION BY en.REVIEW_TEXT ORDER BY SIMILARITY DESC) = 1;

-- ⑤ 2つの文章を直接くらべる：AI_SIMILARITY（中でベクトルにして、類似度を返す）
SELECT q.VALUE::STRING AS TEXT,
       ROUND(AI_SIMILARITY('レジの待ち時間が長い', q.VALUE::STRING), 3) AS SIMILARITY
FROM TABLE(FLATTEN(['会計まで20分以上かかった', 'モバイルオーダーの商品が用意されていなかった',
                    'The line at the register was very long', 'ケーキがおいしかった']) ) q
ORDER BY SIMILARITY DESC;
