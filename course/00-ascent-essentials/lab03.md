# Lab 3 データベースオブジェクトの階層構造

[← 前のラボ](lab02.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab04.md)

> **ノートブック**：`ob_lab_3_database_object_hierarchy.ipynb` ｜ **所要時間**：25分

## 🎯 このラボで学ぶこと

- Snowflake のオブジェクトは **データベース → スキーマ → テーブル／ビュー** の階層になっている
- Snowsight のオブジェクトブラウザで DB とスキーマを作る・消す
- `SHOW DATABASES / SCHEMAS / TABLES` で各階層を確認する
- サンプルデータ（TPC-H）にクエリを投げる

## 🧪 ハンズオン

### Step 1. 画面からデータベースとスキーマを作る

**カタログ → データベースエクスプローラー** で、次の操作をします（ロールは `LEARNER_RL`）。

1. **＋データベース** で `USER_GARDEN_PLANTS` を作る
2. 自動で作られた **`PUBLIC` スキーマを削除** する（スキーマのページ右上の **…** → **削除**）
3. **＋スキーマ** で `VEGGIES`、`FRUITS`、`FLOWERS` の3つを作る

![新しいデータベース](../images/ascent/lab03/01_new_db.png)

1. 名前に `USER_GARDEN_PLANTS` と入力。
2. **作成**。

![新しいスキーマ](../images/ascent/lab03/02_new_schema.png)

1. スキーマ名（1つ目は `VEGGIES`）。
2. **作成**。同様に `FRUITS`、`FLOWERS` も作ります。

![スキーマ一覧](../images/ascent/lab03/03_schemas.png)

1. 3つのスキーマと `INFORMATION_SCHEMA` が並び、`PUBLIC` は消えています。

> 💡 「ドロップ（DROP）」はオブジェクトを丸ごと削除することです。削除してもしばらくは **Time Travel** で戻せます（Lab 7）。

### Step 2. 練習：SQL セルを書く

穴埋めセルを、次のように書き換えて実行します。

```sql
SELECT 'hello';
```

![SELECT hello](../images/ascent/lab03/04_select_hello.png)

```sql
SELECT 'hello' AS "Greeting";
```

![AS Greeting](../images/ascent/lab03/05_greeting.png)

1. 文字列はシングルクォート、列名はダブルクォート。
2. ダブルクォートで囲むと **大文字小文字がそのまま保たれ**、列名は `Greeting` になります（囲まないと `GREETING`）。

> 💡 セルの状態は色でわかります。緑＝成功、赤＝エラー、点滅するグレー＝実行中。

### Step 3. SHOW コマンドで階層をたどる

```sql
USE ROLE {{user}}_learner_rl;
SHOW DATABASES;

USE DATABASE {{user}}_GARDEN_PLANTS;
SHOW SCHEMAS;
```

![SHOW SCHEMAS](../images/ascent/lab03/06_show_schemas.png)

1. `SHOW SCHEMAS` は **今のコンテキストのデータベース** のスキーマを返します。
2. Step 1 で作ったスキーマが並びます。

```sql
USE SCHEMA snowflake_sample_data.tpch_sf1;
SHOW TABLES;
```

![SHOW TABLES](../images/ascent/lab03/07_show_tables.png)

1. 共有データベース `SNOWFLAKE_SAMPLE_DATA` の `TPCH_SF1` スキーマに切り替えます。
2. CUSTOMER、LINEITEM、NATION、ORDERS など8つのテーブルがあります。

### Step 4. サンプルデータにクエリを投げる

```sql
SELECT * FROM NATION;                                        -- 小さなテーブルを全件
SELECT COUNT(*) FROM LINEITEM;                               -- いちばん大きなテーブルの件数
SELECT MIN(O_ORDERDATE), MAX(O_ORDERDATE) FROM ORDERS;       -- 注文日の範囲
SELECT * FROM SUPPLIER WHERE s_acctbal > 9995;               -- WHERE で絞り込み
SELECT c_mktsegment, COUNT(*) FROM customer
GROUP BY c_mktsegment ORDER BY c_mktsegment;                 -- GROUP BY で集計
```

![件数と日付範囲](../images/ascent/lab03/08_sample_queries.png)

1. LINEITEM は **6,001,215 行**。X-Small のウェアハウスでも一瞬で返ります。
2. 注文日は 1992-01-01 〜 1998-08-02。

![GROUP BY](../images/ascent/lab03/09_group_by.png)

1. `GROUP BY` で市場セグメントごとに集計。
2. 5つのセグメントに約3万人ずつ。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| セルのステータス表示について正しいのは？ | **赤：エラーが発生した** |
| VEGGIES を作ったのに SHOW SCHEMAS に出ない。どうすれば？ | **USE DATABASE でコンテキストを GARDEN_PLANTS に設定する** |

## 💡 まとめ

- 階層は **アカウント → データベース → スキーマ → テーブル／ビュー**。
- `SHOW` の結果は **今のコンテキスト（USE で設定）** に左右される。
- 画面でも SQL でも同じオブジェクトを作れる。
