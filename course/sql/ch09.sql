-- =========================================================
-- 第9章 半構造化データ（JSON）を扱う：アプリのイベントログ
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① JSON 用のファイル形式とステージ
CREATE OR REPLACE FILE FORMAT JSON_GZ
  TYPE = JSON
  COMPRESSION = GZIP
  COMMENT = 'gzip圧縮の JSON Lines';

CREATE OR REPLACE STAGE APP_STAGE
  DIRECTORY = (ENABLE = TRUE)
  FILE_FORMAT = JSON_GZ
  COMMENT = 'モバイルアプリのログ置き場';

-- （ここで画面から data/output/app_events/app_events.json.gz を APP_STAGE にアップロード）

-- ② ステージの JSON をそのままのぞく（$1 が JSON 1行分）
SELECT $1 FROM @APP_STAGE LIMIT 5;

-- ③ JSON を「そのまま」入れるテーブル（VARIANT 型）
CREATE OR REPLACE TABLE APP_EVENTS (
  RAW        VARIANT       COMMENT 'イベント1件分のJSON',
  FILE_NAME  VARCHAR       COMMENT '取り込み元ファイル',
  LOADED_AT  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP() COMMENT '取り込み日時'
) COMMENT = 'モバイルアプリのイベントログ（JSONのまま保存）';

COPY INTO APP_EVENTS (RAW, FILE_NAME)
FROM (SELECT $1, METADATA$FILENAME FROM @APP_STAGE);

-- ④ パス記法（: と .）で中身を取り出し、:: で型を付ける
SELECT RAW:event_id::STRING           AS EVENT_ID,
       RAW:event_ts::TIMESTAMP_TZ     AS EVENT_TS,
       RAW:event_type::STRING         AS EVENT_TYPE,
       RAW:user.customer_id::STRING   AS CUSTOMER_ID,
       RAW:device.os::STRING          AS OS,
       RAW:device.app_version::STRING AS APP_VERSION,
       RAW:properties                 AS PROPERTIES
FROM APP_EVENTS
LIMIT 10;

-- ⑤ イベントの種類 × OS で集計
SELECT RAW:event_type::STRING AS "イベント",
       RAW:device.os::STRING  AS "OS",
       COUNT(*)               AS "件数"
FROM APP_EVENTS
GROUP BY 1, 2
ORDER BY 1, 2;

-- ⑥ 配列を行に展開する（LATERAL FLATTEN）：購入イベントの商品明細
SELECT e.RAW:event_id::STRING        AS EVENT_ID,
       i.INDEX                       AS ITEM_NO,
       i.VALUE:product_id::STRING    AS PRODUCT_ID,
       i.VALUE:price::NUMBER         AS PRICE
FROM APP_EVENTS e,
     LATERAL FLATTEN(INPUT => e.RAW:properties.items) i
WHERE e.RAW:event_type::STRING = 'purchase'
LIMIT 10;

-- ⑦ 展開した結果を商品マスタと JOIN：アプリで人気の商品
SELECT p.PRODUCT_NAME AS "商品",
       COUNT(*)       AS "アプリでの購入数"
FROM APP_EVENTS e,
     LATERAL FLATTEN(INPUT => e.RAW:properties.items) i
JOIN PRODUCTS p ON p.PRODUCT_ID = i.VALUE:product_id::STRING
GROUP BY 1
ORDER BY 2 DESC
LIMIT 10;

-- ⑧ アプリのバージョン別ファネル（閲覧 → カート → 購入）
SELECT RAW:device.app_version::STRING              AS "アプリVer",
       COUNT_IF(RAW:event_type::STRING = 'view_menu')   AS "メニュー閲覧",
       COUNT_IF(RAW:event_type::STRING = 'add_to_cart') AS "カート追加",
       COUNT_IF(RAW:event_type::STRING = 'purchase')    AS "購入",
       ROUND("購入" / "メニュー閲覧" * 100, 1)           AS "購入率%"
FROM APP_EVENTS
GROUP BY 1
ORDER BY 1;

-- ⑨ 分析しやすい「表」の形にして保存
CREATE OR REPLACE TABLE SAKURA_COFFEE.ANALYTICS.FCT_APP_EVENTS
  COMMENT = 'アプリイベント（JSONを列に展開済み）'
AS
SELECT RAW:event_id::STRING           AS EVENT_ID,
       RAW:event_ts::TIMESTAMP_TZ     AS EVENT_TS,
       RAW:event_type::STRING         AS EVENT_TYPE,
       RAW:user.customer_id::STRING   AS CUSTOMER_ID,
       RAW:user.member_rank::STRING   AS MEMBER_RANK,
       RAW:device.os::STRING          AS OS,
       RAW:device.app_version::STRING AS APP_VERSION,
       RAW:properties.store_id::STRING    AS STORE_ID,
       RAW:properties.coupon_code::STRING AS COUPON_CODE
FROM APP_EVENTS;

SELECT COUNT(*) FROM SAKURA_COFFEE.ANALYTICS.FCT_APP_EVENTS;
