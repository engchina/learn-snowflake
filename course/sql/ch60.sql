-- =========================================================
-- 第60章 第4〜6部のまとめ：棚卸し・コストの振り返り・止め忘れを見つけて止める
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE DATABASE SAKURA_COFFEE;

-- ① 作ったものの棚卸し：スキーマごと・表の種類ごとの数と大きさ
SELECT TABLE_SCHEMA,
       CASE WHEN IS_HYBRID  = 'YES' THEN 'HYBRID TABLE'
            WHEN IS_ICEBERG = 'YES' THEN 'ICEBERG TABLE'
            WHEN IS_DYNAMIC = 'YES' THEN 'DYNAMIC TABLE'
            ELSE TABLE_TYPE END                    AS KIND,
       COUNT(*)                                    AS OBJECTS,
       SUM(ROW_COUNT)                              AS NUM_ROWS,
       ROUND(SUM(BYTES) / POWER(1024, 2), 1)       AS MB
FROM SAKURA_COFFEE.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA <> 'INFORMATION_SCHEMA'
GROUP BY 1, 2
ORDER BY 1, 2;

--    表以外のもの：ステージ・プロシージャ・関数
SELECT 'STAGE' AS KIND, STAGE_SCHEMA AS SCHEMA_NAME, COUNT(*) AS OBJECTS FROM SAKURA_COFFEE.INFORMATION_SCHEMA.STAGES GROUP BY 1, 2
UNION ALL
SELECT 'PROCEDURE', PROCEDURE_SCHEMA, COUNT(*) FROM SAKURA_COFFEE.INFORMATION_SCHEMA.PROCEDURES GROUP BY 1, 2
UNION ALL
SELECT 'FUNCTION', FUNCTION_SCHEMA, COUNT(*) FROM SAKURA_COFFEE.INFORMATION_SCHEMA.FUNCTIONS GROUP BY 1, 2
ORDER BY 1, 2;

-- ② いくら使った？ サービスの種類ごとのクレジット（ACCOUNT_USAGE は数時間遅れて反映される）
SELECT SERVICE_TYPE,
       ROUND(SUM(CREDITS_USED_COMPUTE), 3)     AS COMPUTE,
       ROUND(SUM(CREDITS_USED_CLOUD_SERVICES), 3) AS CLOUD_SERVICES,
       ROUND(SUM(CREDITS_BILLED), 3)           AS BILLED
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_DAILY_HISTORY
WHERE USAGE_DATE >= DATEADD(DAY, -30, CURRENT_DATE())
GROUP BY SERVICE_TYPE
ORDER BY BILLED DESC;

-- ③ 止め忘れを探す：裏で動き続けて、料金がかかるもの
--    SHOW を4つ続けて実行し、->> の後の SELECT で1つの表にまとめる（$1 は直前、$2 はその前の結果）
SHOW DYNAMIC TABLES IN DATABASE SAKURA_COFFEE                 -- $4：ダイナミックテーブル（自動で更新される）
  ->> SHOW TASKS IN DATABASE SAKURA_COFFEE                    -- $3：タスク（決まった時間に動く）
  ->> SHOW CORTEX SEARCH SERVICES IN DATABASE SAKURA_COFFEE   -- $2：Cortex Search（索引を自動で更新する）
  ->> SHOW TABLES IN DATABASE SAKURA_COFFEE                   -- $1：自動クラスタリング・検索最適化
  ->> SELECT 'DYNAMIC TABLE' AS KIND, "schema_name" || '.' || "name" AS NAME, "scheduling_state" AS STATE,
             'ALTER DYNAMIC TABLE SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' SUSPEND;' AS STOP_SQL
      FROM $4 WHERE "scheduling_state" <> 'SUSPENDED'
      UNION ALL
      SELECT 'TASK', "schema_name" || '.' || "name", "state",
             'ALTER TASK SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' SUSPEND;'
      FROM $3 WHERE "state" = 'started'
      UNION ALL
      SELECT 'CORTEX SEARCH', "schema_name" || '.' || "name", 'indexing=' || "indexing_state" || ', serving=' || "serving_state",
             'ALTER CORTEX SEARCH SERVICE SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' SUSPEND INDEXING; ALTER CORTEX SEARCH SERVICE SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' SUSPEND SERVING;'
      FROM $2 WHERE "indexing_state" <> 'SUSPENDED' OR "serving_state" <> 'SUSPENDED'
      UNION ALL
      SELECT 'TABLE', "schema_name" || '.' || "name",
             'clustering=' || "automatic_clustering" || ', search_optimization=' || "search_optimization",
             IFF("automatic_clustering" = 'ON', 'ALTER TABLE SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' SUSPEND RECLUSTER;', '')
          || IFF("search_optimization" = 'ON', ' ALTER TABLE SAKURA_COFFEE.' || "schema_name" || '.' || "name" || ' DROP SEARCH OPTIMIZATION;', '')
      FROM $1 WHERE "automatic_clustering" = 'ON' OR "search_optimization" = 'ON'
      ORDER BY KIND, NAME;

-- ④ 見つかったものを止める（③の STOP_SQL を実行する。この講座で作った Cortex Search の場合）
ALTER CORTEX SEARCH SERVICE IF EXISTS SAKURA_COFFEE.AI.MANUAL_SEARCH SUSPEND INDEXING;
ALTER CORTEX SEARCH SERVICE IF EXISTS SAKURA_COFFEE.AI.MANUAL_SEARCH SUSPEND SERVING;
ALTER CORTEX SEARCH SERVICE IF EXISTS SAKURA_COFFEE.AI.REVIEW_SEARCH SUSPEND SERVING;

--    もう一度③を実行して、何も出てこなければ片付け完了

--    ウェアハウスも止める（自動停止があっても、すぐ止めたいとき）
-- ALTER WAREHOUSE SAKURA_WH SUSPEND;

-- ⑤ すべて削除する（必要なときだけ。第4〜6部で作ったスキーマ）
-- DROP SCHEMA IF EXISTS SAKURA_COFFEE.PERF;
-- DROP SCHEMA IF EXISTS SAKURA_COFFEE.AI;
