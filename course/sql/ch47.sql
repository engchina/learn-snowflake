-- =========================================================
-- 第47章 Cortex Agents を SQL で作る：仕様（YAML）・ツールの使い分け・SQL から呼び出す
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.AI;

-- ① エージェントを SQL で作る：2つのツール（数字は Analyst、マニュアルは Search）
CREATE OR REPLACE AGENT HQ_ASSISTANT
  COMMENT = '本部スタッフ向けアシスタント（売上の数字と店舗マニュアル）'
  PROFILE = '{"display_name": "本部アシスタント", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  orchestration:
    budget:
      seconds: 60
      tokens: 16000
  instructions:
    orchestration: |
      売上・店舗数・在庫など数字の質問には sales_analyst を使う。
      店舗の運営ルール・マニュアル・衛生・返金・会員制度の質問には manual_search を使う。
      両方が必要な質問では、両方のツールを使ってから答える。
    response: |
      日本語で、結論を先に、3文以内で答える。金額は「円」を付け、3桁ごとにカンマで区切る。
      マニュアルを根拠にしたときは、文書名を添える。わからないことは推測せず、わからないと答える。
    sample_questions:
      - question: "11月の地域別の1店あたり売上は？"
      - question: "エスプレッソマシンに E41 と出たら、どうすればいい？"
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: sales_analyst
        description: "さくらコーヒーの売上・店舗数・1店あたり売上・豆の在庫を、セマンティックビューから集計する"
    - tool_spec:
        type: cortex_search
        name: manual_search
        description: "店舗マニュアル（接客・衛生・返金・会員制度・マシン保守・季節メニュー）を検索する"
  tool_resources:
    sales_analyst:
      semantic_view: SAKURA_COFFEE.ANALYTICS.SV_SALES_PRO
      execution_environment:
        type: warehouse
        warehouse: SAKURA_WH
    manual_search:
      search_service: SAKURA_COFFEE.AI.MANUAL_SEARCH
      max_results: 3
      title_column: TITLE
      id_column: FILE_NAME
  $$;

-- ② 作ったエージェントの仕様を確かめる（ツールの一覧）
DESCRIBE AGENT HQ_ASSISTANT;
SELECT t.VALUE:tool_spec:name::STRING        AS TOOL_NAME,
       t.VALUE:tool_spec:type::STRING        AS TOOL_TYPE,
       t.VALUE:tool_spec:description::STRING AS DESCRIPTION
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) d,
     LATERAL FLATTEN(PARSE_JSON(d."agent_spec"):tools) t;

-- ③ SQL からエージェントに質問する：数字の質問
CREATE OR REPLACE TEMPORARY TABLE AGENT_RUNS (Q_ID NUMBER, QUESTION STRING, RESPONSE VARIANT);

INSERT INTO AGENT_RUNS
SELECT 1, '11月の地域別の1店あたり売上は？',
       TRY_PARSE_JSON(SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
         'SAKURA_COFFEE.AI.HQ_ASSISTANT',
         $${"messages": [{"role": "user", "content": [{"type": "text", "text": "11月の地域別の1店あたり売上は？"}]}]}$$));

-- ④ マニュアルの質問
INSERT INTO AGENT_RUNS
SELECT 2, 'エスプレッソマシンに E41 と出たら、どうすればいい？',
       TRY_PARSE_JSON(SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
         'SAKURA_COFFEE.AI.HQ_ASSISTANT',
         $${"messages": [{"role": "user", "content": [{"type": "text", "text": "エスプレッソマシンに E41 と出たら、どうすればいい？"}]}]}$$));

-- ⑤ 両方が必要な質問
INSERT INTO AGENT_RUNS
SELECT 3, '11月にいちばん売上の多かった地域はどこ？ その地域の店で、モバイルオーダーで長く待たせたときの対応も教えて',
       TRY_PARSE_JSON(SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
         'SAKURA_COFFEE.AI.HQ_ASSISTANT',
         $${"messages": [{"role": "user", "content": [{"type": "text", "text": "11月にいちばん売上の多かった地域はどこ？ その地域の店で、モバイルオーダーで長く待たせたときの対応も教えて"}]}]}$$));

--    どのツールを使い、何と答えたか
SELECT r.Q_ID, r.QUESTION,
       ARRAY_AGG(DISTINCT c.VALUE:tool_use:name::STRING)           AS TOOLS_USED,
       LISTAGG(IFF(c.VALUE:type = 'text', c.VALUE:text::STRING, NULL), '') AS ANSWER
FROM AGENT_RUNS r,
     LATERAL FLATTEN(r.RESPONSE:content) c
GROUP BY r.Q_ID, r.QUESTION
ORDER BY r.Q_ID;

-- ⑥ エージェントの中で何が起きたか：Analyst が作った SQL と、検証済みの質問を使ったかを見る
SELECT c.INDEX                                               AS STEP,
       c.VALUE:tool_use:name::STRING                         AS TOOL,
       c.VALUE:tool_use:input:verified_query_used::BOOLEAN   AS VERIFIED_QUERY_USED,
       c.VALUE:tool_use:input:sql::STRING                    AS GENERATED_SQL
FROM AGENT_RUNS r,
     LATERAL FLATTEN(r.RESPONSE:content) c
WHERE r.Q_ID = 1 AND c.VALUE:type = 'tool_use'
ORDER BY c.INDEX;
