-- =========================================================
-- 第17章 UDF とストアドプロシージャ
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① SQL UDF：税込価格（店内 10% / 持ち帰り 8%）
CREATE OR REPLACE FUNCTION TAX_INCLUDED(PRICE NUMBER, IS_TAKEOUT BOOLEAN)
  RETURNS NUMBER
  COMMENT = '税込価格（店内10%、持ち帰り8%、四捨五入）'
AS
$$
  ROUND(PRICE * IFF(IS_TAKEOUT, 1.08, 1.10))
$$;

SELECT PRODUCT_NAME                     AS "商品",
       PRICE                            AS "税抜",
       TAX_INCLUDED(PRICE, FALSE)       AS "店内（税込）",
       TAX_INCLUDED(PRICE, TRUE)        AS "持ち帰り（税込）"
FROM SAKURA_COFFEE.RAW.PRODUCTS
ORDER BY PRODUCT_ID
LIMIT 8;

-- ② Python UDF：会員規約に基づく付与ポイント（100円で1pt、ゴールド1.5倍、プラチナ2倍）
CREATE OR REPLACE FUNCTION MEMBER_POINTS(AMOUNT NUMBER, MEMBER_RANK STRING)
  RETURNS NUMBER
  LANGUAGE PYTHON
  RUNTIME_VERSION = '3.12'
  HANDLER = 'points'
  COMMENT = '会員規約に基づく付与ポイント'
AS
$$
def points(amount, member_rank):
    rate = {"ゴールド": 1.5, "プラチナ": 2.0}.get(member_rank, 1.0)
    return int(amount // 100 * rate)
$$;

SELECT c.MEMBER_RANK                                     AS "会員ランク",
       COUNT(*)                                          AS "注文数",
       SUM(o.TOTAL_AMOUNT)                               AS "購入金額",
       SUM(MEMBER_POINTS(o.TOTAL_AMOUNT, c.MEMBER_RANK)) AS "付与ポイント"
FROM SAKURA_COFFEE.RAW.ORDERS o
JOIN SAKURA_COFFEE.RAW.CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
WHERE o.ORDER_TS >= '2026-11-01' AND o.ORDER_TS < '2026-12-01'
GROUP BY 1
ORDER BY 4 DESC;

-- ③ ストアドプロシージャ（SQL Scripting）：月次締め処理
CREATE OR REPLACE TABLE MONTHLY_CLOSING (
  MONTH DATE, STORE_ID VARCHAR, SALES NUMBER, ORDERS NUMBER, CLOSED_AT TIMESTAMP_LTZ
) COMMENT = '月次締めの確定売上';

CREATE OR REPLACE PROCEDURE CLOSE_MONTH(TARGET_MONTH DATE)
  RETURNS STRING
  LANGUAGE SQL
  COMMENT = '指定月の店舗別売上を確定して MONTHLY_CLOSING に保存する'
AS
$$
DECLARE
  n INTEGER;
BEGIN
  -- 同じ月を締め直すときのために、いったん削除してから入れ直す
  DELETE FROM MONTHLY_CLOSING WHERE MONTH = :TARGET_MONTH;

  INSERT INTO MONTHLY_CLOSING
    SELECT DATE_TRUNC('month', ORDER_DATE), STORE_ID,
           SUM(SALES_AMOUNT), COUNT(DISTINCT ORDER_ID), CURRENT_TIMESTAMP()
    FROM FCT_SALES
    WHERE DATE_TRUNC('month', ORDER_DATE) = :TARGET_MONTH
    GROUP BY 1, 2;
  n := SQLROWCOUNT;

  IF (n = 0) THEN
    RETURN TO_CHAR(:TARGET_MONTH, 'YYYY-MM') || '：データがありません';
  END IF;
  RETURN TO_CHAR(:TARGET_MONTH, 'YYYY-MM') || ' の締め完了：' || n || ' 店舗';
END;
$$;

CALL CLOSE_MONTH('2026-11-01');

SELECT * FROM MONTHLY_CLOSING ORDER BY SALES DESC LIMIT 5;

-- ④ 作成した関数の一覧（SHOW USER FUNCTIONS にプロシージャは出ない）
SHOW USER FUNCTIONS IN SCHEMA SAKURA_COFFEE.ANALYTICS
  ->> SELECT "name", "language", "arguments", "description" FROM $1;

-- ⑤ 店長ロールにも関数を使わせる
GRANT USAGE ON FUNCTION TAX_INCLUDED(NUMBER, BOOLEAN) TO ROLE SC_STORE_MANAGER;
