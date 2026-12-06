# 第35章 ノートブック `ch35_Snowpark応用` のセル内容

## セル1（Python）：準備

```python
from snowflake.snowpark import Session, Window
from snowflake.snowpark import functions as F
from snowflake.snowpark.context import get_active_session

session = get_active_session()
session.use_schema("SAKURA_COFFEE.ANALYTICS")
orders = session.table("SAKURA_COFFEE.RAW.ORDERS")
```

## セル2（Python）：窓関数で移動平均と順位を付け、できあがる SQL を見る

```python
# 店舗 × 日の売上
daily = (
    orders.filter(F.col("ORDER_TS") >= F.lit("2026-11-01"))
          .group_by("STORE_ID", F.to_date("ORDER_TS").alias("SALES_DATE"))
          .agg(F.sum("TOTAL_AMOUNT").alias("SALES"))
)

# 直近7日の移動平均と、店舗の中での売上順位
w7   = Window.partition_by("STORE_ID").order_by("SALES_DATE").rows_between(-6, Window.CURRENT_ROW)
rank = Window.partition_by("STORE_ID").order_by(F.col("SALES").desc())
daily = (daily.with_column("AVG_7D", F.round(F.avg("SALES").over(w7), 0))
              .with_column("RANK_IN_STORE", F.rank().over(rank)))

# まだ1行も計算していない。Snowflake に送られる SQL だけを見る
print(daily.queries["queries"][-1])
```

## セル3（Python）：アクションと cache_result

```python
s007 = daily.filter(F.col("STORE_ID") == "S007").sort("SALES_DATE")
s007.show(5)                       # アクション：ここで初めて SQL が実行される

cached = daily.cache_result()      # 結果を一時テーブルに保存する（ここで1回だけ実行）
print(cached.queries["queries"][-1])
print(cached.count(), "行")         # 以後は、一時テーブルから読むだけ
```

## セル4（Python）：Python の関数を、その場で UDF にする

```python
from snowflake.snowpark.functions import udf
from snowflake.snowpark.types import IntegerType, StringType

@udf(name="ORDER_SIZE", replace=True, input_types=[IntegerType()], return_type=StringType())
def order_size(amount):
    return "まとめ買い" if amount >= 3000 else "ふつう"

(orders.filter(F.col("ORDER_TS") >= F.lit("2026-11-01"))
       .group_by(order_size(F.col("TOTAL_AMOUNT")).alias("SIZE"))
       .agg(F.count("*").alias("ORDERS"), F.sum("TOTAL_AMOUNT").alias("SALES"))
       .show())
```

## セル5（Python）：Python の関数を、ずっと残るプロシージャとして登録する

```python
from snowflake.snowpark.functions import sproc

session.sql("CREATE STAGE IF NOT EXISTS SAKURA_COFFEE.ANALYTICS.SNOWPARK_STAGE").collect()

@sproc(name="REFRESH_STORE_DAILY", replace=True, is_permanent=True,
       stage_location="@SAKURA_COFFEE.ANALYTICS.SNOWPARK_STAGE",
       packages=["snowflake-snowpark-python"])
def refresh_store_daily(session: Session, since: str) -> str:
    from snowflake.snowpark import functions as F
    df = (session.table("SAKURA_COFFEE.RAW.ORDERS")
                 .filter(F.col("ORDER_TS") >= F.lit(since))
                 .group_by("STORE_ID", F.to_date("ORDER_TS").alias("SALES_DATE"))
                 .agg(F.sum("TOTAL_AMOUNT").alias("SALES")))
    df.write.save_as_table("SAKURA_COFFEE.ANALYTICS.STORE_DAILY_SALES", mode="overwrite")
    return f"{session.table('SAKURA_COFFEE.ANALYTICS.STORE_DAILY_SALES').count()} 行を保存しました"

print(session.call("REFRESH_STORE_DAILY", "2026-11-01"))
```

## セル6（SQL）：登録したプロシージャは、SQL からも呼べる

```sql
CALL SAKURA_COFFEE.ANALYTICS.REFRESH_STORE_DAILY('2026-10-01');
```

## セル7（Python）：Snowpark pandas API

```python
import modin.pandas as pd
import snowflake.snowpark.modin.plugin   # pandas の書き方のまま、計算は Snowflake で行う

sales = pd.read_snowflake("SAKURA_COFFEE.ANALYTICS.FCT_SALES")
nov = sales[sales["ORDER_DATE"] >= pd.Timestamp("2026-11-01")]
nov.groupby("CATEGORY")["SALES_AMOUNT"].sum().sort_values(ascending=False)
```
