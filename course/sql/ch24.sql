-- =========================================================
-- 第24章 Cortex Search で店舗マニュアルを検索する
-- ⚠️ ③ 以降（Cortex Search / AI_COMPLETE）はトライアルアカウントでは使えない。有料アカウントで実行する
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;

-- ① AI 用のスキーマと、文書置き場のステージ
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.AI COMMENT = 'AI・検索用のオブジェクト';
USE SCHEMA SAKURA_COFFEE.AI;

CREATE OR REPLACE STAGE DOC_STAGE
  DIRECTORY  = (ENABLE = TRUE)
  ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')      -- AI でファイルを読むときはサーバー側暗号化にしておく
  COMMENT    = '店舗マニュアル（文書）の置き場';

-- （画面で data/output/manuals/*.md の6ファイルを DOC_STAGE にアップロードした後）
LIST @DOC_STAGE;

-- ② 文書をテーブルに取り込み、検索しやすい大きさ（チャンク）に分ける
--    ファイル全体を1つの値として読むファイル形式
CREATE OR REPLACE FILE FORMAT WHOLE_FILE
  TYPE = CSV FIELD_DELIMITER = NONE RECORD_DELIMITER = NONE ESCAPE_UNENCLOSED_FIELD = NONE;

CREATE OR REPLACE TABLE MANUALS AS
SELECT METADATA$FILENAME                                  AS FILE_NAME,
       LTRIM(SPLIT_PART(REPLACE($1, '\r', ''), '\n', 1), '# ') AS TITLE,  -- 1行目（# 見出し）がタイトル
       REPLACE($1, '\r', '')                             AS CONTENT     -- Windows の改行（CRLF）の \r を取り除く
FROM @DOC_STAGE (FILE_FORMAT => 'WHOLE_FILE');

-- 箇条書き1つ＝1チャンク。どの文書の話かわかるよう、タイトルを先頭に付ける
CREATE OR REPLACE TABLE MANUAL_CHUNKS AS
SELECT m.FILE_NAME,
       m.TITLE,
       s.INDEX                                            AS LINE_NO,
       m.TITLE || '：' || LTRIM(s.VALUE, '- ')            AS CHUNK
FROM MANUALS m,
     LATERAL SPLIT_TO_TABLE(m.CONTENT, '\n') s
WHERE s.VALUE LIKE '- %';

SELECT TITLE, CHUNK FROM MANUAL_CHUNKS ORDER BY FILE_NAME, LINE_NO;

-- ③ Cortex Search サービスを作る（ベクトル検索＋キーワード検索のハイブリッド）
CREATE OR REPLACE CORTEX SEARCH SERVICE MANUAL_SEARCH
  ON CHUNK                                   -- 検索する列
  ATTRIBUTES TITLE                           -- 絞り込みに使える列
  WAREHOUSE = SAKURA_WH
  TARGET_LAG = '1 day'                       -- 元テーブルの変更を、1日以内に反映
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'   -- 日本語に対応した多言語モデル
AS
SELECT CHUNK, TITLE, FILE_NAME FROM MANUAL_CHUNKS;

-- ④ 自然文で検索する（キーワードが一致しなくても、意味が近いものが見つかる）
SELECT r.VALUE:TITLE::STRING AS "文書", r.VALUE:CHUNK::STRING AS "該当箇所"
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
       'SAKURA_COFFEE.AI.MANUAL_SEARCH',
       '{"query": "コーヒーマシンの圧が弱いときはどうする？", "columns": ["TITLE", "CHUNK"], "limit": 3}'
     )):results)) r;

-- 属性で絞り込む（返金ポリシーの中だけを検索）
SELECT r.VALUE:CHUNK::STRING AS "該当箇所"
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
       'SAKURA_COFFEE.AI.MANUAL_SEARCH',
       '{"query": "モバイルオーダーで待たされた", "columns": ["CHUNK"],
         "filter": {"@eq": {"TITLE": "返金・交換ポリシー"}}, "limit": 2}'
     )):results)) r;

-- ⑤ RAG：検索で見つけた箇所だけを根拠に、AI に回答を書かせる
SET question = '大宮駅店でモバイルオーダーの受け取りが20分遅れたお客様がいます。どう対応すればいいですか？';

WITH hits AS (
  SELECT LISTAGG(r.VALUE:CHUNK::STRING, '\n') AS CONTEXT
  FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
         'SAKURA_COFFEE.AI.MANUAL_SEARCH',
         '{"query": "モバイルオーダーの受け取りが20分遅れたお客様への対応", "columns": ["CHUNK"], "limit": 4}'   -- 引数は文字列の定数で書く
       )):results)) r
)
SELECT CONTEXT AS "根拠にしたマニュアル",
       AI_COMPLETE('claude-sonnet-4-5',
         'あなたはさくらコーヒーの店舗サポート担当です。次の【マニュアル】に書かれている内容だけを根拠に、' ||
         '【質問】に日本語で簡潔に答えてください。マニュアルに書かれていないことは「マニュアルに記載がありません」と答えてください。' ||
         '\n【マニュアル】\n' || CONTEXT || '\n【質問】\n' || $question) AS "AIの回答"
FROM hits;
