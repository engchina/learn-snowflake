-- =========================================================
-- 第57章 事業継続：レプリケーション・フェイルオーバー・クライアントリダイレクト
-- =========================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE SAKURA_WH;

-- ① レプリケーションできるアカウント：組織の中で、レプリケーションを有効にしたアカウント
--    （有効にするのは ORGADMIN。第51章の SYSTEM$GLOBAL_ACCOUNT_SET_PARAMETER を参照）
SHOW REPLICATION ACCOUNTS
  ->> SELECT "snowflake_region", "account_name", "comment" FROM $1;

-- ② レプリケーションするデータベース（この章では、小さい練習用のデータベースで試す）
CREATE DATABASE IF NOT EXISTS REPL_TEST COMMENT = '第57章：レプリケーションの練習';
CREATE OR REPLACE TABLE REPL_TEST.PUBLIC.DAILY_STORE_SALES AS
  SELECT * FROM SAKURA_COFFEE.MART.DAILY_STORE_SALES;

-- ③ レプリケーショングループ（プライマリ）：何を・どのアカウントへ・どのくらいの間隔で
--    組織名は CURRENT_ORGANIZATION_NAME() で組み立てる
SET CREATE_RG_SQL = 'CREATE REPLICATION GROUP IF NOT EXISTS SAKURA_RG'
  || ' OBJECT_TYPES = DATABASES ALLOWED_DATABASES = REPL_TEST'
  || ' ALLOWED_ACCOUNTS = ' || CURRENT_ORGANIZATION_NAME() || '.SAKURA_DR'
  || ' REPLICATION_SCHEDULE = ''10 MINUTE''';
EXECUTE IMMEDIATE $CREATE_RG_SQL;

SHOW REPLICATION GROUPS
  ->> SELECT "account_name", "name", "is_primary", "object_types", "allowed_accounts", "replication_schedule"
      FROM $1;   -- セカンダリを作ると、相手のアカウントの行も見える

-- ④ フェイルオーバーグループ：セカンダリを「プライマリに昇格」できるグループ（Business Critical 以上）
--    Enterprise では、エラーになる
SET CREATE_FG_SQL = 'CREATE FAILOVER GROUP IF NOT EXISTS SAKURA_FG'
  || ' OBJECT_TYPES = USERS, ROLES, WAREHOUSES, DATABASES ALLOWED_DATABASES = REPL_TEST'
  || ' ALLOWED_ACCOUNTS = ' || CURRENT_ORGANIZATION_NAME() || '.SAKURA_DR';
EXECUTE IMMEDIATE $CREATE_FG_SQL;

--    Business Critical なら、障害のときに DR 側で実行する
-- ALTER FAILOVER GROUP SAKURA_FG PRIMARY;                          -- DR 側をプライマリにする（フェイルオーバー）
--    クライアントリダイレクト：アプリの接続先 URL を変えずに、つなぐ先のアカウントを切り替える
-- CREATE CONNECTION SAKURA_CONN;
-- ALTER CONNECTION SAKURA_CONN ENABLE FAILOVER TO ACCOUNTS <組織名>.SAKURA_DR;
-- ALTER CONNECTION SAKURA_CONN PRIMARY;                            -- DR 側で実行すると、接続先が DR に切り替わる

-- ⑤ セカンダリ（SAKURA_DR のアカウントで実行する）
--    SHOW REPLICATION GROUPS の is_primary = 'true' の行が、プライマリ（組織名.アカウント名）
-- USE ROLE ACCOUNTADMIN;
-- SHOW REPLICATION GROUPS LIKE 'SAKURA_RG';
-- SET REPLICA_SQL = (SELECT 'CREATE REPLICATION GROUP IF NOT EXISTS SAKURA_RG AS REPLICA OF '
--   || "organization_name" || '.' || "account_name" || '.SAKURA_RG'
--   FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) WHERE "is_primary" = 'true');
-- EXECUTE IMMEDIATE $REPLICA_SQL;
-- ALTER REPLICATION GROUP SAKURA_RG REFRESH;                       -- すぐに1回コピーする（あとは10分ごと）
-- SELECT PHASE_NAME, START_TIME, END_TIME, PROGRESS
-- FROM TABLE(REPL_TEST.INFORMATION_SCHEMA.REPLICATION_GROUP_REFRESH_PROGRESS('SAKURA_RG'));
-- SELECT COUNT(*) AS ROWS_IN_REPLICA FROM REPL_TEST.PUBLIC.DAILY_STORE_SALES;   -- 読める
-- DELETE FROM REPL_TEST.PUBLIC.DAILY_STORE_SALES;                  -- 書けない（セカンダリは読むだけ）
-- DROP REPLICATION GROUP IF EXISTS SAKURA_RG;                      -- 後片付け（DR 側）
-- DROP DATABASE IF EXISTS REPL_TEST;

-- ⑥ 後片付け
DROP REPLICATION GROUP IF EXISTS SAKURA_RG;
DROP DATABASE IF EXISTS REPL_TEST;
USE ROLE SYSADMIN;
