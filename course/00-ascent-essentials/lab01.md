# Lab 1 Snowflake の操作

[← 第0部の目次](README.md) ｜ [次のラボ →](lab02.md)

> **ノートブック**：`ob_lab_1_interacting_with_snowflake.ipynb` ｜ **所要時間**：15分

## 🎯 このラボで学ぶこと

- Snowsight（Snowflake の Web 画面）の主な画面：ホーム、ワークスペース、ノートブック
- ノートブックの **SQL セル** と **Python セル** の実行方法
- Python で作った変数を、後のセルで **`{{変数名}}`（Jinja 構文）** として参照する方法

## 🧭 画面とノートブックの基本

- **ホーム**：検索バー、クイックアクション、最近開いたプロジェクトが並ぶ入口です。
- **ワークスペース**：SQL・Python・ノートブック・Streamlit などのファイルを1か所で作成・管理するエディターです。左側にファイル一覧とオブジェクトブラウザ（データベース タブ）があります。
- **ノートブック**（`.ipynb`）：Markdown セル（説明）と、実行できる SQL / Python セルを組み合わせたファイルです。このトレーニングの全ラボはノートブックで進めます。

セルの実行方法は次の3つです。

| やりたいこと | 操作 |
|---|---|
| 1つのセルを実行 | セル左上の ▶、または **Ctrl + Enter**（Mac は Cmd + Return） |
| 全セルを順に実行 | 上部の **実行**、または Ctrl + Shift + Enter |
| このセルから下を実行 | セルの ▶ 横の ∨ →「セル + 後続セルを実行」 |

> 💡 ノートブックは最初に右上の **接続** を押して、ノートブック用のサービスにつなぎます（「接続済み」になればOK）。

## 🧪 ハンズオン

### Step 1. SQL セルを実行する

セッションのタイムゾーンを東京にして、今日の日付を返す SQL です。

```sql
ALTER SESSION SET TIMEZONE = 'Asia/Tokyo';
SELECT current_date() AS "What is the current date?";
```

![SQL セル](../images/ascent/lab01/01_sql_cell.png)

1. セル左上の ▶ で実行します。
2. 2 行の SQL をまとめて実行し、**最後の文の結果** が表示されます。
3. 結果は表形式で、右上から全画面表示やダウンロードもできます。

**練習**：`date` を `time` に、`current_date()` を `current_timestamp()` に書き換えて、もう一度実行します。

![current_timestamp に変更](../images/ascent/lab01/02_timestamp.png)

1. 関数を `current_timestamp()` に書き換えました。
2. 日付だけでなく **時刻（+0900）** まで返ります。

### Step 2. Python セルを実行する

同じ「今日の日付」を、Python（Snowpark）でも取得できます。

```python
from snowflake.snowpark.context import get_active_session
from snowflake.snowpark.functions import current_date
session = get_active_session()
user = session.get_current_user().strip('"')
session.sql(f"USE WAREHOUSE {user}_WH").collect()
session.create_dataframe([1]).select(current_date().alias("What is the current date?"))
```

![Python セル](../images/ascent/lab01/03_python_cell.png)

1. `get_active_session()` で、ノートブックが接続しているセッションを取り出します。
2. SQL より行数は増えますが、結果は同じです。Python なら、取得したデータの加工や可視化まで続けて書けます。

### Step 3. セル間で変数を共有する

Python セルで変数を作ると、後続の **Python セル** でそのまま使えます。さらに **SQL セルでは `{{変数名}}`** と書けば、実行前に値へ置き換わります。

```python
greeting = 'Welcome to this course!'
print(greeting)
```

```sql
SELECT '{{greeting}}' AS "This is the greeting that was defined in an earlier cell:";
```

![Jinja で変数を参照](../images/ascent/lab01/04_jinja.png)

1. SQL の中の `{{greeting}}` が、Python で作った文字列に置き換わります。
2. 結果に `Welcome to this course!` が表示されました。

> 💡 後のラボでは、この仕組みで `{{user}}_DB` や `{{user}}_LEARNER_RL` のように **受講者ごとの名前** を SQL に埋め込みます。

### Step 4. 知識テスト

![知識テスト](../images/ascent/lab01/05_quiz.png)

1. 正解を選ぶと「そうですね！」と緑色で表示されます。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| Snowflake のインターフェイスについて正しい記述は？ | **それぞれにオブジェクトブラウザーがある** |
| Snowflake のインターフェイスについて正しい記述は？（2問目） | **ノートブックのセルタイプには SQL と Python が含まれる** |

## 💡 まとめ

- ノートブックは「説明＋SQL＋Python」を1つのファイルにまとめて、上から順に実行できる。
- SQL セルは最後の文の結果を表示する。
- Python の変数は `{{変数名}}` で SQL セルに埋め込める。
