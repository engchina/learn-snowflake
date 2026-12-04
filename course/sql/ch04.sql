-- =========================================================
-- 第4章 データベース・スキーマ・テーブルを作る
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;

-- ① データベース（いちばん大きな箱）
CREATE DATABASE IF NOT EXISTS SAKURA_COFFEE
  COMMENT = 'さくらコーヒー 分析基盤';

-- ② スキーマ（データベースの中の部屋）
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.RAW
  COMMENT = '基幹システムから取り込んだままのデータ';
CREATE SCHEMA IF NOT EXISTS SAKURA_COFFEE.ANALYTICS
  COMMENT = '分析用に整えたデータ';

-- ③ これから作業する場所を指定（コンテキスト）
USE SCHEMA SAKURA_COFFEE.RAW;

-- ④ テーブル（データを入れる棚）：注文ヘッダー
CREATE OR REPLACE TABLE ORDERS (
  ORDER_ID        VARCHAR(12)    NOT NULL  COMMENT '注文ID',
  ORDER_TS        TIMESTAMP_NTZ  NOT NULL  COMMENT '注文日時',
  STORE_ID        VARCHAR(4)     NOT NULL  COMMENT '店舗ID',
  CUSTOMER_ID     VARCHAR(7)               COMMENT '会員ID（非会員は NULL）',
  CHANNEL         VARCHAR(20)              COMMENT '販売チャネル（店頭／モバイルオーダー／デリバリー）',
  PAYMENT_METHOD  VARCHAR(20)              COMMENT '支払方法',
  TOTAL_AMOUNT    NUMBER(10,0)             COMMENT '合計金額（税抜・円）',
  CONSTRAINT PK_ORDERS PRIMARY KEY (ORDER_ID)
) COMMENT = '注文ヘッダー（1注文＝1行）';

-- ⑤ 注文明細
CREATE OR REPLACE TABLE ORDER_ITEMS (
  ORDER_ID     VARCHAR(12)   NOT NULL  COMMENT '注文ID',
  LINE_NO      NUMBER(3,0)   NOT NULL  COMMENT '明細行番号',
  PRODUCT_ID   VARCHAR(4)    NOT NULL  COMMENT '商品ID',
  QUANTITY     NUMBER(3,0)   NOT NULL  COMMENT '数量',
  UNIT_PRICE   NUMBER(8,0)   NOT NULL  COMMENT '単価（税抜・円）',
  DISCOUNT     NUMBER(8,0)   DEFAULT 0 COMMENT '値引額（円）',
  CONSTRAINT PK_ORDER_ITEMS PRIMARY KEY (ORDER_ID, LINE_NO)
) COMMENT = '注文明細（1商品＝1行）';

-- ⑥ 試しに1件入れてみる
INSERT INTO ORDERS VALUES
  ('O99999999', '2026-12-01 08:15:00', 'S001', 'C000001', '店頭', '交通系IC', 830);
INSERT INTO ORDER_ITEMS VALUES
  ('O99999999', 1, 'P001', 1, 380, 0),
  ('O99999999', 2, 'P020', 1, 450, 0);

SELECT o.ORDER_ID, o.ORDER_TS, i.LINE_NO, i.PRODUCT_ID, i.QUANTITY * i.UNIT_PRICE AS AMOUNT
FROM ORDERS o JOIN ORDER_ITEMS i ON o.ORDER_ID = i.ORDER_ID;

-- ⑦ テーブルの定義を確認
DESCRIBE TABLE ORDERS;

-- ⑧ 本番データを入れる前に、試しのデータを消しておく（テーブルは残る）
TRUNCATE TABLE ORDERS;
TRUNCATE TABLE ORDER_ITEMS;

SHOW TABLES IN SCHEMA SAKURA_COFFEE.RAW;
