# Lab 6 ロードウィザードと Marketplace

[← 前のラボ](lab05.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab07.md)

> **ノートブック**：`ob_lab_6_load_wizard_marketplace.ipynb` ｜ **所要時間**：35分

## 🎯 このラボで学ぶこと

- **テーブルにデータをロード** 画面（ロードウィザード）で CSV を取り込む
- ファイル形式のオプション（ヘッダー、区切り文字、囲み文字）
- 重複データを見つけて `DELETE` する
- **ゼロコピークローン**
- **Marketplace** と **プライベート共有（Data Exchange）** のデータを使う

## 🧪 ハンズオン

### Step 1. VEGETABLE_DETAILS テーブルを作る

```sql
CREATE TABLE IF NOT EXISTS {{user}}_garden_plants.veggies.vegetable_details (
    plant_name      VARCHAR(25),
    root_depth_code VARCHAR(1)
)
DATA_RETENTION_TIME_IN_DAYS = 7;   -- Time Travel の保持期間（Lab 7 で使う）
```

> 💡 ノートブックは、カンマ区切りの CSV に「Beans, bush」のような **カンマ入りの値** があると列がずれる、という落とし穴から始まります。
> 1つ目のファイルは値を **ダブルクォートで囲んだ CSV**、2つ目は **パイプ（`|`）区切り** にして回避しています。

### Step 2. ロードウィザードで1つ目のファイルを取り込む

テーブル `VEGETABLE_DETAILS` の詳細ページを開き、右上の **データをロード** を押します。

ノートブックの手順はファイルをダウンロード → **閲覧** でアップロードですが、ダイアログの **「ステージから追加」** を使えば、
ファイルが置かれているステージ `COMMON_DB.RESOURCES.COURSE_FILES` から直接選べます（ダウンロード不要）。

![データをロード](../images/ascent/lab06/01_load_dialog.png)

1. **ステージから追加**。

![ステージのファイルを選ぶ](../images/ascent/lab06/02_pick_stage_file.png)

1. スキーマ `COMMON_DB.RESOURCES` → ステージ `COURSE_FILES`。
2. `veggie_details_a_to_k_comma_opt_enclosed.csv` にチェックして **追加** → **次へ**。

左側の **オプションを表示** を開いて、ファイル形式を調整します。

![ヘッダーのスキップ](../images/ascent/lab06/03_header_skip.png)

1. **ヘッダー：最初の行をスキップ**（1行目は列名なので読み飛ばす）。
2. **オプションで囲まれたフィールド：二重引用符**（既定のまま）。これでカンマ入りの値も1列に収まります。
3. データプレビューが Artichoke から始まれば OK。**ロード** を押します。

![21行ロード](../images/ascent/lab06/04_loaded_21.png)

1. 21 行が挿入されました。

### Step 3. 2つ目のファイル（パイプ区切り）を取り込む

同じ手順で `veggie_details_k_to_z_pipe.csv` を選びます。

![パイプ区切り](../images/ascent/lab06/05_pipe_options.png)

1. ヘッダーは **最初の行をスキップ**。
2. フィールド区切り文字は **垂直バー** が自動で選ばれました。

![さらに21行](../images/ascent/lab06/06_loaded_21b.png)

```sql
SELECT * FROM {{user}}_garden_plants.veggies.vegetable_details;
```

![42行](../images/ascent/lab06/07_42_rows.png)

1. 合計 **42 行**。

### Step 4. チャレンジ：重複している Spinach を直す

5つの穴埋めセルの答えです。

```sql
-- 1. データを確認（######_######_###### / ###### / # / #########_details）
USE DATABASE {{user}}_garden_plants;
USE SCHEMA veggies;
SELECT * FROM vegetable_details;

-- 2. Spinach の行だけを抽出
SELECT * FROM vegetable_details
WHERE UPPER(plant_name) = UPPER('Spinach');

-- 3. 根が深い（D）方の行を確認
SELECT * FROM vegetable_details
WHERE UPPER(plant_name) = UPPER('Spinach')
AND root_depth_code = 'D';

-- 4. D の行だけを削除
DELETE FROM vegetable_details
WHERE UPPER(plant_name) = UPPER('Spinach')
AND root_depth_code = 'D';

-- 5. もう一度確認（#########_####### = vegetable_details）
SELECT * FROM vegetable_details;
```

![Spinach が2行](../images/ascent/lab06/08_spinach.png)

1. Spinach が `S` と `D` の2行。ほうれん草は根が浅いので `D` の行が誤りです。

![削除して41行](../images/ascent/lab06/09_delete.png)

1. 1 行削除。
2. 41 行になりました（Lab 7 の採点 OB07 で確認されます）。

> 💡 `UPPER()` で両側を大文字にそろえると、`spinach` / `Spinach` などの表記ゆれを気にせず比較できます。

### Step 5. ゼロコピークローン

```sql
CREATE SCHEMA IF NOT EXISTS {{user}}_db.cloned_objects;
USE SCHEMA {{user}}_db.cloned_objects;

CREATE TABLE IF NOT EXISTS vegetable_details_clone
    CLONE {{user}}_garden_plants.veggies.vegetable_details;

SHOW TABLES LIKE 'vegetable_details%' IN ACCOUNT;
```

![クローン](../images/ascent/lab06/10_clone.png)

1. クローンと元のテーブルは **別のオブジェクト** です。作成時はデータをコピーしないので一瞬で終わり、ストレージも元テーブル側だけで計上されます。

### Step 6. Marketplace を見る

**Marketplace → Snowflake Marketplace** で `books` を検索し、**価格 → 無料** で絞り込みます。

![Marketplace 検索](../images/ascent/lab06/11_marketplace.png)

1. `books` で検索。
2. 価格：無料。
3. **AI Training Dataset from Goodreads Books** を開きます。

![リスティング詳細](../images/ascent/lab06/12_listing.png)

1. 提供者・料金・アクセス方法。
2. データディクショナリやクイックスタート例（SQL の使用例）も確認できます。

> 💡 リスティングを **取得** してアカウントに追加するには、より強い権限（通常は管理者）が必要です。このラボでは見るだけです。

### Step 7. プライベート共有（Data Exchange）のデータを使う

ラボ用のプロシージャを呼ぶと、架空の出版社 **Alpine Peaks Publishing** の共有データにアクセスできるようになります。

```sql
CALL common_db.resources.access_alpine_peaks_publishing_data('{{user}}_learner_rl');

SELECT COUNT(*) FROM alpine_peaks_publishing.books.forthcoming_releases;
SELECT category, COUNT(*) FROM alpine_peaks_publishing.books.forthcoming_releases
GROUP BY category ORDER BY 2 DESC;
SELECT * FROM alpine_peaks_publishing.books.forthcoming_releases
WHERE CONTAINS(LOWER(category), 'garden') ORDER BY release_date;
```

![共有データ](../images/ascent/lab06/13_data_exchange.png)

1. 権限が付与されました。
2. 88 冊分のデータ。データのコピーやロードはしていません。

![カテゴリ別](../images/ascent/lab06/14_categories.png)

1. 8 カテゴリ。Gardening は 11 冊。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| ファイルフォーマットとは？ | **データが到着した際にどのような構造になっているかを Snowflake に伝える方法** |

## 💡 まとめ

- ロードウィザードはファイル形式のオプションを画面で選べる（**SQL を表示** で裏の COPY INTO も見られる）。
- カンマ入りの値は「囲み文字」か「別の区切り文字」で対処する。
- クローンは一瞬・追加ストレージなし。Marketplace や共有データは **ロード不要** ですぐ使える。
