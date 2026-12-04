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
--    ※ 画像などで大きくなったリポジトリ（講座本体 learn-snowflake、約46MB）は clone に失敗した。
--      Snowflake から実行する SQL は、小さな専用リポジトリに分けておく。
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.DEVOPS COMMENT = 'Git リポジトリなど開発運用のオブジェクト';
USE SCHEMA SAKURA_COFFEE.DEVOPS;

CREATE OR REPLACE GIT REPOSITORY DEPLOY_REPO
  API_INTEGRATION = GITHUB_SAKURA
  ORIGIN          = 'https://github.com/engchina/sakura-coffee-deploy.git'
  -- GIT_CREDENTIALS = SAKURA_COFFEE.DEVOPS.GITHUB_PAT   -- 非公開リポジトリの場合
  COMMENT         = 'Snowflake から実行する SQL だけを置いたリポジトリ';

-- ③ ブランチとファイルを見る（Git リポジトリはステージのように扱える）
SHOW GIT BRANCHES IN DEPLOY_REPO;
LS @DEPLOY_REPO/branches/main/deploy/;

-- ファイルの中身を直接読む
SELECT $1 AS "内容"
FROM @DEPLOY_REPO/branches/main/deploy/mart_weekly_sales.sql
  (FILE_FORMAT => 'SAKURA_COFFEE.AI.WHOLE_FILE');

-- ④ リポジトリの SQL を実行する（Jinja テンプレートの変数 env を渡して、DEV 環境にデプロイ）
EXECUTE IMMEDIATE FROM @DEPLOY_REPO/branches/main/deploy/mart_weekly_sales.sql
  USING (env => 'DEV');

SELECT * FROM SAKURA_COFFEE.DEV_MART.V_STORE_WEEKLY_SALES
WHERE STORE_ID = 'S012'
ORDER BY WEEK_START DESC
LIMIT 8;

-- ⑤ GitHub で変更が push されたら（例：客単価 AVG_TICKET の列を追加）、最新を取り込んでから実行し直す
--    ※ ④ のスクリプトの CREATE SCHEMA で「現在のスキーマ」が DEV_MART に変わっているので、名前は完全修飾で書く
ALTER GIT REPOSITORY SAKURA_COFFEE.DEVOPS.DEPLOY_REPO FETCH;
SHOW GIT BRANCHES IN SAKURA_COFFEE.DEVOPS.DEPLOY_REPO;          -- commit_hash が新しいコミットに変わる

EXECUTE IMMEDIATE FROM @SAKURA_COFFEE.DEVOPS.DEPLOY_REPO/branches/main/deploy/mart_weekly_sales.sql
  USING (env => 'DEV');

SELECT WEEK_START, ORDERS, SALES, AVG_TICKET
FROM SAKURA_COFFEE.DEV_MART.V_STORE_WEEKLY_SALES
WHERE STORE_ID = 'S012'
ORDER BY WEEK_START DESC
LIMIT 8;
