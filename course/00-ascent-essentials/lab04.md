# Lab 4 テーブル・データ型・データのロード

[← 前のラボ](lab03.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab05.md)

> **ノートブック**：`ob_lab_4_tables_datatypes_loading_data.ipynb` ｜ **所要時間**：25分

## 🎯 このラボで学ぶこと

- 列とデータ型を指定して **テーブルを作る**
- `INSERT` で行を追加する
- `SELECT *` の便利な書き方（`EXCLUDE` / `REPLACE` / `RENAME` / `ILIKE`）と `LIMIT`

## 🧪 ハンズオン

### Step 1. ROOT_DEPTH テーブルを作る

野菜の「根の深さ」を表す小さな参照テーブルです。

```sql
USE ROLE {{user}}_learner_rl;

CREATE TABLE IF NOT EXISTS {{user}}_GARDEN_PLANTS.VEGGIES.ROOT_DEPTH (
   ROOT_DEPTH_ID   number(1),
   ROOT_DEPTH_CODE text(1),
   ROOT_DEPTH_NAME text(7),
   UNIT_OF_MEASURE text(2),
   RANGE_MIN       number(2),
   RANGE_MAX       number(2)
);
```

![テーブル作成](../images/ascent/lab04/01_create_table.png)

1. `データベース.スキーマ.テーブル` の **完全修飾名** で場所を指定しています。
2. `Table ROOT_DEPTH successfully created.` と出れば成功。

> 💡 `text` は Snowflake では `VARCHAR` として作られます（知識テストに出ます）。

左のサイドバーで **データベース** タブを開くと、作ったテーブルが見つかります。

![サイドバー](../images/ascent/lab04/02_sidebar.png)

1. **データベース** タブ。
2. `USER_GARDEN_PLANTS` → `VEGGIES` → テーブル → `ROOT_DEPTH`。

> ⚠️ 見つからないときは、別のスキーマ（例：FRUITS）に作ってしまっていないか確認します。
> その場合は `ALTER TABLE … RENAME TO {{user}}_garden_plants.veggies.root_depth;` で移動できます。

### Step 2. INSERT で1行目を入れる

```sql
USE SCHEMA {{user}}_GARDEN_PLANTS.VEGGIES;

INSERT INTO ROOT_DEPTH (ROOT_DEPTH_ID, ROOT_DEPTH_CODE, ROOT_DEPTH_NAME,
                        UNIT_OF_MEASURE, RANGE_MIN, RANGE_MAX)
VALUES (1, 'S', 'Shallow', 'cm', 30, 45);
```

![INSERT](../images/ascent/lab04/03_insert.png)

1. 列の順番に合わせて値を並べます。
2. 1 行挿入されました。

穴埋め `SELECT # FROM #;` の答えは **`SELECT * FROM ROOT_DEPTH;`** です。

### Step 3. SELECT * のバリエーション

```sql
SELECT * EXCLUDE (range_min, range_max) FROM ROOT_DEPTH;                 -- 指定列を除く
SELECT * REPLACE (root_depth_code||'-RDC' AS root_depth_code) FROM ROOT_DEPTH; -- 列の値を加工
SELECT * RENAME (range_min AS root_depth_range_min,
                 range_max AS root_depth_range_max) FROM ROOT_DEPTH;     -- 列名を変える
SELECT * ILIKE '%ROOT%' FROM ROOT_DEPTH;                                 -- 名前で列を選ぶ
SELECT * FROM ROOT_DEPTH LIMIT 1;                                        -- 行数を制限
```

![EXCLUDE と REPLACE](../images/ascent/lab04/04_exclude_replace.png)

1. `EXCLUDE`：RANGE_MIN / RANGE_MAX を除いた列が返ります。
2. `REPLACE`：同じ列名のまま値を加工できます。
3. `S` が `S-RDC` になりました。

### Step 4. チャレンジ：残り2行を追加する

ノートブックの画像にある表の **2行目・3行目** の値で `'#'` を置き換えます。

| ID | CODE | NAME | UOM | MIN | MAX |
|---|---|---|---|---|---|
| 2 | `M` | `Medium` | `cm` | 45 | 60 |
| 3 | `D` | `Deep` | `cm` | 60 | 90 |

```sql
INSERT INTO ROOT_DEPTH (ROOT_DEPTH_ID, ROOT_DEPTH_CODE, ROOT_DEPTH_NAME,
                        UNIT_OF_MEASURE, RANGE_MIN, RANGE_MAX)
VALUES (2, 'M', 'Medium', 'cm', 45, 60);

INSERT INTO ROOT_DEPTH (ROOT_DEPTH_ID, ROOT_DEPTH_CODE, ROOT_DEPTH_NAME,
                        UNIT_OF_MEASURE, RANGE_MIN, RANGE_MAX)
VALUES (3, 'D', 'Deep', 'cm', 60, 90);

SELECT * FROM ROOT_DEPTH;
```

![3行](../images/ascent/lab04/05_three_rows.png)

1. 画像と同じ3行になりました（Lab 7 の採点 OB06 で確認されます）。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| テーブル作成時に Snowflake が加えた変更は？ | **TEXT データ型を VARCHAR に変換した** |
| ノートブックでテーブルのデータをプレビューするには？ | **オブジェクトピッカーでテーブルを見つけ、名前をクリックして「Data Preview」** |
| SELECT 文の LIMIT の役割は？ | **限られた行数を素早く取得する** |
| ROOT_DEPTH を所有するのに適したロールは？ | **自分の `(animal)_LEARNER_RL`** |

## 💡 まとめ

- テーブルは「列名＋データ型（＋長さ）」で定義する。
- `INSERT … VALUES` は少量の手入力向け。大量データは次のラボ以降のロード機能を使う。
- `SELECT *` に `EXCLUDE / REPLACE / RENAME / ILIKE` を付けると、列を書き並べずに済む。
