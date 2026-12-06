-- =========================================================
-- 第34章 UDTF・ベクトル化 UDF・プロシージャを深掘りする
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① SQL の UDTF（表を返す関数）：店舗と日付を渡すと、時間帯別の売上を返す
CREATE OR REPLACE FUNCTION HOURLY_SALES(P_STORE_ID VARCHAR, P_DATE DATE)
  RETURNS TABLE (HOUR_OF_DAY NUMBER, ORDERS NUMBER, SALES NUMBER)
  COMMENT = '第34章：時間帯別の売上'
AS
$$
  SELECT HOUR(ORDER_TS), COUNT(*), SUM(TOTAL_AMOUNT)
  FROM SAKURA_COFFEE.RAW.ORDERS
  WHERE STORE_ID = P_STORE_ID
    AND ORDER_TS::DATE = P_DATE
  GROUP BY 1
$$;

--    表と同じように FROM に書く（TABLE(...) で囲む）
SELECT *
FROM TABLE(HOURLY_SALES('S007', '2026-11-18'::DATE))   -- 日付は ::DATE で型を合わせる
ORDER BY HOUR_OF_DAY;

-- ② Python の UDTF：店舗ごとに日別売上を順に読み、直近7日の平均より大きく落ちた日を探す
CREATE OR REPLACE FUNCTION SALES_DROP(SALES_DATE DATE, SALES NUMBER)
  RETURNS TABLE (DROP_DATE DATE, SALES NUMBER, AVG_7D NUMBER, DROP_PCT FLOAT)
  LANGUAGE PYTHON
  RUNTIME_VERSION = '3.12'
  HANDLER = 'SalesDrop'
  COMMENT = '第34章：直近7日の平均から落ち込んだ日（店舗ごとのワースト3）'
AS
$$
from collections import deque

class SalesDrop:
    def __init__(self):
        # パーティション（＝店舗）ごとに、新しいインスタンスが作られる
        self.window = deque(maxlen=7)   # 直近7日の売上
        self.drops = []

    def process(self, sales_date, sales):
        # 1行ごとに呼ばれる。ここでは何も返さず、状態をためておく
        if len(self.window) == 7:
            avg = sum(self.window) / 7
            self.drops.append((sales_date, sales, round(avg), round((avg - sales) / avg * 100, 1)))
        self.window.append(sales)

    def end_partition(self):
        # パーティションの最後に1回だけ呼ばれる。落ち込みが大きい3日を返す
        for row in sorted(self.drops, key=lambda r: -r[3])[:3]:
            yield row
$$;

WITH daily AS (
  SELECT STORE_ID, ORDER_TS::DATE AS SALES_DATE, SUM(TOTAL_AMOUNT) AS SALES
  FROM SAKURA_COFFEE.RAW.ORDERS
  WHERE ORDER_TS >= '2026-10-01'
    AND STORE_ID IN ('S001', 'S007', 'S017')
  GROUP BY 1, 2
)
SELECT d.STORE_ID, r.DROP_DATE, r.SALES, r.AVG_7D, r.DROP_PCT
FROM daily d,
     TABLE(SALES_DROP(d.SALES_DATE, d.SALES) OVER (PARTITION BY d.STORE_ID ORDER BY d.SALES_DATE)) r
ORDER BY d.STORE_ID, r.DROP_PCT DESC;

-- ③ ベクトル化 Python UDF：行のまとまり（pandas の DataFrame）を一度に受け取る
--    第17章の「会員ポイント」（100円で1pt、ゴールド1.5倍、プラチナ2倍）を、まとめて計算する版
CREATE OR REPLACE FUNCTION MEMBER_POINTS_VEC(AMOUNT NUMBER, MEMBER_RANK VARCHAR)
  RETURNS NUMBER
  LANGUAGE PYTHON
  RUNTIME_VERSION = '3.12'
  PACKAGES = ('pandas')
  HANDLER = 'points'
  COMMENT = '第34章：会員ポイント（ベクトル化）'
AS
$$
import pandas as pd
from _snowflake import vectorized

RATE = {'ゴールド': 1.5, 'プラチナ': 2.0}

@vectorized(input=pd.DataFrame)
def points(df):
    # df[0] が AMOUNT、df[1] が MEMBER_RANK の列。1回の呼び出しで、たくさんの行を受け取る
    base = df[0].astype(float) // 100
    return (base * df[1].map(RATE).fillna(1.0)).astype('int64')
$$;

SELECT c.MEMBER_RANK                                     AS "会員ランク",
       COUNT(*)                                          AS "注文数",
       SUM(o.TOTAL_AMOUNT)                               AS "売上",
       SUM(MEMBER_POINTS_VEC(o.TOTAL_AMOUNT, c.MEMBER_RANK)) AS "付与ポイント"
FROM SAKURA_COFFEE.RAW.ORDERS o
JOIN SAKURA_COFFEE.RAW.CUSTOMERS c ON c.CUSTOMER_ID = o.CUSTOMER_ID
WHERE o.ORDER_TS >= '2026-11-01'
GROUP BY 1
ORDER BY 4 DESC;

-- ④ プロシージャの権限：所有者の権限（OWNER）と呼び出し元の権限（CALLER）
SET target_store = 'S007';

CREATE OR REPLACE PROCEDURE STORE_SALES_OWNER()
  RETURNS NUMBER
  LANGUAGE SQL
  EXECUTE AS OWNER
AS
$$
BEGIN
  LET total NUMBER := (SELECT SUM(TOTAL_AMOUNT) FROM SAKURA_COFFEE.RAW.ORDERS
                       WHERE STORE_ID = $target_store AND ORDER_TS::DATE = '2026-11-18');
  RETURN total;
END;
$$;

CREATE OR REPLACE PROCEDURE STORE_SALES_CALLER()
  RETURNS NUMBER
  LANGUAGE SQL
  EXECUTE AS CALLER
AS
$$
BEGIN
  LET total NUMBER := (SELECT SUM(TOTAL_AMOUNT) FROM SAKURA_COFFEE.RAW.ORDERS
                       WHERE STORE_ID = $target_store AND ORDER_TS::DATE = '2026-11-18');
  RETURN total;
END;
$$;

CALL STORE_SALES_OWNER();
CALL STORE_SALES_CALLER();

-- ⑤ 表を返すプロシージャと、自分で決めた例外
CREATE OR REPLACE PROCEDURE TOP_PRODUCTS(P_STORE_ID VARCHAR, P_TOP NUMBER)
  RETURNS TABLE (PRODUCT_NAME VARCHAR, QTY NUMBER)
  LANGUAGE SQL
  COMMENT = '第34章：店舗の売れ筋（11月）'
AS
$$
DECLARE
  bad_top EXCEPTION (-20001, '件数は 1〜20 で指定してください');
  res RESULTSET;
BEGIN
  IF (P_TOP < 1 OR P_TOP > 20) THEN
    RAISE bad_top;
  END IF;
  res := (SELECT p.PRODUCT_NAME, SUM(i.QUANTITY) AS QTY
          FROM SAKURA_COFFEE.RAW.ORDERS o
          JOIN SAKURA_COFFEE.RAW.ORDER_ITEMS i ON i.ORDER_ID = o.ORDER_ID
          JOIN SAKURA_COFFEE.RAW.PRODUCTS p ON p.PRODUCT_ID = i.PRODUCT_ID
          WHERE o.STORE_ID = :P_STORE_ID
            AND o.ORDER_TS >= '2026-11-01'
          GROUP BY 1
          ORDER BY 2 DESC
          LIMIT :P_TOP);
  RETURN TABLE(res);
END;
$$;

CALL TOP_PRODUCTS('S007', 5);

--    直前の CALL の結果を、表として使い回す
SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) WHERE QTY >= 80;

--    範囲外の件数を渡すと…
CALL TOP_PRODUCTS('S007', 50);
