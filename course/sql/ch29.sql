-- =========================================================
-- 第29章 Git 連携と CI/CD：SQL を Git で管理して、Snowflake から実行する
-- =========================================================

-- ① GitHub への接続を許可する API 統合（アカウント管理者の仕事）
USE ROLE ACCOUNTADMIN;
CREATE OR REPLACE API INTEGRATION GITHUB_SAKURA
  API_PROVIDER         = git_https_api
  API_ALLOWED_PREFIXES = ('https://github.com/engchina')   -- 自分の GitHub ユーザー／組織に置き換える
  ENABLED              = TRUE
  COMMENT              = 'さくらコーヒーの GitHub リポジトリ用';

-- （非公開リポジトリの場合）個人アクセストークンをシークレットとして登録し、統合で許可する
-- CREATE OR REPLACE SECRET SAKURA_COFFEE.DEVOPS.GITHUB_PAT
--   TYPE = PASSWORD USERNAME = '<GitHubユーザー名>' PASSWORD = '<個人アクセストークン>';
-- ALTER API INTEGRATION GITHUB_SAKURA SET ALLOWED_AUTHENTICATION_SECRETS = (SAKURA_COFFEE.DEVOPS.GITHUB_PAT);

GRANT USAGE ON INTEGRATION GITHUB_SAKURA TO ROLE SYSADMIN;

-- ② Git リポジトリのクローンを Snowflake の中に作る
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.DEVOPS COMMENT = 'Git リポジトリなど開発運用のオブジェクト';
USE SCHEMA SAKURA_COFFEE.DEVOPS;

CREATE OR REPLACE GIT REPOSITORY COURSE_REPO
  API_INTEGRATION = GITHUB_SAKURA
  ORIGIN          = 'https://github.com/engchina/learn-snowflake.git'
  -- GIT_CREDENTIALS = SAKURA_COFFEE.DEVOPS.GITHUB_PAT   -- 非公開リポジトリの場合
  COMMENT         = 'この講座のリポジトリ';

-- ③ ブランチとファイルを見る（Git リポジトリはステージのように扱える）
SHOW GIT BRANCHES IN COURSE_REPO;
LS @COURSE_REPO/branches/main/deploy/;

-- ファイルの中身を直接読む
SELECT $1 AS "内容"
FROM @COURSE_REPO/branches/main/deploy/mart_weekly_sales.sql
  (FILE_FORMAT => 'SAKURA_COFFEE.AI.WHOLE_FILE');

-- ④ リポジトリの SQL を実行する（Jinja テンプレートの変数 env を渡して、DEV 環境にデプロイ）
EXECUTE IMMEDIATE FROM @COURSE_REPO/branches/main/deploy/mart_weekly_sales.sql
  USING (env => 'DEV');

SELECT * FROM SAKURA_COFFEE.DEV_MART.V_STORE_WEEKLY_SALES
WHERE STORE_ID = 'S012'
ORDER BY WEEK_START DESC
LIMIT 8;

-- ⑤ GitHub で変更が push されたら、最新を取り込んでから実行し直す
ALTER GIT REPOSITORY COURSE_REPO FETCH;
