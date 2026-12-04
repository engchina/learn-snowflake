# Lab 7 コードを確認する（採点・クエリ履歴・Time Travel）

[← 前のラボ](lab06.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab08.md)

> **ノートブック**：`ob_lab_7_check_your_code.ipynb` ｜ **所要時間**：15分

## 🎯 このラボで学ぶこと

- `INFORMATION_SCHEMA` で作ったオブジェクトを **コードで確認** する
- 採点用ストアドプロシージャ（`local_grader`）で Lab 3〜6 の成果をチェックする
- **クエリ履歴** と **Time Travel**（過去のデータを見る）

このラボには穴埋めはありません。上から順に実行して、すべて **SUCCESS** になることを確認します。

## 🧪 ハンズオン

### Step 1. INFORMATION_SCHEMA で確認する

```sql
SELECT schema_name
FROM {{user}}_GARDEN_PLANTS.INFORMATION_SCHEMA.SCHEMATA
WHERE schema_name IN ('FLOWERS','FRUITS','VEGGIES');
```

目で見るだけでなくコードで確認すると、**スペルミス** などにも気づけます（知識テストに出ます）。

### Step 2. 採点プロシージャを実行する

```sql
CALL common_db.resources.local_grader('OB01', '{{user}}');
-- OB02 〜 OB07 も同様
```

| チェック | 内容 | 対応するラボ |
|---|---|---|
| OB01 | GARDEN_PLANTS に3つのスキーマ | Lab 3 |
| OB02 | PUBLIC スキーマを削除した | Lab 3 |
| OB03 | VEGGIES に ROOT_DEPTH がある | Lab 4 |
| OB04 | UTIL_DB のスキーマ | Lab 2 |
| OB05 | VEGETABLE_DETAILS がある | Lab 6 |
| OB06 | ROOT_DEPTH が3行 | Lab 4 |
| OB07 | VEGETABLE_DETAILS が41行 | Lab 6 |

![OB01](../images/ascent/lab07/01_ob01.png)

1. `SUCCESS. Your work looks good! Well done.` と表示されれば合格です。

![OB02/OB03](../images/ascent/lab07/02_ob02_03.png)
![OB04/OB05](../images/ascent/lab07/03_ob04_05.png)
![OB06/OB07](../images/ascent/lab07/04_ob06_07.png)

> ⚠️ FAIL になったら、該当するラボに戻って修正し、もう一度 CALL します。

### Step 3. クエリの実行詳細を見る

結果の右上にある **実行時間**（例：1.5s）をクリックすると、コンパイルと実行の内訳が見られます。
詳しくは **モニタリング → クエリ履歴** で、クエリプロファイルや詳細を確認できます。

![実行時間](../images/ascent/lab07/06_query_time.png)

1. 実行時間をクリック。
2. コンパイル／実行の時間。

### Step 4. クエリ履歴から DELETE の ID を取り出す

Lab 6 で Spinach を削除した `DELETE` 文のクエリ ID を、SQL 変数に保存します。

```sql
SET delete_query_id = (
    SELECT query_id
    FROM TABLE({{user}}_garden_plants.information_schema.query_history_by_user(
        USER_NAME => '{{user}}',
        RESULT_LIMIT => 10000
    ))
    WHERE query_type = 'DELETE'
    AND execution_status = 'SUCCESS'
    ORDER BY end_time DESC
    LIMIT 1
);
SELECT $delete_query_id;
```

![クエリ履歴](../images/ascent/lab07/07_query_history.png)

1. `QUERY_HISTORY_BY_USER` から、最後に成功した DELETE を探します。
2. クエリ ID が変数に入りました。

> ⚠️ `INFORMATION_SCHEMA.QUERY_HISTORY_*` は **7日分** しか保持しません。それより前の場合は Lab 6 をやり直します。

### Step 5. Time Travel で削除前のデータを見る

```sql
SELECT plant_name, root_depth_code, 'HISTORICAL (Time Travel)' AS table_version
FROM {{user}}_garden_plants.veggies.vegetable_details
BEFORE( STATEMENT => $delete_query_id )
WHERE plant_name = 'Spinach'
UNION
SELECT plant_name, root_depth_code, 'CURRENT' AS table_version
FROM {{user}}_garden_plants.veggies.vegetable_details
WHERE plant_name = 'Spinach';
```

![Time Travel](../images/ascent/lab07/05_time_travel.png)

1. `BEFORE(STATEMENT => クエリID)` で、そのクエリが実行される **直前** の状態を読めます。
2. 過去（HISTORICAL）には S と D の2行、現在（CURRENT）は S だけ。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| メタデータの定義は？ | **データに関するデータ** |
| Snowflake はメタデータの一部をどこに保存する？ | **各データベースの INFORMATION_SCHEMA スキーマ** |
| 目視だけでなくコードで確認すべき理由は？ | **スペルミスなどの名前の問題に、コードなら気付ける可能性があるため** |

## 💡 まとめ

- `INFORMATION_SCHEMA` は各データベースにある「メタデータのビュー集」。
- クエリ履歴は画面でも SQL でも見られる。
- Time Travel（`AT` / `BEFORE`）で、変更前のデータを読み出せる。
