# =========================================================
# 第18章 Streamlit in Snowflake：店長向けダッシュボード
# =========================================================
import streamlit as st
from snowflake.snowpark.context import get_active_session

st.set_page_config(page_title="さくらコーヒー 店長ダッシュボード", layout="wide")
session = get_active_session()

st.title("☕ さくらコーヒー 店長ダッシュボード")

# ① 店舗と期間を選ぶ
stores = session.sql(
    "SELECT STORE_ID, STORE_NAME FROM SAKURA_COFFEE.RAW.STORES ORDER BY STORE_ID"
).to_pandas()

col_a, col_b = st.columns([2, 1])
store_name = col_a.selectbox("店舗を選択", stores["STORE_NAME"], index=11)
period = col_b.radio("期間", ["直近30日", "直近90日", "直近1年"], index=1, horizontal=True)

store_id = stores.loc[stores["STORE_NAME"] == store_name, "STORE_ID"].iloc[0]
days = {"直近30日": 30, "直近90日": 90, "直近1年": 365}[period]

# ② 日別の売上（? はバインド変数。SQL インジェクションを防ぐ）
daily = session.sql(
    """
    SELECT ORDER_DATE, SALES, ORDERS
    FROM SAKURA_COFFEE.ANALYTICS.V_STORE_DAILY_SALES
    WHERE STORE_ID = ? AND ORDER_DATE > DATEADD(day, -?, '2026-12-01'::DATE)
    ORDER BY ORDER_DATE
    """,
    params=[store_id, days],
).to_pandas()

# ③ KPI カード
sales, orders = daily["SALES"].sum(), daily["ORDERS"].sum()
k1, k2, k3 = st.columns(3)
k1.metric("売上合計", f"{sales:,.0f} 円")
k2.metric("注文数", f"{orders:,.0f} 件")
k3.metric("平均客単価", f"{sales / max(orders, 1):,.0f} 円")

# ④ グラフと表
left, right = st.columns([3, 2])
with left:
    st.subheader("日別の売上")
    st.line_chart(daily, x="ORDER_DATE", y="SALES", height=320)
with right:
    st.subheader("人気商品トップ10")
    top = session.sql(
        """
        SELECT PRODUCT_NAME AS "商品", SUM(QUANTITY) AS "販売数", SUM(SALES_AMOUNT) AS "売上"
        FROM SAKURA_COFFEE.ANALYTICS.FCT_SALES
        WHERE STORE_ID = ? AND ORDER_DATE > DATEADD(day, -?, '2026-12-01'::DATE)
        GROUP BY 1 ORDER BY 3 DESC LIMIT 10
        """,
        params=[store_id, days],
    ).to_pandas()
    st.dataframe(top, use_container_width=True, hide_index=True)
