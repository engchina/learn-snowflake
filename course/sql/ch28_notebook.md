# 第28章 ノートブック `ch28_売上予測モデル` のセル内容

## セル1（Markdown）

```markdown
# 🤖 店舗別の日次売上を予測するモデルを作る
年末年始のシフト計画のために、**店舗 × 日付** ごとの売上を予測します。
特徴量づくり（SQL）→ 学習（Python / XGBoost）→ 評価 → **モデルレジストリに登録** → SQL から予測、の流れを体験します。
```

## セル2（SQL）：特徴量テーブルを作る

```sql
-- 店舗 × 日付ごとの売上と、予測に使う特徴量（すべて数値にしておく）
CREATE OR REPLACE TABLE SAKURA_COFFEE.ML.STORE_DAILY AS
SELECT o.ORDER_TS::DATE                                           AS DT,
       o.STORE_ID,
       TO_NUMBER(SUBSTR(o.STORE_ID, 2))                           AS STORE_NO,
       IFF(s.STORE_TYPE = '駅ナカ', 1, 0)                         AS IS_STATION,
       IFF(s.STORE_TYPE = 'オフィス街', 1, 0)                     AS IS_OFFICE,
       IFF(s.STORE_TYPE = 'ショッピングモール', 1, 0)             AS IS_MALL,
       IFF(DAYOFWEEKISO(DT) >= 6, 1, 0)                           AS IS_WEEKEND,
       IFF(TO_CHAR(DT, 'MM-DD') IN ('01-01','01-02','01-03','05-03','05-04','05-05',
                                    '08-13','08-14','08-15','12-24','12-25'), 1, 0) AS IS_HOLIDAY,
       DAYOFYEAR(DT)                                              AS DOY,
       DATEDIFF(day, '2025-01-01', DT)                            AS DAYS,
       SUM(o.TOTAL_AMOUNT)                                        AS SALES
FROM SAKURA_COFFEE.RAW.ORDERS o
JOIN SAKURA_COFFEE.RAW.STORES s ON o.STORE_ID = s.STORE_ID
WHERE o.ORDER_TS::DATE <= '2026-11-30'
GROUP BY ALL;

SELECT * FROM SAKURA_COFFEE.ML.STORE_DAILY ORDER BY DT, STORE_ID LIMIT 10;
```

## セル3（Python）：学習データとテストデータに分けて学習する

```python
from snowflake.snowpark.context import get_active_session
from xgboost import XGBRegressor
from sklearn.metrics import mean_absolute_percentage_error

session = get_active_session()
df = session.table("SAKURA_COFFEE.ML.STORE_DAILY").to_pandas()

FEATURES = ["STORE_NO", "IS_STATION", "IS_OFFICE", "IS_MALL",
            "IS_WEEKEND", "IS_HOLIDAY", "DOY", "DAYS"]
TARGET = "SALES"

# 時系列データなので、ランダムではなく「日付」で分ける（未来のデータで答え合わせ）
train = df[df["DT"].astype(str) <  "2026-09-01"]
test  = df[df["DT"].astype(str) >= "2026-09-01"]

model = XGBRegressor(n_estimators=300, max_depth=6, learning_rate=0.05)
model.fit(train[FEATURES], train[TARGET])

pred = model.predict(test[FEATURES])
mape = mean_absolute_percentage_error(test[TARGET], pred)
print(f"学習 {len(train):,} 行 / テスト {len(test):,} 行")
print(f"テスト期間（2026年9〜11月）の平均誤差率 MAPE = {mape:.1%}")
```

## セル4（Python）：どの特徴量が効いているか

```python
import pandas as pd
pd.DataFrame({"特徴量": FEATURES, "重要度": model.feature_importances_}) \
  .sort_values("重要度", ascending=False)
```

## セル5（Python）：モデルレジストリに登録する

```python
from snowflake.ml.registry import Registry

session.use_schema("SAKURA_COFFEE.ML")      # モデルの登録には、今のデータベースとスキーマが必要

reg = Registry(session=session, database_name="SAKURA_COFFEE", schema_name="ML")
mv = reg.log_model(
    model,
    model_name   = "STORE_DAILY_SALES",
    version_name = "V1",
    sample_input_data = train[FEATURES].head(10),
    metrics      = {"test_mape": float(mape)},
    comment      = "店舗別の日次売上予測（XGBoost）",
)
reg.show_models()
```

## セル6（SQL）：登録したモデルで、12月の大宮駅店の売上を予測する

```sql
-- 12月の日付 × 大宮駅店 の特徴量を作り（店舗の属性は STORES から取る）、モデルの PREDICT を SQL から呼ぶ
WITH dec AS (
  SELECT DATEADD(day, SEQ4(), '2026-12-01'::DATE) AS DT
  FROM TABLE(GENERATOR(ROWCOUNT => 31))
),
feat AS (
  SELECT d.DT,
         TO_NUMBER(SUBSTR(s.STORE_ID, 2))               AS STORE_NO,
         IFF(s.STORE_TYPE = '駅ナカ', 1, 0)             AS IS_STATION,
         IFF(s.STORE_TYPE = 'オフィス街', 1, 0)         AS IS_OFFICE,
         IFF(s.STORE_TYPE = 'ショッピングモール', 1, 0) AS IS_MALL,
         IFF(DAYOFWEEKISO(d.DT) >= 6, 1, 0)             AS IS_WEEKEND,
         IFF(TO_CHAR(d.DT, 'MM-DD') IN ('12-24','12-25'), 1, 0) AS IS_HOLIDAY,
         DAYOFYEAR(d.DT)                                AS DOY,
         DATEDIFF(day, '2025-01-01', d.DT)              AS DAYS
  FROM dec d
  CROSS JOIN SAKURA_COFFEE.RAW.STORES s
  WHERE s.STORE_ID = 'S012'
)
SELECT DT AS "日付",
       ROUND(SAKURA_COFFEE.ML.STORE_DAILY_SALES!PREDICT(
               STORE_NO, IS_STATION, IS_OFFICE, IS_MALL, IS_WEEKEND, IS_HOLIDAY, DOY, DAYS
             ):output_feature_0) AS "予測売上"
FROM feat
ORDER BY 1;
```
