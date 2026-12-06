-- =========================================================
-- 第54章 ウェアハウスを設計する：マルチクラスター・クエリアクセラレーション・Snowpark 最適化・リソースモニター
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;

-- ① マルチクラスターウェアハウス：同時に使う人が増えたら、同じサイズのクラスターを自動で足す（Enterprise 以上）
CREATE OR REPLACE WAREHOUSE SAKURA_BI_WH
  WAREHOUSE_SIZE = XSMALL
  MIN_CLUSTER_COUNT = 1                     -- 空いているときは1つ
  MAX_CLUSTER_COUNT = 3                     -- 混んだら3つまで
  SCALING_POLICY = STANDARD                 -- 待ちが出たらすぐ足す（ECONOMY：しばらく混み続けたら足す）
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  COMMENT = '第54章：店長ダッシュボード用（同時に使う人が多い）';
USE WAREHOUSE SAKURA_WH;                    -- CREATE WAREHOUSE をすると、作ったウェアハウスに切り替わる。元に戻す

-- ② クエリアクセラレーション（QAS）：大きなスキャンの一部を、共有の計算資源に肩代わりさせる
ALTER WAREHOUSE SAKURA_BI_WH SET
  ENABLE_QUERY_ACCELERATION = TRUE
  QUERY_ACCELERATION_MAX_SCALE_FACTOR = 4;  -- ウェアハウスの大きさの4倍まで借りる（0 は上限なし）

--    大きなスキャンをするクエリを、QAS を有効にした SAKURA_BI_WH で実行する
USE WAREHOUSE SAKURA_BI_WH;
ALTER SESSION SET USE_CACHED_RESULT = FALSE;                 -- 結果のキャッシュを使わない
SELECT O_ORDERPRIORITY, COUNT(*) AS ORDERS, SUM(O_TOTALPRICE) AS TOTAL
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.ORDERS                -- 15億行
WHERE O_TOTALPRICE > 500000                                  -- 高額の注文だけ（日付で絞れないので、全部読む）
GROUP BY O_ORDERPRIORITY
ORDER BY O_ORDERPRIORITY;

--    QAS が使われたか（accelerated）、使えそうか（eligible）、使えないか（ineligible）
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS ESTIMATE;
ALTER SESSION UNSET USE_CACHED_RESULT;
USE WAREHOUSE SAKURA_WH;
--    QAS が効きそうなクエリは、ACCOUNT_USAGE.QUERY_ACCELERATION_ELIGIBLE で、ウェアハウスごとに探せる

-- ③ Snowpark 最適化ウェアハウス：1ノードあたりのメモリが16倍。大きなデータで機械学習を学習させるとき
CREATE OR REPLACE WAREHOUSE SAKURA_ML_WH
  WAREHOUSE_TYPE = 'SNOWPARK-OPTIMIZED'
  WAREHOUSE_SIZE = MEDIUM
  AUTO_SUSPEND = 60
  INITIALLY_SUSPENDED = TRUE                -- 作るだけ。起動しなければ料金はかからない
  COMMENT = '第54章：機械学習の学習用（メモリが多い）';
USE WAREHOUSE SAKURA_WH;                    -- 戻さないと、次のクエリで SAKURA_ML_WH が起動してしまう

SHOW WAREHOUSES LIKE 'SAKURA%'
  ->> SELECT "name", "state", "type", "size", "min_cluster_count" AS min_c, "max_cluster_count" AS max_c,
             "scaling_policy", "enable_query_acceleration" AS qas, "resource_constraint"
      FROM $1
      ORDER BY "name";

-- ④ リソースモニター：クレジットの使いすぎを止める（作れるのは ACCOUNTADMIN だけ）
USE ROLE ACCOUNTADMIN;
CREATE OR REPLACE RESOURCE MONITOR SAKURA_BI_RM
  WITH CREDIT_QUOTA = 10                    -- 1か月に10クレジットまで
       FREQUENCY = MONTHLY
       START_TIMESTAMP = IMMEDIATELY
  TRIGGERS ON 75 PERCENT DO NOTIFY          -- 75%：知らせる
           ON 100 PERCENT DO SUSPEND        -- 100%：実行中のクエリが終わったら止める
           ON 110 PERCENT DO SUSPEND_IMMEDIATE;  -- 110%：実行中のクエリも取り消して止める

ALTER WAREHOUSE SAKURA_BI_WH SET RESOURCE_MONITOR = SAKURA_BI_RM;

SHOW RESOURCE MONITORS LIKE 'SAKURA%'
  ->> SELECT "name", "credit_quota", "used_credits", "remaining_credits", "level", "frequency",
             "notify_at", "suspend_at", "suspend_immediately_at"
      FROM $1;

-- ⑤ ウェアハウスの混み具合と使ったクレジット
--    AVG_RUNNING：平均で何本のクエリが動いていたか、AVG_QUEUED_LOAD：混んで待たされたクエリ（多いならマルチクラスターを考える）
SELECT START_TIME, AVG_RUNNING, AVG_QUEUED_LOAD, AVG_QUEUED_PROVISIONING, AVG_BLOCKED
FROM TABLE(SAKURA_COFFEE.INFORMATION_SCHEMA.WAREHOUSE_LOAD_HISTORY(
       DATE_RANGE_START => DATEADD(HOUR, -24, CURRENT_TIMESTAMP()),
       WAREHOUSE_NAME => 'SAKURA_WH'))
WHERE AVG_RUNNING > 0
ORDER BY START_TIME DESC
LIMIT 10;

--    ウェアハウスごとの、この30日のクレジット（ACCOUNT_USAGE は最大3時間遅れる）
SELECT WAREHOUSE_NAME,
       ROUND(SUM(CREDITS_USED_COMPUTE), 2)        AS COMPUTE_CREDITS,
       ROUND(SUM(CREDITS_USED_CLOUD_SERVICES), 2) AS CLOUD_SERVICES_CREDITS,
       ROUND(SUM(CREDITS_USED), 2)                AS CREDITS
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE START_TIME >= DATEADD(DAY, -30, CURRENT_TIMESTAMP())
GROUP BY WAREHOUSE_NAME
ORDER BY CREDITS DESC;

-- ⑥ 後片付け：この章で作ったウェアハウスとリソースモニターを消す
DROP WAREHOUSE IF EXISTS SAKURA_BI_WH;
DROP WAREHOUSE IF EXISTS SAKURA_ML_WH;
DROP RESOURCE MONITOR IF EXISTS SAKURA_BI_RM;
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
