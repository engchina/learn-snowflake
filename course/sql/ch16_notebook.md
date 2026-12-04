# 第16章 ノートブック `ch16_Snowpark` のセル内容

## セル1（Markdown）

```markdown
# 🐍 Snowpark Python で店舗 KPI を作る
pandas のように Python で書いても、**計算は Snowflake の中（ウェアハウス）で実行** されます。
```

## セル2（Python）：Snowpark DataFrame を作る

```python
from snowflake.snowpark.context import get_active_session
from snowflake.snowpark import functions as F

session = get_active_session()
sales = session.table("SAKURA_COFFEE.ANALYTICS.FCT_SALES")   # まだデータは読み込まれない（遅延評価）

print(type(sales))
print("行数:", sales.count())          # ここで初めて Snowflake で COUNT(*) が実行される
sales.limit(5).to_pandas()
```

## セル3（Python）：変換を組み立てる（まだ実行されない）

```python
store_kpi = (
    sales
    .filter(F.col("ORDER_DATE") >= F.lit("2026-01-01"))
    .group_by("STORE_ID", "STORE_NAME", "REGION")
    .agg(F.sum("SALES_AMOUNT").alias("SALES"),
         F.sum("GROSS_PROFIT").alias("GROSS_PROFIT"),
         F.count_distinct("ORDER_ID").alias("ORDERS"))
    .with_column("GP_RATE", F.round(F.col("GROSS_PROFIT") / F.col("SALES") * 100, 1))
    .with_column("AVG_TICKET", F.round(F.col("SALES") / F.col("ORDERS")))
    .sort(F.col("SALES").desc())
)

# Snowflake に送られる SQL を確認する
print(store_kpi.queries["queries"][-1])
```

## セル4（Python）：結果を取得する

```python
store_kpi.limit(10).to_pandas()
```

## セル5（Python）：JOIN して、結果をテーブルに保存する

```python
segments = session.table("SAKURA_COFFEE.ANALYTICS.CUSTOMER_SEGMENT")

segment_category = (
    sales.join(segments, on="CUSTOMER_ID")            # 会員の注文だけ（内部結合）
         .group_by("SEGMENT", "CATEGORY")
         .agg(F.sum("SALES_AMOUNT").alias("SALES"))
)

segment_category.write.save_as_table(
    "SAKURA_COFFEE.ANALYTICS.SEGMENT_CATEGORY_SALES", mode="overwrite")

(session.table("SAKURA_COFFEE.ANALYTICS.SEGMENT_CATEGORY_SALES")
        .pivot("CATEGORY", ["コーヒー", "フード", "ティー", "季節限定"])
        .sum("SALES")
        .sort("SEGMENT")
        .to_pandas())
```
