# 第15章 ノートブック `ch15_会員RFM分析` のセル内容

ワークスペースのノートブックに、次のセルを上から順に追加して実行します。

## セル1（Markdown）

```markdown
# ☕ さくらメンバーズ RFM 分析
会員を **R**ecency（最終来店からの日数）・**F**requency（来店回数）・**M**onetary（購入金額）で5段階評価し、
「優良会員」「休眠しかけ」などのグループに分けます。
```

## セル2（SQL）：RFM スコアを計算してテーブルに保存

```sql
CREATE OR REPLACE TABLE SAKURA_COFFEE.ANALYTICS.CUSTOMER_RFM AS
WITH base AS (
  SELECT CUSTOMER_ID,
         MAX(ORDER_DATE)          AS LAST_DATE,
         COUNT(DISTINCT ORDER_ID) AS FREQUENCY,
         SUM(SALES_AMOUNT)        AS MONETARY
  FROM SAKURA_COFFEE.ANALYTICS.FCT_SALES
  WHERE CUSTOMER_ID IS NOT NULL
  GROUP BY 1
)
SELECT CUSTOMER_ID,
       DATEDIFF(day, LAST_DATE, '2026-12-01')       AS RECENCY,
       FREQUENCY,
       MONETARY,
       NTILE(5) OVER (ORDER BY LAST_DATE)  AS R_SCORE,   -- 最近来た人ほど 5
       NTILE(5) OVER (ORDER BY FREQUENCY)  AS F_SCORE,   -- よく来る人ほど 5
       NTILE(5) OVER (ORDER BY MONETARY)   AS M_SCORE    -- たくさん買う人ほど 5
FROM base;

SELECT * FROM SAKURA_COFFEE.ANALYTICS.CUSTOMER_RFM LIMIT 10;
```

## セル3（Python）：pandas に読み込んでセグメントに分ける

```python
from snowflake.snowpark.context import get_active_session
import pandas as pd

session = get_active_session()
df = session.table("SAKURA_COFFEE.ANALYTICS.CUSTOMER_RFM").to_pandas()

def segment(r):
    if r.R_SCORE >= 4 and r.F_SCORE >= 4:
        return "1_優良会員"
    if r.R_SCORE >= 4 and r.F_SCORE <= 2:
        return "2_新規・お試し"
    if r.R_SCORE <= 2 and r.F_SCORE >= 4:
        return "3_休眠しかけの常連"
    if r.R_SCORE <= 2 and r.F_SCORE <= 2:
        return "4_離反"
    return "5_一般"

df["SEGMENT"] = df.apply(segment, axis=1)
summary = (df.groupby("SEGMENT")
             .agg(会員数=("CUSTOMER_ID", "count"),
                  平均来店回数=("FREQUENCY", "mean"),
                  平均購入金額=("MONETARY", "mean"),
                  平均経過日数=("RECENCY", "mean"))
             .round(1)
             .reset_index())
summary
```

## セル4（Python）：グラフで見る

```python
import altair as alt

alt.Chart(df.sample(3000, random_state=0)).mark_circle(size=30, opacity=0.6).encode(
    x=alt.X("FREQUENCY:Q", title="来店回数"),
    y=alt.Y("MONETARY:Q", title="購入金額（円）"),
    color=alt.Color("SEGMENT:N", title="セグメント"),
    tooltip=["CUSTOMER_ID", "RECENCY", "FREQUENCY", "MONETARY", "SEGMENT"],
).properties(width=480, height=280, title="会員の来店回数と購入金額")
```

## セル5（Python）：結果を Snowflake に書き戻す

```python
session.write_pandas(
    df[["CUSTOMER_ID", "SEGMENT"]],
    table_name="CUSTOMER_SEGMENT",
    database="SAKURA_COFFEE", schema="ANALYTICS",
    auto_create_table=True, overwrite=True,
)
session.sql("SELECT SEGMENT, COUNT(*) AS N FROM SAKURA_COFFEE.ANALYTICS.CUSTOMER_SEGMENT GROUP BY 1 ORDER BY 1").show()
```
