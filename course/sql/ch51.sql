-- =========================================================
-- 第51章 組織とアカウント：アカウント識別子・ORGADMIN・パラメータの階層
-- =========================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE SAKURA_WH;

-- ① いまのアカウントは、どの組織の、どのリージョンにある？
SELECT CURRENT_ORGANIZATION_NAME()                              AS ORG_NAME,
       CURRENT_ACCOUNT_NAME()                                   AS ACCOUNT_NAME,
       CURRENT_ORGANIZATION_NAME() || '-' || CURRENT_ACCOUNT_NAME() AS ACCOUNT_IDENTIFIER,   -- 組織名-アカウント名（おすすめの形）
       CURRENT_ACCOUNT()                                        AS ACCOUNT_LOCATOR,      -- アカウントロケーター（古い形）
       CURRENT_REGION()                                         AS REGION,
       CURRENT_VERSION()                                        AS SNOWFLAKE_VERSION;

-- ② ORGADMIN：組織の中のアカウントを一覧にする
USE ROLE ORGADMIN;
SHOW ACCOUNTS
  ->> SELECT "account_name", "edition", "snowflake_region", "created_on", "comment"
      FROM $1
      ORDER BY "created_on";

--    組織で使えるリージョン（AWS の ap-northeast：東京・ソウル・大阪）
SHOW REGIONS
  ->> SELECT "snowflake_region", "cloud", "region", "display_name"
      FROM $1
      WHERE "cloud" = 'aws' AND "region" LIKE 'ap-northeast-%';

-- ③ 組織全体の使用量（ORGANIZATION_USAGE）：アカウントごとに、どのサービスでどれだけ使ったか
SELECT ACCOUNT_NAME, SERVICE_TYPE, ROUND(SUM(CREDITS_USED), 2) AS CREDITS
FROM SNOWFLAKE.ORGANIZATION_USAGE.METERING_DAILY_HISTORY
WHERE USAGE_DATE >= DATEADD(DAY, -30, CURRENT_DATE())
GROUP BY ACCOUNT_NAME, SERVICE_TYPE
ORDER BY ACCOUNT_NAME, CREDITS DESC;

-- ④ パラメータの階層：アカウント → ユーザー → セッション（後ろほど優先）
USE ROLE ACCOUNTADMIN;
ALTER ACCOUNT SET STATEMENT_TIMEOUT_IN_SECONDS = 3600;        -- アカウント全体：1時間で打ち切る
ALTER SESSION SET STATEMENT_TIMEOUT_IN_SECONDS = 600;         -- このセッションだけ：10分で打ち切る
ALTER WAREHOUSE SAKURA_WH SET STATEMENT_TIMEOUT_IN_SECONDS = 300;   -- ウェアハウスにも同じパラメータがある

--    3か所の値を並べる（->> でつないだ SHOW の結果は、$1 が直前、$2 がその前、$3 がさらに前）
SHOW PARAMETERS LIKE 'STATEMENT_TIMEOUT_IN_SECONDS' IN ACCOUNT
  ->> SHOW PARAMETERS LIKE 'STATEMENT_TIMEOUT_IN_SECONDS' IN SESSION
  ->> SHOW PARAMETERS LIKE 'STATEMENT_TIMEOUT_IN_SECONDS' IN WAREHOUSE SAKURA_WH
  ->> SELECT 'IN ACCOUNT' AS SHOWN_FOR, "value", "default", "level" FROM $3
      UNION ALL SELECT 'IN SESSION', "value", "default", "level" FROM $2
      UNION ALL SELECT 'IN WAREHOUSE', "value", "default", "level" FROM $1;
--    このセッションで SAKURA_WH を使うと、セッション（600秒）とウェアハウス（300秒）の短いほう＝300秒で打ち切られる

--    元に戻す
ALTER WAREHOUSE SAKURA_WH UNSET STATEMENT_TIMEOUT_IN_SECONDS;
ALTER SESSION UNSET STATEMENT_TIMEOUT_IN_SECONDS;
ALTER ACCOUNT UNSET STATEMENT_TIMEOUT_IN_SECONDS;

-- ⑤ （参考）ORGADMIN で、新しいアカウントを作る。料金がかかるので、この講座では実行しない
--    第57章（事業継続）では、こうして作った2つ目のアカウント SAKURA_DR を使う
-- USE ROLE ORGADMIN;
-- CREATE ACCOUNT SAKURA_DR
--   ADMIN_NAME = DR_ADMIN
--   ADMIN_PASSWORD = '<強いパスワード>'
--   MUST_CHANGE_PASSWORD = TRUE
--   EMAIL = '<管理者のメールアドレス>'
--   EDITION = ENTERPRISE
--   REGION = AWS_AP_NORTHEAST_1          -- 別のリージョンにも作れる（例：AWS_AP_NORTHEAST_3 ＝大阪）
--   COMMENT = '事業継続（DR）用';
--
--    アカウントでデータベースのレプリケーションを使えるようにする（第57章）
-- SELECT SYSTEM$GLOBAL_ACCOUNT_SET_PARAMETER('<組織名>.SAKURA_DR', 'ENABLE_ACCOUNT_DATABASE_REPLICATION', 'true');
