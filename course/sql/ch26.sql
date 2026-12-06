-- =========================================================
-- 第26章 Cortex Agents と Snowflake Intelligence で「店長アシスタント」を作る
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.AI;

-- ① エージェントに渡す「道具（ツール）」その1：マニュアル検索関数
--    キーワード（スペース区切りで複数可）を含むマニュアルの箇所を返す。
--    ※ 第24章で Cortex Search サービス（MANUAL_SEARCH）を作ってあれば、そちらをツールにするのがおすすめ
CREATE OR REPLACE FUNCTION SEARCH_MANUAL(KEYWORDS VARCHAR)
RETURNS VARCHAR
COMMENT = '店舗マニュアルから、キーワードを含む箇所を探して返す'
AS
$$
  SELECT COALESCE(LISTAGG(DISTINCT c.CHUNK, '\n'), '該当する記載は見つかりませんでした')
  FROM SAKURA_COFFEE.AI.MANUAL_CHUNKS c,
       TABLE(SPLIT_TO_TABLE(KEYWORDS, ' ')) k
  WHERE c.CHUNK ILIKE '%' || TRIM(k.VALUE) || '%'
$$;

-- 動作確認
SELECT SEARCH_MANUAL('モバイルオーダー 返金') AS "検索結果";

-- ② 道具その2：第25章のセマンティックビュー SV_SALES（Cortex Analyst）
--    → エージェントの作成画面（Agent Studio）で、ツールとして追加する

-- ③ エージェントを使えるロールを決める（店長ロールにも使わせる）
GRANT USAGE ON SCHEMA SAKURA_COFFEE.AI               TO ROLE SC_STORE_MANAGER;
GRANT USAGE ON FUNCTION SEARCH_MANUAL(VARCHAR)       TO ROLE SC_STORE_MANAGER;
GRANT SELECT ON TABLE SAKURA_COFFEE.AI.MANUAL_CHUNKS TO ROLE SC_STORE_MANAGER;

-- ④ （Agent Studio でエージェントを作ったあと）店長ロールにも使わせる
--    ※ 画面で作ったエージェントの所有者は、そのとき使っていたロール（この講座では ACCOUNTADMIN）
USE ROLE ACCOUNTADMIN;
GRANT USAGE ON AGENT SAKURA_COFFEE.AI.STORE_ASSISTANT TO ROLE SC_STORE_MANAGER;

-- 作ったエージェントを確認
SHOW AGENTS IN SCHEMA SAKURA_COFFEE.AI;
