-- =========================================================
-- 第45章 RAG を設計する：チャンク分割・まとめて検索・根拠つきの回答・評価
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.AI;

-- ① チャンクに分ける：大きさ（chunk_size）と重なり（overlap）を決める
SELECT c.INDEX AS CHUNK_NO, LENGTH(c.VALUE::STRING) AS LEN, c.VALUE::STRING AS CHUNK
FROM MANUALS m,
     LATERAL FLATTEN(SNOWFLAKE.CORTEX.SPLIT_TEXT_RECURSIVE_CHARACTER(m.CONTENT, 'markdown', 120, 20)) c
WHERE m.FILE_NAME = 'espresso_machine_maintenance.md';

-- ② チャンクをベクトルにして保存する（第43章と同じ）
CREATE OR REPLACE TABLE MANUAL_VECTORS AS
SELECT FILE_NAME, LINE_NO, CHUNK,
       AI_EMBED('snowflake-arctic-embed-l-v2.0', CHUNK) AS EMBEDDING
FROM MANUAL_CHUNKS;

-- ③ 質問と正解のセット（評価用）。6問目は、マニュアルに答えがない質問
CREATE OR REPLACE TABLE RAG_QUESTIONS (Q_ID NUMBER, QUESTION STRING, EXPECTED_FILE STRING, EXPECTED_ANSWER STRING) AS
SELECT * FROM VALUES
  (1, 'マシンに E41 と表示された。どうすればいい？', 'espresso_machine_maintenance.md',
      'ポンプ圧力の低下。8.0 bar を下回る状態が30分以上続くなら、抽出を中止して保守窓口（内線 4410）に連絡する'),
  (2, 'モバイルオーダーで20分待たされたお客様に、何ができる？', 'refund_policy.md',
      '次回使える100円クーポンをアプリで付与する'),
  (3, '開けたオーツミルクは、いつまで使える？', 'food_safety.md', '開封後24時間以内'),
  (4, 'ゴールド会員のポイントは何倍？', 'membership_program.md', '1.5倍'),
  (5, '星1の口コミが付いたら、店長は何をする？', 'customer_service.md',
      '48時間以内に改善策を本部へ報告する'),
  (6, 'お店の駐車場は何台とめられる？', NULL, NULL);

--    まとめて検索する：質問ごとに、意味の近いチャンクを3つ選ぶ
CREATE OR REPLACE TABLE RAG_CONTEXT AS
WITH q AS (
  SELECT Q_ID, AI_EMBED('snowflake-arctic-embed-l-v2.0', QUESTION) AS EMBEDDING   -- 質問のベクトルは1回だけ作る
  FROM RAG_QUESTIONS
)
SELECT q.Q_ID, v.FILE_NAME, v.CHUNK,
       ROUND(VECTOR_COSINE_SIMILARITY(v.EMBEDDING, q.EMBEDDING), 3) AS SIMILARITY
FROM q CROSS JOIN MANUAL_VECTORS v
QUALIFY ROW_NUMBER() OVER (PARTITION BY q.Q_ID ORDER BY SIMILARITY DESC) <= 3;

--    検索の評価：正解の文書が、3つの中に入っていた？
SELECT q.Q_ID, q.QUESTION, q.EXPECTED_FILE,
       ARRAY_AGG(c.FILE_NAME) WITHIN GROUP (ORDER BY c.SIMILARITY DESC) AS RETRIEVED,
       ARRAY_CONTAINS(q.EXPECTED_FILE::VARIANT, RETRIEVED)                AS HIT
FROM RAG_QUESTIONS q
JOIN RAG_CONTEXT c ON c.Q_ID = q.Q_ID
GROUP BY q.Q_ID, q.QUESTION, q.EXPECTED_FILE
ORDER BY q.Q_ID;

-- ④ 根拠つきで答えさせる：資料にないときは「答えられない」と返させる
CREATE OR REPLACE TABLE RAG_ANSWERS AS
SELECT q.Q_ID, q.QUESTION,
       AI_COMPLETE(
         model            => 'claude-opus-5-5',
         prompt           => PROMPT('あなたは、さくらコーヒーの店舗スタッフを助けるアシスタントです。\n'
                                 || '次の【資料】に書かれていることだけを使って、【質問】に短く答えてください。\n'
                                 || '資料に答えがないときは、推測せずに answerable を false にしてください。\n'
                                 || '【資料】\n{0}\n【質問】\n{1}', c.CONTEXT, q.QUESTION),
         model_parameters => {'temperature': 0},
         response_format  => {
           'type': 'json',
           'schema': {
             'type': 'object',
             'properties': {
               'answer':     {'type': 'string',  'description': '質問への答え（1〜2文）。答えられないときは、その理由'},
               'sources':    {'type': 'array',   'items': {'type': 'string'}, 'description': '答えに使った資料のファイル名'},
               'answerable': {'type': 'boolean', 'description': '資料から答えられたら true'}
             },
             'required': ['answer', 'sources', 'answerable']
           }
         }
       ) AS RESULT
FROM RAG_QUESTIONS q
JOIN (SELECT Q_ID,
             LISTAGG('[' || FILE_NAME || '] ' || CHUNK, '\n') WITHIN GROUP (ORDER BY SIMILARITY DESC) AS CONTEXT
      FROM RAG_CONTEXT
      GROUP BY Q_ID) c ON c.Q_ID = q.Q_ID;

SELECT Q_ID, QUESTION,
       RESULT:answerable::BOOLEAN AS ANSWERABLE,
       RESULT:answer::STRING      AS ANSWER,
       RESULT:sources             AS SOURCES
FROM RAG_ANSWERS
ORDER BY Q_ID;

-- ⑤ 回答の評価：正解と同じ内容か、AI に判定させる（答えがない質問は「答えられない」が正解）
SELECT q.Q_ID, q.QUESTION, a.RESULT:answer::STRING AS ANSWER, q.EXPECTED_ANSWER,
       IFF(q.EXPECTED_ANSWER IS NULL,
           NOT a.RESULT:answerable::BOOLEAN,
           AI_FILTER(PROMPT('回答「{0}」は、正解「{1}」の内容を正しく含んでいますか？',
                            a.RESULT:answer::STRING, q.EXPECTED_ANSWER))) AS CORRECT
FROM RAG_QUESTIONS q
JOIN RAG_ANSWERS a ON a.Q_ID = q.Q_ID
ORDER BY q.Q_ID;
