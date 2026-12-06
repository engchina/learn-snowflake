-- =========================================================
-- 第41章 AI_COMPLETE を業務で使う：PROMPT・パラメータ・トークン・構造化出力
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① 返信文の下書き：PROMPT() で列の値を埋め込み、temperature と max_tokens を決める
SELECT REVIEW_DATE, RATING, REVIEW_TEXT,
       AI_COMPLETE(
         model            => 'claude-opus-5-5',
         prompt           => PROMPT('あなたはさくらコーヒー大宮駅店の店長です。次の口コミへのお詫びの返信を、丁寧に2文で書いてください。返信の文だけを出力してください。\n口コミ：{0}', REVIEW_TEXT),
         model_parameters => {'temperature': 0.2, 'max_tokens': 400}
       ) AS REPLY_DRAFT
FROM REVIEWS
WHERE STORE_ID = 'S012' AND RATING <= 2 AND LANGUAGE = 'ja'
ORDER BY REVIEW_DATE DESC
LIMIT 3;

-- ② トークン：送る前に数える（AI_COUNT_TOKENS）、送ったあとに確かめる（show_details）
SELECT REVIEW_TEXT,
       AI_COUNT_TOKENS('ai_complete', 'claude-opus-5-5', REVIEW_TEXT) AS INPUT_TOKENS
FROM REVIEWS
WHERE STORE_ID = 'S012' AND RATING <= 2 AND LANGUAGE = 'ja'
ORDER BY REVIEW_DATE DESC
LIMIT 3;

WITH r AS (
  SELECT AI_COMPLETE(
           model            => 'claude-opus-5-5',
           prompt           => '大宮駅店の口コミで「待ち時間が長い」という声が増えています。店長がすぐできる対策を3つ、1行ずつ挙げてください。',
           model_parameters => {'temperature': 0, 'max_tokens': 400},
           show_details     => TRUE
         ) AS D
)
SELECT D:choices[0]:messages::STRING     AS ANSWER,
       D:usage:prompt_tokens::NUMBER     AS PROMPT_TOKENS,
       D:usage:completion_tokens::NUMBER AS COMPLETION_TOKENS,
       D:model::STRING                   AS MODEL
FROM r;

-- ③ 構造化出力：response_format で「返ってくる JSON の形」を決め、結果をテーブルに保存する
CREATE OR REPLACE TABLE SAKURA_COFFEE.ANALYTICS.REVIEW_INSIGHTS AS
SELECT REVIEW_ID, STORE_ID, REVIEW_DATE, RATING, REVIEW_TEXT,
       AI_COMPLETE(
         model           => 'claude-opus-5-5',
         prompt          => PROMPT('カフェの口コミを分析してください。\n口コミ：{0}', REVIEW_TEXT),
         response_format => {
           'type': 'json',
           'schema': {
             'type': 'object',
             'properties': {
               'sentiment':   {'type': 'string', 'enum': ['positive', 'negative', 'neutral', 'mixed']},
               'topics':      {'type': 'array',  'items': {'type': 'string', 'enum': ['接客', '待ち時間', '味', '価格', '店内の環境', 'メニュー', 'その他']}},
               'needs_reply': {'type': 'boolean', 'description': '店長が返信すべき不満や要望があれば true'},
               'summary':     {'type': 'string',  'description': '20文字以内の要約'}
             },
             'required': ['sentiment', 'topics', 'needs_reply', 'summary']
           }
         }
       ) AS RESULT
FROM REVIEWS
WHERE STORE_ID = 'S012' AND REVIEW_DATE >= '2026-07-01';

SELECT REVIEW_DATE, RATING,
       RESULT:sentiment::STRING     AS SENTIMENT,
       RESULT:topics                AS TOPICS,
       RESULT:needs_reply::BOOLEAN  AS NEEDS_REPLY,
       RESULT:summary::STRING       AS SUMMARY
FROM SAKURA_COFFEE.ANALYTICS.REVIEW_INSIGHTS
ORDER BY REVIEW_DATE DESC;

-- ④ 形が決まっているので、ふつうの SQL で集計できる：大宮駅店の不満は何が多い？
SELECT t.VALUE::STRING                                          AS TOPIC,
       COUNT(*)                                                 AS MENTIONS,
       COUNT_IF(i.RESULT:sentiment::STRING = 'negative')        AS NEGATIVE,
       COUNT_IF(i.RESULT:needs_reply::BOOLEAN)                  AS NEEDS_REPLY
FROM SAKURA_COFFEE.ANALYTICS.REVIEW_INSIGHTS i,
     LATERAL FLATTEN(i.RESULT:topics) t
GROUP BY 1
ORDER BY MENTIONS DESC;
